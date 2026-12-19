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

import BoltTypes
import BoltUtils

public struct EntryPath {

  public var path: String

  public var name: String?

  public var language: EntryLanguage?
  public var originalName: String?
  public var titleDescription: String?
  public var menuDescription: String?

  public init(
    path: String,
    name: String? = nil,
    originalName: String? = nil,
    titleDescription: String? = nil,
    menuDescription: String? = nil
  ) {
    self.path = path
    self.name = name
    self.originalName = originalName
    self.titleDescription = titleDescription
    self.menuDescription = menuDescription
  }

  public init(rawPath: String) {
    var fields = [Substring: String]()
    var hasStrippedTags = false

    var path = rawPath.replacing(#/<dash_entry_([^=>]*)(?:=([^>]*))?>/#) { match in
      hasStrippedTags = true
      if let value = match.output.2 {
        fields[match.output.1] = String(value)
      }
      return ""
    }

    if
      hasStrippedTags,
      let hashIndex = path.firstIndex(of: "#"),
      path.index(after: hashIndex) == path.endIndex
    {
      path.remove(at: hashIndex)
    }

    self.path = path

    name = fields["name"]
    if let dashLanguage = fields["entry_language"] {
      language = EntryLanguage(value: dashLanguage)
    }
    originalName = fields["originalName"]
    titleDescription = fields["titleDescription"]
    menuDescription = fields["menuDescription"]
  }

}
