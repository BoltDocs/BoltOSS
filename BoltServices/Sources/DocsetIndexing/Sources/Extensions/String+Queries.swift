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

package extension String {

  func makeQueryPerfect() -> String {
    // ASCII tokenization, quoting with '`'
    var res = ""
    for chr in self.lowercased() {
      if chr.isWhitespace {
        continue
      }
      for scalar in chr.unicodeScalars {
        let value = scalar.value
        if ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar) {
          res.unicodeScalars.append(scalar)
        } else {
          res.append("`\(value)`")
        }
      }
    }
    return res
  }

  func makeQueryPrefix() -> String {
    let str = filter { !$0.isWhitespace }
    if str.isEmpty {
      return ""
    }
    var prefix = str
    prefix.removeLast()
    return prefix.makeQueryPerfect()
  }

  func makeQuerySuffixesString() -> String {
    let str = filter { !$0.isWhitespace }
    if str.isEmpty {
      return ""
    }
    var suffix = str
    suffix.removeFirst()
    var res = [String]()
    while !suffix.isEmpty {
      res.append(suffix.makeQueryPerfect())
      suffix.removeFirst()
    }
    return res.joined(separator: " ")
  }

}
