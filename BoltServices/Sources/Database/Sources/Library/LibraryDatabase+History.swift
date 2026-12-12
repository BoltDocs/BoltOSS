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

import Combine
import Foundation

import GRDB
import Logging

import BoltCombineExtensions
import BoltTypes
import BoltUtils

extension HistoryItem: TableRecord, MutablePersistableRecord, FetchableRecord {

  public mutating func didInsert(_ inserted: InsertionSuccess) {
    rowID = inserted.rowID
  }

}

extension LibraryDatabaseImp {

  func historyItems(forDocsetID docsetID: String) -> AnyPublisher<[HistoryItem], Never> {
    ValueObservation.trackingConstantRegion { db in
      try HistoryItem
        .filter(Column(HistoryItem.CodingKeys.docsetID) == docsetID)
        .order([Column(HistoryItem.CodingKeys.visitedAt).desc, Column.rowID.desc])
        .fetchAll(db)
    }
    .publisher(in: dbPool, scheduling: .immediate)
    // swiftlint:disable:next trailing_closure
    .handleEvents(receiveCompletion: { completion in
      if case let .failure(error) = completion {
        Self.logger.error("historyItemsForDocsetID: \(docsetID) receiveError: \(error.localizedDescription)")
      }
    })
    .share(replay: 1)
    .ignoreFailure()
  }

  func fetchHistoryItems(forDocsetID docsetID: String) throws -> [HistoryItem] {
    try dbPool.read { db in
      try HistoryItem
        .filter(Column(HistoryItem.CodingKeys.docsetID) == docsetID)
        .order([Column(HistoryItem.CodingKeys.visitedAt).desc, Column.rowID.desc])
        .fetchAll(db)
    }
  }

  @discardableResult
  func upsertHistoryItem(_ item: HistoryItem) throws -> HistoryItem {
    try dbPool.write { db in
      var newItem = item
      return try newItem.upsertAndFetch(
        db,
        onConflict: [
          HistoryItem.CodingKeys.docsetID.rawValue,
          HistoryItem.CodingKeys.path.rawValue,
        ]
      )
    }
  }

  func deleteHistoryItem(byRowID rowID: Int64) throws {
    _ = try dbPool.write { db in
      try HistoryItem.deleteOne(db, key: rowID)
    }
  }

  func deleteHistoryItems(byDocsetID docsetID: String) throws {
    _ = try dbPool.write { db in
      try HistoryItem
        .filter(Column(HistoryItem.CodingKeys.docsetID) == docsetID)
        .deleteAll(db)
    }
  }

}
