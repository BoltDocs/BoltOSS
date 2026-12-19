//
// Copyright (C) 2026 Bolt Contributors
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

import BoltRxSwift
import BoltUtils

import GRDB
import Logging

public final class DocsetIndexer: LoggerProvider {

  public static func canCreateSearchIndex(for index: DocsetSearchIndex) -> Bool {
    switch index.status {
    case .uninitialized, .queuedToIndex, .error:
      return true
    default:
      return false
    }
  }

  public static func performIndex(forSearchIndex index: DocsetSearchIndex, contentlessQueryIndex: Bool = true) async {
    Self.logger.info("start indexing for searchIndex: \(index)")
    guard let databaseQueue = index.indexDBQueue else {
      Self.logger.error("nil databaseQueue for searchIndex: \(index)")
      return
    }
    do {
      index.statusRelay.accept(.indexing(progress: 0))

      try await databaseQueue.erase()

      try await databaseQueue.write { db in
        try IndexDatabase.createIndexInfoTable(db)
      }

      try await {
        let dsIdxPath = index.docsetPath.appendingPathComponent("Contents/Resources/docSet.dsidx")
        let dsIdxQueue = try DatabaseQueue(path: dsIdxPath)

        for try await progress in DocsetIndexerWorker.createSearchIndex(
          withDatabaseQueue: databaseQueue,
          dsIndexQueue: dsIdxQueue,
          isAppleAPIDocset: index.isAppleAPIDocset
        ) {
          Self.logger.debug("indexing - createSearchIndex: \(index), progress: \(progress)")
          index.statusRelay.accept(.indexing(progress: 0.2 * progress))
        }

        try Task.checkCancellation()

        for try await progress in DocsetIndexerWorker.createQueryIndex(
          withDatabaseQueue: databaseQueue,
          contentless: contentlessQueryIndex
        ) {
          Self.logger.debug("indexing - createQueryIndex: \(index), progress: \(progress)")
          index.statusRelay.accept(.indexing(progress: 0.2 + 0.8 * progress))
        }
      }()

      try Task.checkCancellation()

      try await databaseQueue.write { db in
        try IndexMetadata(version: IndexDatabase.currentVersion).save(db)
      }

      try await databaseQueue.vacuum()

      Self.logger.info("indexing finished: \(index)")

      index.statusRelay.accept(.ready)
    } catch {
      if error is CancellationError {
        Self.logger.info("indexing cancelled: \(index)")
        index.statusRelay.accept(.uninitialized)
      } else {
        Self.logger.error("indexing failed: \(index), error: \(error)")
        index.statusRelay.accept(.error(DocsetIndexingServiceError(underlyingError: error)))
      }
    }
  }

}
