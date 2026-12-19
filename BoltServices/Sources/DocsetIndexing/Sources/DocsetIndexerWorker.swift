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
    dsIndexQueue dsIdxQueue: DatabaseQueue,
    isAppleAPIDocset: Bool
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
            let searchIndexCount = try DashIndex.fetchCount(dsIdxDB)
            let searchIndices = try DashIndex
              .order(literal: "\(literal: EntryType.sortingOrderCaseSQL(forColumn: "type")), LENGTH(name)")
              .fetchCursor(dsIdxDB)

            var currentCount = 0

            while let dashSearchIndex = try searchIndices.next() {
              try token.checkCancellation()

              let searchIndex: SearchIndex? = {
                if isAppleAPIDocset {
                  if let searchIndex = searchIndex(forDashAppleDocIndex: dashSearchIndex) {
                    return searchIndex
                  } else {
                    Self.logger.warning("Unable to convert dash apple index to search index: \(String(describing: dashSearchIndex))")
                    return nil
                  }
                } else {
                  return SearchIndex(
                    name: dashSearchIndex.name,
                    type: dashSearchIndex.type,
                    path: dashSearchIndex.path
                  )
                }
              }()

              guard let searchIndex else {
                continue
              }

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

            let zIndices = try SQLRequest<ZIndex>(
              literal:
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
                ORDER BY \(literal: EntryType.sortingOrderCaseSQL(forColumn: "ztypename")), LENGTH(ztokenname)
                """
            ).fetchCursor(dsIdxDB)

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
          try IndexDatabase.createSearchIndexTable(db)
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

  static func createQueryIndex(withDatabaseQueue dbQueue: DatabaseQueue, contentless: Bool = true) -> AsyncThrowingStream<Double, Error> {
    return AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
      let token = CancellationToken()
      continuation.onTermination = { termination in
        if case .cancelled = termination {
          token.cancel()
        }
      }

      let indexingWork: (Database) throws -> Void = { db in
        let searchCount = try SearchIndex.fetchCount(db)

        let searchIndices = try SearchIndex
          .order(Column("id"))
          .fetchCursor(db)

        var currentCount = 0

        while let searchIndex = try searchIndices.next() {
          try token.checkCancellation()

          if let queryIndex = searchIndex.generatedQueryIndex {
            do {
              try queryIndex.insert(db)
            } catch {
              Self.logger.warning("Unable to insert query index: \(String(describing: queryIndex))")
              continue
            }
          }

          if let trigramIndex = searchIndex.generatedTrigramIndex {
            do {
              try trigramIndex.insert(db)
            } catch {
              Self.logger.warning("Unable to insert trigram index: \(String(describing: trigramIndex))")
            }
          }

          currentCount += 1

          // TODO: more granular progress reporting
          if currentCount.isMultiple(of: 100) {
            continuation.yield(Double(currentCount) / Double(searchCount))
          }
        }

        try token.checkCancellation()

        try db.execute(sql: "INSERT INTO queryindex(queryindex) VALUES('optimize')")
        try db.execute(sql: "INSERT INTO trigramindex(trigramindex) VALUES('optimize')")
      }

      do {
        try dbQueue.write { db in
          try IndexDatabase.createQueryIndexTables(db, contentless: contentless)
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

  private static func searchIndex(forDashAppleDocIndex dashSearchIndex: DashIndex) -> SearchIndex? {
    let (dashIndexPath, language) = stripLanguage(fromPath: dashSearchIndex.path)

    guard
      let dashAppleEntryURL = DashAppleAPIEntryURL(string: dashIndexPath),
      let requestKey = dashAppleEntryURL.requestKey
    else {
      return nil
    }

    var path = requestKey
    if let fragment = dashAppleEntryURL.fragment {
      path += "#\(fragment)"
    }

    return SearchIndex(
      name: dashSearchIndex.name,
      type: dashSearchIndex.type,
      path: path,
      language: language
    )
  }

  private static func stripLanguage(fromPath path: String) -> (path: String, language: String) {
    var language = ""
    var hasStrippedTag = false
    var newPath = path.replacing(#/<dash_entry_language=([^<>]*)>/#) { match in
      hasStrippedTag = true
      language = String(match.output.1)
      return ""
    }
    if
      hasStrippedTag,
      let hashIndex = newPath.firstIndex(of: "#"),
      newPath.index(after: hashIndex) == newPath.endIndex
    {
      newPath.remove(at: hashIndex)
    }
    return (newPath, language)
  }

}
