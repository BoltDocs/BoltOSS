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

import Combine
import Foundation

import FactoryKit
import GRDB
import Logging

import BoltCombineExtensions
import BoltTypes
import BoltUtils

public extension Container {

  var libraryDatabase: Factory<LibraryDatabase> { self { LibraryDatabaseImp() }.cached }

}

public protocol LibraryDatabase {

  var allDocsetInstallations: AnyPublisher<[DocsetInstallation], Never> { get }

  var allCustomFeeds: AnyPublisher<[CustomFeedEntity], Never> { get }

  var allDownloadTasks: AnyPublisher<[DownloadTaskEntity], Never> { get }

  // MARK: LibraryDatabase+DownloadTask

  func fetchAllDownloadTasks() throws -> [DownloadTaskEntity]

  func insertDownloadTask(_ task: DownloadTaskEntity) throws

  func updateDownloadMarkComplete(forBackingTaskID id: String) throws

  func deleteDownloadTask(forIdentifier id: String) throws

  func deleteDownloadTask(forBackingTaskID id: String) throws

  func deleteIncompleteDownloadTask(keepBackingTaskIDs ids: [String]) throws

  func deleteAllOngoingTasks() throws

  // MARK: LibraryDatabase+Installation

  @discardableResult
  func insertDocsetInstallation(_ docsetInstallation: DocsetInstallation) throws -> DocsetInstallation

  func deleteDocsetInstallation(withUUID uuid: UUID) throws

  func updateDocsetInstallation(_ update: DocsetInstallationUpdate) throws

  func updateDocsetInstallationOrder(_ records: [LibraryRecord]) throws

  // MARK: LibraryDatabase+CustomFeed

  func insertCustomFeed(_ feed: CustomFeedEntity) throws

  func updateCustomFeed(_ feed: CustomFeedEntity) throws

  func deleteCustomFeed(_ feed: CustomFeedEntity) throws

  // MARK: LibraryDatabase+Bookmark

  func fetchBookmarks(forDocsetID docsetID: String) throws -> [Bookmark]

  func bookmarks(forDocsetID docsetID: String) -> AnyPublisher<[Bookmark], Never>

  func containsBookmark(forPath path: String, docsetID: String) throws -> Bool

  func insertBookmark(_ bookmark: Bookmark) throws -> Bookmark

  func toggleBookmark(_ bookmark: Bookmark) throws -> Bookmark?

  func deleteBookmark(byRowID rowID: Int64) throws

  func deleteBookmarks(byDocsetID docsetID: String) throws

  // MARK: LibraryDatabase+History

  func fetchHistoryItems(forDocsetID docsetID: String) throws -> [HistoryItem]

  func historyItems(forDocsetID docsetID: String) -> AnyPublisher<[HistoryItem], Never>

  @discardableResult
  func upsertHistoryItem(_ item: HistoryItem) throws -> HistoryItem

  func deleteHistoryItem(byRowID rowID: Int64) throws

  func deleteHistoryItems(byDocsetID docsetID: String) throws

}

final class LibraryDatabaseImp: LibraryDatabase, LoggerProvider {

  let dbPool: DatabasePool

  private var migrator = createMigrator()

  fileprivate init() {
    do {
      var configuration = Configuration()
      #if DEBUG
      configuration.prepareDatabase { db in
        db.trace { Self.logger.trace("\($0)") }
      }
      #endif
      let path: String
      if RuntimeEnvironment.isRunningTests {
        path = NSTemporaryDirectory().appendingPathComponent("bolt-library-\(UUID().uuidString).db")
      } else {
        path = LocalFileSystem.libraryDatabaseURL.absoluteString
      }
      dbPool = try DatabasePool(
        path: path,
        configuration: configuration
      )
      try migrator.migrate(dbPool)
    } catch {
      fatalError("Failed to init database with error: \(error.localizedDescription)")
    }
  }

  // TODO: Check if we really need `.immediate` here

  lazy var allDocsetInstallations: AnyPublisher<[DocsetInstallation], Never> = ValueObservation
    .trackingConstantRegion { db in
      let request = DocsetInstallation
        .all()
        .order([Column(DocsetInstallation.CodingKeys.orderIndex), Column.rowID])
      return try request.fetchAll(db)
    }
    .publisher(in: dbPool, scheduling: .immediate)
    // swiftlint:disable:next trailing_closure
    .handleEvents(receiveCompletion: { completion in
      if case let .failure(error) = completion {
        Self.logger.error("allDocsetInstallations: receiveError: \(error.localizedDescription)")
      }
    })
    .share(replay: 1)
    .ignoreFailure()

  lazy var allCustomFeeds: AnyPublisher<[CustomFeedEntity], Never> = ValueObservation
    .trackingConstantRegion(CustomFeedEntity.fetchAll)
    .publisher(in: dbPool, scheduling: .immediate)
    // swiftlint:disable:next trailing_closure
    .handleEvents(receiveCompletion: { completion in
      if case let .failure(error) = completion {
        Self.logger.error("allCustomFeeds: receiveError: \(error.localizedDescription)")
      }
    })
    .share(replay: 1)
    .ignoreFailure()

  lazy var allDownloadTasks: AnyPublisher<[DownloadTaskEntity], Never> = ValueObservation
    .trackingConstantRegion(DownloadTaskEntity.fetchAll)
    .publisher(in: dbPool, scheduling: .immediate)
    // swiftlint:disable:next trailing_closure
    .handleEvents(receiveCompletion: { completion in
      if case let .failure(error) = completion {
      Self.logger.error("allDownloadTasks: receiveError: \(error.localizedDescription)")
      }
    })
    .share(replay: 1)
    .ignoreFailure()

}
