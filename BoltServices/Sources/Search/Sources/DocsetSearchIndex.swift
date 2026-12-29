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

import BoltDocsetIndexing
import BoltTypes

public extension DocsetSearchIndex {

  func fetchTypeList(language: EntryLanguage?) async throws -> [TypeCountPair] {
    guard let dbQueue = indexDBQueue else {
      throw DocsetSearchIndexError.noDatabaseQueue
    }
    return try await DocsetSearcher.typeList(forIndexDBQueue: dbQueue, language: language)
  }

  func fetchAllEntries(forType type: EntryType?, language: EntryLanguage?, sorted: Bool) async throws -> [Entry] {
    guard let dbQueue = indexDBQueue else {
      throw DocsetSearchIndexError.noDatabaseQueue
    }
    return try await DocsetSearcher.allEntries(forIndexDBQueue: dbQueue, type: type, language: language, sorted: sorted)
  }

  func fetchEntries(
    forQuery rawQuery: String,
    type: EntryType?,
    language: EntryLanguage?
  ) async throws -> [Entry] {
    guard let dbQueue = indexDBQueue else {
      throw DocsetSearchIndexError.noDatabaseQueue
    }
    return try await DocsetSearcher.entries(forIndexDBQueue: dbQueue, rawQuery: rawQuery, type: type, language: language)
  }

  func fetchEntries(forBasePath basePath: String, language: EntryLanguage?) async throws -> [Entry] {
    guard let dbQueue = indexDBQueue else {
      throw DocsetSearchIndexError.noDatabaseQueue
    }
    return try await DocsetSearcher.entries(forIndexDBQueue: dbQueue, basePath: basePath, language: language)
  }

}
