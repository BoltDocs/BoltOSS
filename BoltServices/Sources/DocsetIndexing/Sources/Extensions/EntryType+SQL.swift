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

import GRDB

import BoltTypes

package extension EntryType {

  static func sortingOrderCaseSQL(forColumn column: String) -> SQL {
    let whenLiterals = typeDict.flatMap { _, type -> [SQL] in
      var res = [SQL]()
      res.append(SQL("WHEN \(type.singular) THEN \(type.sortingOrder)"))
      res.append(contentsOf: type.aliases.map { alias in
        return SQL("WHEN \(alias) THEN \(type.sortingOrder)")
      })
      return res
    }
    .joined(separator: " ")

    let fallbackOrder = (typeDict.values.map(\.sortingOrder).max() ?? 0) + 1

    return """
      CASE \(identifier: column)
      \(literal: whenLiterals)
      ELSE \(fallbackOrder)
      END
      """
  }

}
