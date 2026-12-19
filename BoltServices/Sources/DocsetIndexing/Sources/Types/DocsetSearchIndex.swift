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

import Foundation

import GRDB
import Logging
import Overture
@preconcurrency import RxCocoa
@preconcurrency import RxRelay

import BoltRxSwift
import BoltTypes
import BoltUtils

package enum DocsetSearchIndexError: LocalizedError {

  case noDatabaseQueue
  case uninitializedDatabase
  case underlyingError(_: Error)

  package var errorDescription: String? {
    switch self {
    case .noDatabaseQueue:
      return "DocsetSearchIndexError: failed to initialize the database queue"
    case .uninitializedDatabase:
      return "DocsetSearchIndexError: index database not initialized"
    case let .underlyingError(error):
      return "DocsetSearchIndexError: underlyingError: \(error.localizedDescription)"
    }
  }

}

public final class DocsetSearchIndex: Sendable, CustomStringConvertible, LoggerProvider {

  public var description: String {
    return "DocsetSearchIndex(identifier: \(identifier))"
  }

  public enum Status: Equatable {
    case uninitialized
    case queuedToIndex
    case indexing(progress: Double)
    case ready
    case error(_: DocsetIndexingServiceError)
  }

  let statusRelay = BehaviorRelay<Status>(value: .uninitialized)
  public var status: Status { statusRelay.value }
  public let statusDriver: Driver<Status>

  let docsetPath: String
  let identifier: String
  let isAppleAPIDocset: Bool

  package let indexDBQueue: DatabaseQueue?

  private let indexDBPath: String

  public convenience init(docset: Docset) async {
    await self.init(
      docsetPath: docset.path,
      identifier: docset.identifier,
      isAppleAPIDocset: docset.isAppleAPIDocset
    )
  }

  public init(docsetPath: String, identifier: String, isAppleAPIDocset: Bool) async {
    self.docsetPath = docsetPath
    self.identifier = identifier
    self.isAppleAPIDocset = isAppleAPIDocset

    statusDriver = statusRelay.asDriverOnErrorJustIgnore()

    indexDBPath = docsetPath.appendingPathComponent("Contents/Resources/boltIdx.db")

    do {
      indexDBQueue = try DatabaseQueue(
        path: indexDBPath,
        configuration: update(Configuration()) {
          $0.prepareDatabase { db in
            db.trace { Self.logger.trace("\($0)") }
          }
        }
      )
    } catch {
      indexDBQueue = nil
      Self.logger.error("searchIndex: \(self) failed to initialize database queue with error: \(error)")
    }

    if let error = await checkSearchIndexValid() {
      statusRelay.accept(.error(DocsetIndexingServiceError(underlyingError: error)))
    } else {
      statusRelay.accept(.ready)
    }
  }

  package func updateStatus(_ status: Status) {
    statusRelay.accept(status)
  }

  private func checkSearchIndexValid() async -> DocsetSearchIndexError? {
    return await withCheckedContinuation { continuation in
      let dbPath = indexDBPath
      do {
        guard let dbQueue = indexDBQueue else {
          return continuation.resume(returning: .noDatabaseQueue)
        }
        try dbQueue.read { db in
          let version = try IndexMetadata.fetchOne(db)?.version
          if version != IndexDatabase.currentVersion {
            return continuation.resume(returning: .uninitializedDatabase)
          }
          return continuation.resume(returning: nil)
        }
      } catch {
        Self.logger.error("search index invalid for path: \(dbPath), error: \(error)")
        return continuation.resume(returning: .underlyingError(error))
      }
    }
  }

}
