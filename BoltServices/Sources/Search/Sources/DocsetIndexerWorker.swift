//
// Copyright (C) 2024 Bolt Contributors
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
// http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

import GRDB
import Logging

import BoltTypes
import BoltUtils

struct DocsetIndexerWorker: LoggerProvider {

  struct ZIndex: Codable, FetchableRecord {

    var name: String?
    var type: String?
    var path: String?
    var anchor: String?

    var searchIndex: SearchIndex? {
      guard
        let name = name,
        let type = type,
        let path = path
      else {
        return nil
      }
      let newPath: String
      if let anchor = anchor {
        newPath = "\(path)#\(anchor)"
      } else {
        newPath = path
      }
      return SearchIndex(id: nil, name: name, type: type, path: newPath)
    }

  }

  static func createSearchIndex(
    withDatabaseQueue dbQueue: DatabaseQueue,
    dsIndexQueue dsIdxQueue: DatabaseQueue
  ) -> AsyncThrowingStream<Double, Error> {
    return AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
      let token = CancellationToken()
      continuation.onTermination = { termination in
        if case .cancelled = termination {
          token.cancel()
        }
      }

      let indexingWork: (Database) throws -> Void = { db in
        try dsIdxQueue.read { dsIdxDB in
          if try dsIdxDB.tableExists("searchindex") {
            let searchIndexCount = try SearchIndex.fetchCount(dsIdxDB)
            let searchIndices = try SearchIndex.fetchCursor(dsIdxDB)
            var currentCount = 0
            while let searchIndex = try searchIndices.next() {
              try token.checkCancellation()
              do {
                try searchIndex.insert(db)
                currentCount += 1
                continuation.yield(Double(currentCount) / Double(searchIndexCount))
              } catch {
                Self.logger.warning("Unable to insert index: \(String(describing: searchIndex))")
              }
            }
          } else {
            Self.logger.info("No searchindex table found, treating as zDash format.")

            let zCount = try Int.fetchOne(
              dsIdxDB,
              sql:
                """
                SELECT COUNT(*)
                FROM ztoken
                """
            )!

            let zIndices = try ZIndex.fetchCursor(
              dsIdxDB,
              sql:
                """
                SELECT ztokenname AS name,
                  ztypename AS type,
                  zpath AS path,
                  zanchor AS anchor
                FROM ztoken
                INNER JOIN ztokenmetainformation
                  ON ztoken.zmetainformation = ztokenmetainformation.z_pk
                INNER JOIN zfilepath
                  ON ztokenmetainformation.zfile = zfilepath.z_pk
                INNER JOIN ztokentype
                  ON ztoken.ztokentype = ztokentype.z_pk
                """
            )

            var currentCount = 0
            while let zIndex = try zIndices.next() {
              try token.checkCancellation()
              if let searchIndex = zIndex.searchIndex {
                do {
                  try searchIndex.insert(db)
                  currentCount += 1
                  continuation.yield(Double(currentCount) / Double(zCount))
                } catch {
                  Self.logger.warning("Unable to insert index: \(String(describing: searchIndex))")
                }
              }
            }
          }
        }
      }

      do {
        try dbQueue.write { db in
          try db.create(table: "searchindex", ifNotExists: true) { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .integer)
            table.column("type", .text)
            table.column("path", .text)
          }
        }
      } catch {
        continuation.finish(throwing: error)
        return
      }

      dbQueue.asyncWrite { db in
        try token.checkCancellation()
        try indexingWork(db)
        try token.checkCancellation()
      } completion: { _, result in
        switch result {
        case .success:
          continuation.finish()
        case let .failure(error):
          if error is CancellationError {
            continuation.finish()
          } else {
            continuation.finish(throwing: error)
          }
        }
      }
    }
  }

  static func createQueryIndex(withDatabaseQueue dbQueue: DatabaseQueue) -> AsyncThrowingStream<Double, Error> {
    return AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
      let token = CancellationToken()
      continuation.onTermination = { termination in
        if case .cancelled = termination {
          token.cancel()
        }
      }

      let indexingWork: (Database) throws -> Void = { db in
        let searchCount = try SearchIndex.fetchCount(db)

        let searchIndices = try SearchIndex.fetchCursor(db)

        var currentCount = 0
        while let searchIndex = try searchIndices.next() {
          try token.checkCancellation()
          if let queryIndex = searchIndex.generatedQueryIndex {
            do {
              try queryIndex.insert(db)
              currentCount += 1

              // TODO: more granular progress reporting
              if currentCount.isMultiple(of: 100) {
                continuation.yield(Double(currentCount) / Double(searchCount))
              }
            } catch {
              Self.logger.warning("Unable to insert query index: \(String(describing: queryIndex))")
            }
          }
        }
      }

      do {
        try dbQueue.write { db in
          try db.create(virtualTable: "queryindex", using: FTS4()) { table in
            table.column("search_id")
            table.column("perfect")
            table.column("prefix")
            table.column("suffixes")
            table.tokenizer = FTS3TokenizerDescriptor.unicode61(diacritics: .remove, tokenCharacters: ["`"])
          }
        }
      } catch {
        continuation.finish(throwing: error)
        return
      }

      dbQueue.asyncWrite { db in
        try token.checkCancellation()
        try indexingWork(db)
        try token.checkCancellation()
      } completion: { _, result in
        switch result {
        case .success:
          continuation.finish()
        case let .failure(error):
          if error is CancellationError {
            continuation.finish()
          } else {
            continuation.finish(throwing: error)
          }
        }
      }
    }
  }

}
