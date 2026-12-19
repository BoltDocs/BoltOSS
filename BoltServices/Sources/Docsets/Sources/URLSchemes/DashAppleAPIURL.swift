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

/// Represents `dash-apple-api://` URLs stored as entry path in index.
/// Should not be processed with Swift `URL` due to unencoded angle brackets in fragments (`<dash_entry_*`).
public struct DashAppleAPIEntryURL {

  public enum LanguagePrefix: String, CaseIterable {
    case objc = "lc"
    case swift = "ls"
    case data = "ld"
  }

  public var requestKey: String?
  public var fragment: String?

  public static var scheme = "dash-apple-api"

  public var docPath: String? {
    guard let requestKey = requestKey else {
      return nil
    }
    if let languagePrefix {
      return String(requestKey.dropFirst(languagePrefix.rawValue.count))
    }
    return requestKey
  }

  public var languagePrefix: LanguagePrefix? {
    if let requestKey {
      return LanguagePrefix.allCases.first { requestKey.hasPrefix($0.rawValue) }
    }
    return nil
  }

  public init(requestKey: String, fragment: String? = nil) {
    self.requestKey = requestKey
    self.fragment = fragment
  }

  public init?(string: String) {
    // dash-apple-api://load?request_key=...#...
    guard let match = string.wholeMatch(
      of: #/dash-apple-api://load\?request_key=([^#]*)(?:#(.*))?/#
    ) else {
      return nil
    }
    requestKey = String(match.1)
    fragment = match.2.map { String($0) }
  }

}
