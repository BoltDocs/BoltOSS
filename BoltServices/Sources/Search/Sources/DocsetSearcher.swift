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

import Dispatch
import QuartzCore

import GRDB
import Logging

import BoltDocsetIndexing
import BoltTypes
import BoltUtils

struct DocsetSearcher: LoggerProvider {

  static func typeList(forIndexDBQueue dbQueue: DatabaseQueue, language: EntryLanguage?) async throws -> [TypeCountPair] {
    let timeStamp = CACurrentMediaTime()
    let result = try await withCheckedThrowingContinuation { continuation in
      do {
        try dbQueue.read { db in
          var result = try TypeCountPair.fetchUnsortedRawPairs(language: language).fetchAll(db)
          result = result.reduce(into: [TypeCountPair]()) { partialResult, pair in
            guard let typeSingular = pair.type?.singular else {
              return
            }
            if let index = partialResult.firstIndex(where: { $0.typeName == typeSingular }) {
              partialResult[index].count += pair.count
            } else {
              partialResult.append(TypeCountPair(typeName: typeSingular, count: pair.count))
            }
          }
          .sorted {
            guard let lhsType = $0.type, let rhsType = $1.type else {
              return true
            }
            return lhsType.sortingOrder < rhsType.sortingOrder
          }
          continuation.resume(returning: result)
        }
      } catch {
        continuation.resume(throwing: error)
      }
    }
    let timeElapsed = CACurrentMediaTime() - timeStamp
    Self.logger.info("fetched \(result.count) type list entries in \(timeElapsed)s")
    return result
  }

  static func allEntries(
    forIndexDBQueue dbQueue: DatabaseQueue,
    type: EntryType?,
    language: EntryLanguage?,
    sorted: Bool
  ) async throws -> [Entry] {
    return try await withCheckedThrowingContinuation { continuation in
      do {
        try dbQueue.read { db in
          var fetchAllRequest = SearchIndex.fetchAll(type: type, entryLanguage: language)
          if sorted {
            fetchAllRequest = fetchAllRequest.order(Column("name").collating(.caseInsensitiveCompare))
          }
          let entries = try fetchEntries(forDB: db, request: fetchAllRequest)
          continuation.resume(returning: entries)
        }
      } catch {
        continuation.resume(throwing: error)
      }
    }
  }

  static func entries(
    forIndexDBQueue dbQueue: DatabaseQueue,
    rawQuery: String,
    type: EntryType?,
    language: EntryLanguage?
  ) async throws -> [Entry] {
    // always fetch perfect, prefix and suffix matches
    // perfect matches comes first, then prefix and suffix
    return try await withCheckedThrowingContinuation { continuation in
      do {
        try dbQueue.read { db in
          var duplicateHash = Set<Int64>()

          let duplicateResolution: (SearchIndex) -> Bool = { index in
            guard let id = index.id, !duplicateHash.contains(id) else {
              return false
            }
            duplicateHash.insert(id)
            return true
          }

          // FIXME: make EntryType customDebugStringConvertible and log in error message

          let perfectRequest: QueryInterfaceRequest<SearchIndex>? = {
            do {
              return try SearchIndex.fetchPerfectMatch(db: db, rawQuery: rawQuery, type: type, entryLanguage: language)
            } catch {
              Self.logger.error("DocsetSearcher: failed to make perfect request for query: \(rawQuery), error: \(error)")
            }
            return nil
          }()

          let prefixRequest: QueryInterfaceRequest<SearchIndex>? = {
            do {
              return try SearchIndex.fetchPrefixMatch(db: db, rawQuery: rawQuery, type: type, entryLanguage: language)
            } catch {
              Self.logger.error("DocsetSearcher: failed to make prefix request for query: \(rawQuery), error: \(error)")
            }
            return nil
          }()

          let suffixRequest: QueryInterfaceRequest<SearchIndex>? = {
            do {
              return try SearchIndex.fetchSuffixMatch(db: db, rawQuery: rawQuery, type: type, entryLanguage: language)
            } catch {
              Self.logger.error("DocsetSearcher: failed to make suffix request for query: \(rawQuery), error: \(error)")
            }
            return nil
          }()

          let perfectEntries = try perfectRequest.map { request in
            try fetchEntries(forDB: db, request: request, shouldInclude: duplicateResolution)
          } ?? []

          let prefixEntries = try prefixRequest.map { request in
            try fetchEntries(forDB: db, request: request, shouldInclude: duplicateResolution)
          } ?? []

          let suffixEntries = try suffixRequest.map { request in
            try fetchEntries(forDB: db, request: request, shouldInclude: duplicateResolution)
          } ?? []

          continuation.resume(returning: perfectEntries + prefixEntries + suffixEntries)
        }
      } catch {
        continuation.resume(throwing: error)
      }
    }
  }

  static func entries(
    forIndexDBQueue dbQueue: DatabaseQueue,
    basePath: String,
    language: EntryLanguage?
  ) async throws -> [Entry] {
    return try await withCheckedThrowingContinuation { continuation in
      do {
        try dbQueue.read { db in
          let request = SearchIndex.fetchAll(type: nil, entryLanguage: language)
            .filter(Column("path").like("\(basePath)#%"))
          let entries = try fetchEntries(forDB: db, request: request)
          continuation.resume(returning: entries)
        }
      } catch {
        continuation.resume(throwing: error)
      }
    }
  }

  private static func fetchEntries(
    forDB db: Database,
    request: QueryInterfaceRequest<SearchIndex>,
    shouldInclude: ((SearchIndex) -> Bool)? = nil
  ) throws -> [Entry] {
    let results = try request.fetchAll(db)
    return results.compactMap { result -> Entry? in
      let included = shouldInclude?(result) ?? true
      return included ? Entry(typeName: result.type, name: result.name, rawPath: result.path) : nil
    }
  }

}
