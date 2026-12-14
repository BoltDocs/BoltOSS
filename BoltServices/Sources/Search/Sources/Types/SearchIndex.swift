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

import Foundation

import GRDB

import BoltDocsetIndexing
import BoltTypes

// FIXME: errors should not be directly thrown here
package extension SearchIndex {

  static func fetchAll(type: EntryType?) throws -> QueryInterfaceRequest<SearchIndex> {
    var request = Self.all()

    if let type = type {
      request = request.filter(type.keys.contains(Column("type")))
    }

    return request
  }

  static func fetchPerfectMatch(db: Database, rawQuery: String, type: EntryType?) throws -> QueryInterfaceRequest<SearchIndex>? {
    let query = rawQuery.makeQueryPerfect()

    guard !query.isEmpty else {
      return nil
    }

    let pattern = try db.makeFTS5Pattern(rawPattern: "\"\(query)\"", forTable: queryIndex.databaseTableName)

    var request = Self.joining(required: Self.queryIndex.filter(Column("perfect").match(pattern)))

    if let type = type {
      request = request.filter(type.keys.contains(Column("type")))
    }

    return request.limit(50)
  }

  static func fetchPrefixMatch(db: Database, rawQuery: String, type: EntryType?) throws -> QueryInterfaceRequest<SearchIndex>? {
    let query = rawQuery.makeQueryPerfect()

    guard !query.isEmpty else {
      return nil
    }

    let pattern = try db.makeFTS5Pattern(rawPattern: "\"\(query)\"*", forTable: queryIndex.databaseTableName)

    var request = Self.all()

    if !query.isEmpty {
      request = request.joining(required: Self.queryIndex.filter(Column("prefix").match(pattern)))
    }

    if let type = type {
      request = request.filter(type.keys.contains(Column("type")))
    }

    return request.limit(50)
  }

  static func fetchSuffixMatch(db: Database, rawQuery: String, type: EntryType?) throws -> QueryInterfaceRequest<SearchIndex>? {
    let query = rawQuery.makeQueryPerfect()

    guard !query.isEmpty else {
      return nil
    }

    let pattern = try db.makeFTS5Pattern(rawPattern: "\"\(query)\"", forTable: queryIndex.databaseTableName)

    var request = Self.all()

    if !query.isEmpty {
      request = request.joining(required: Self.queryIndex.filter(Column("suffixes").match(pattern)))
    }

    if let type = type {
      request = request.filter(type.keys.contains(Column("type")))
    }

    return request.limit(50)
  }

  static func fetchMiddleMatch(db: Database, rawQuery: String, type: EntryType?) throws -> QueryInterfaceRequest<SearchIndex>? {
    let query = rawQuery.makeQueryPerfect()

    guard !query.isEmpty else {
      return nil
    }

    let pattern = try db.makeFTS5Pattern(rawPattern: "\"\(query)\"*", forTable: queryIndex.databaseTableName)

    var request = Self.all()

    if !query.isEmpty {
      request = request.joining(required: Self.queryIndex.filter(Column("suffixes").match(pattern)))
    }

    if let type = type {
      request = request.filter(type.keys.contains(Column("type")))
    }

    return request.limit(50)
  }

}
