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

import Foundation

import GRDB

import BoltUtils

package struct IndexDatabase: LoggerProvider {

  package static let currentVersion: Int = 3

  package static func createIndexInfoTable(_ db: Database) throws {
    try db.create(table: "metadata", ifNotExists: true) { table in
      table.primaryKey("id", .integer, onConflict: .replace).check { $0 == 1 }
      table.column("version", .integer).notNull()
    }
  }

  package static func createSearchIndexTable(_ db: Database) throws {
    // version 1
    /*
    try db.create(table: "searchindex", ifNotExists: true) { table in
      table.autoIncrementedPrimaryKey("id")
      table.column("name", .integer)
      table.column("type", .text)
      table.column("path", .text)
    }
    */
    // version 2
    try db.create(table: "searchindex", ifNotExists: true) { table in
      table.autoIncrementedPrimaryKey("id")
      table.column("name", .text).notNull().defaults(to: "")
      table.column("type", .text).notNull().defaults(to: "")
      table.column("path", .text).notNull().defaults(to: "")
      table.column("language", .text).notNull().defaults(to: "")
    }
  }

  package static func createQueryIndexTables(_ db: Database, contentless: Bool = true) throws {
    // version 1
    /*
    try db.create(virtualTable: "queryindex", using: FTS4()) { table in
      table.column("search_id")
      table.column("perfect")
      table.column("prefix")
      table.column("suffixes")
      table.tokenizer = FTS3TokenizerDescriptor.unicode61(diacritics: .remove, tokenCharacters: ["`"])
    }
    */
    // version 2
    try db.create(virtualTable: "queryindex", ifNotExists: true, using: FTS5()) { table in
      if contentless {
        table.content = ""
      }
      table.columnSize = 0
      table.detail = "column"
      table.column("perfect")
      table.column("prefix")
      table.column("reversed_suffix")
      table.tokenizer = FTS5TokenizerDescriptor.unicode61(tokenCharacters: ["`"])
    }

    try db.create(virtualTable: "trigramindex", ifNotExists: true, using: FTS5()) { table in
      if contentless {
        table.content = ""
      }
      table.columnSize = 0
      table.column("middle")
      table.tokenizer = FTS5TokenizerDescriptor(components: ["trigram"])
    }
  }

}
