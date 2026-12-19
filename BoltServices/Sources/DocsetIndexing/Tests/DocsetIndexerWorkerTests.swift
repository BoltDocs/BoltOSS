//
// Copyright (C) 2025 Bolt Contributors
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

import XCTest

import GRDB

@testable import BoltDocsetIndexing

final class DocsetIndexerWorkerTests: XCTestCase {

  func testCreateSearchIndex() async throws {
    let dsIdxQueue = try await makeDashIndexDatabase(entryCount: 0)
    try await dsIdxQueue.write { db in
      try db.execute(
        sql:
          """
          INSERT INTO searchindex (name, type, path) VALUES
          ('FunctionA', 'func', '/docs/functionA#<dash_entry_name=A>anchor'),
          ('ClassB', 'class', '/docs/classB');
          """
      )
    }

    let dbQueue = try DatabaseQueue()
    for try await _ in DocsetIndexerWorker.createSearchIndex(
      withDatabaseQueue: dbQueue,
      dsIndexQueue: dsIdxQueue,
      isAppleAPIDocset: false
    ) { }

    try await dbQueue.read { db in
      let entries = try SearchIndex.order(Column("id")).fetchAll(db)
      XCTAssertEqual(entries.map(\.path), ["/docs/functionA#<dash_entry_name=A>anchor", "/docs/classB"])
    }
  }

  func testCreateSearchIndexApple() async throws {
    let dsIdxQueue = try await makeDashIndexDatabase(entryCount: 0)
    try await dsIdxQueue.write { db in
      try db.execute(
        sql:
          """
          INSERT INTO searchindex (name, type, path) VALUES
          ('UIViewController', 'Class', 'dash-apple-api://load?request_key=ls/documentation/uikit/uiviewcontroller#<dash_entry_language=swift><dash_entry_menuDescription=UIKit.UIViewController><dash_entry_name=UIViewController>'),
          ('UIViewController', 'Class', 'dash-apple-api://load?request_key=lc/documentation/uikit/uiviewcontroller#<dash_entry_language=occ><dash_entry_menuDescription=UIKit.UIViewController><dash_entry_name=UIViewController>');
          """
      )
    }

    let dbQueue = try DatabaseQueue()
    for try await _ in DocsetIndexerWorker.createSearchIndex(
      withDatabaseQueue: dbQueue,
      dsIndexQueue: dsIdxQueue,
      isAppleAPIDocset: true
    ) { }

    try await dbQueue.read { db in
      let entries = try SearchIndex.order(Column("id")).fetchAll(db)
      XCTAssertEqual(entries.map(\.language), ["swift", "occ"])
      XCTAssertEqual(
        entries.map(\.path),
        [
          "ls/documentation/uikit/uiviewcontroller#<dash_entry_menuDescription=UIKit.UIViewController><dash_entry_name=UIViewController>",
          "lc/documentation/uikit/uiviewcontroller#<dash_entry_menuDescription=UIKit.UIViewController><dash_entry_name=UIViewController>",
        ]
      )
    }
  }

  func testCreateSearchIndexStripsEmptyFragment() async throws {
    let dsIdxQueue = try await makeDashIndexDatabase(entryCount: 0)
    try await dsIdxQueue.write { db in
      try db.execute(
        sql:
          """
          INSERT INTO searchindex (name, type, path) VALUES
          ('EntryA', 'func', 'dash-apple-api://load?request_key=ls/docs/entryA#<dash_entry_language=swift>'),
          ('EntryB', 'func', 'dash-apple-api://load?request_key=lc/docs/entryB#<dash_entry_language=occ>c#'),
          ('EntryC', 'func', 'dash-apple-api://load?request_key=ls/docs/entryC#');
          """
      )
    }

    let dbQueue = try DatabaseQueue()
    for try await _ in DocsetIndexerWorker.createSearchIndex(
      withDatabaseQueue: dbQueue,
      dsIndexQueue: dsIdxQueue,
      isAppleAPIDocset: true
    ) { }

    try await dbQueue.read { db in
      let entries = try SearchIndex.order(Column("name")).fetchAll(db)
      XCTAssertEqual(entries.map(\.language), ["swift", "occ", ""])
      XCTAssertEqual(entries.map(\.path), ["ls/docs/entryA", "lc/docs/entryB#c#", "ls/docs/entryC#"])
    }
  }

