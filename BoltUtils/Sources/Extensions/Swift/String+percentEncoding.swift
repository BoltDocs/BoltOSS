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

public extension String {

  func hasPercentUnencodedCharacters(_ characterSet: CharacterSet) -> Bool {
    var scalars = unicodeScalars.makeIterator()
    while let scalar = scalars.next() {
      if scalar == "%" {
        for _ in 0..<2 {
          guard let digit = scalars.next(), digit.isASCII, digit.properties.isHexDigit else {
            return true
          }
        }
      } else if !characterSet.contains(scalar) {
        return true
      }
    }
    return false
  }

  func percentEncodeIfNeeded(_ characterSet: CharacterSet) -> String {
    if hasPercentUnencodedCharacters(characterSet) {
      return addingPercentEncoding(withAllowedCharacters: characterSet) ?? self
    }
    return self
  }

}
