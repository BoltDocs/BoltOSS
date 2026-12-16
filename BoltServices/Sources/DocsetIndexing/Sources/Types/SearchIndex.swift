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

package struct SearchIndex: Codable, FetchableRecord, PersistableRecord {

  package static var databaseTableName: String {
    return "searchindex"
  }

  package var id: Int64?
  package var name: String
  package var type: String
  package var path: String
  package var language: String = ""

  package static let queryIndex = belongsTo(QueryIndex.self, using: ForeignKey(["id"], to: ["rowid"]))
  package static let trigramIndex = belongsTo(QueryIndexTrigram.self, using: ForeignKey(["id"], to: ["rowid"]))

  package var generatedQueryIndex: QueryIndex? {
    guard let id = id else {
      return nil
    }
    return QueryIndex(id: id, perfect: name.makeQueryPerfect(), prefix: name.makeQueryPrefix(), reversedSuffix: name.makeQueryReversedPrefix())
  }

  package var generatedTrigramIndex: QueryIndexTrigram? {
    guard let id = id else {
      return nil
    }
    let middle = name.filter { !$0.isWhitespace }.dropFirst().dropLast()
    if middle.unicodeScalars.count >= 3 {
      return QueryIndexTrigram(id: id, middle: String(middle))
    }
    return nil
  }

}