  func testCreateQueryIndex() async throws {
    let dbQueue = try await makeSearchIndexDatabase(entryCount: 2)

    for try await _ in DocsetIndexerWorker.createQueryIndex(withDatabaseQueue: dbQueue, contentless: false) { }

    let queryIndex = try await dbQueue.read { db in
      let pattern = try db.makeFTS5Pattern(rawPattern: "\"functionname`95`1\"", forTable: QueryIndex.databaseTableName)
      return try QueryIndex
        .select(Column("rowid"), AllColumns())
        .filter(Column("perfect").match(pattern))
        .fetchOne(db)
    }

    XCTAssertEqual(
      queryIndex,
      QueryIndex(
        id: 2,
        perfect: "functionname`95`1",
        prefix: "functionname`95`",
        reversedSuffix: "1`95`emannoitcnu"
      )
    )
  }

  func testCreateSearchIndexCancellation() async throws {
    let entryCount = 10000

    let dsIdxQueue = try await makeDashIndexDatabase(entryCount: entryCount)
    let dbQueue = try DatabaseQueue()

    let progressReceived = XCTestExpectation(description: "received first progress")
    let task = Task {
      var signaled = false
      for try await _ in DocsetIndexerWorker.createSearchIndex(
        withDatabaseQueue: dbQueue,
        dsIndexQueue: dsIdxQueue,
        isAppleAPIDocset: false
      ) where !signaled {
        signaled = true
        progressReceived.fulfill()
      }
    }

    await fulfillment(of: [progressReceived], timeout: 5)

    task.cancel()
    try await task.value

    let count = try await dbQueue.read { db in
      try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM searchindex")
    }

    XCTAssertEqual(count, 0)
  }

  func testCreateQueryIndexCancellation() async throws {
    let entryCount = 10000

    let dbQueue = try await makeSearchIndexDatabase(entryCount: entryCount)

    let progressReceived = XCTestExpectation(description: "received first progress")
    let task = Task {
      var signaled = false
      for try await _ in DocsetIndexerWorker.createQueryIndex(withDatabaseQueue: dbQueue) where !signaled {
        signaled = true
        progressReceived.fulfill()
      }
    }

    await fulfillment(of: [progressReceived], timeout: 5)

    task.cancel()
    try await task.value

    let count = try await dbQueue.read { db in
      try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM queryindex WHERE queryindex MATCH 'perfect : \"functionname\"*'")
    }

    XCTAssertEqual(count, 0)
  }

  private func makeSearchIndexDatabase(entryCount: Int) async throws -> DatabaseQueue {
    let queue = try DatabaseQueue()
    try await queue.write { db in
      try IndexDatabase.createSearchIndexTable(db)
      let statement = try db.makeStatement(sql: "INSERT INTO searchindex (name, type, path) VALUES (?, ?, ?)")
      for idx in 0..<entryCount {
        try statement.execute(arguments: ["FunctionName_\(idx)", "func", "/docs/function_\(idx)"])
      }
    }
    return queue
  }

  private func makeDashIndexDatabase(entryCount: Int) async throws -> DatabaseQueue {
    let queue = try DatabaseQueue()
    try await queue.write { db in
      try db.create(table: "searchindex") { table in
        table.autoIncrementedPrimaryKey("id")
        table.column("name", .text).notNull()
        table.column("type", .text).notNull()
        table.column("path", .text).notNull()
      }
      let statement = try db.makeStatement(sql: "INSERT INTO searchindex (name, type, path) VALUES (?, ?, ?)")
      for idx in 0..<entryCount {
        try statement.execute(arguments: ["FunctionName_\(idx)", "func", "/docs/function_\(idx)"])
      }
    }
    return queue
  }

}
