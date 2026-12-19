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

struct AppleDocEntryPath {

  enum LanguagePrefix: String, CaseIterable {
    case objc = "lc"
    case swift = "ls"
    case data = "ld"
  }

  static func languagePrefix(fromEntryPath entryPath: String) -> LanguagePrefix? {
    return LanguagePrefix.allCases.first { entryPath.hasPrefix($0.rawValue) }
  }

  static func docsetPath(fromEntryPath entryPath: String) -> (LanguagePrefix?, DocsetPagePath) {
    let languagePrefix = Self.languagePrefix(fromEntryPath: entryPath)

    let pathFragment: String
    if let languagePrefix {
      pathFragment = String(entryPath.dropFirst(languagePrefix.rawValue.count))
    } else {
      pathFragment = entryPath
    }

    return (languagePrefix, DocsetPagePath(pathFragment: pathFragment))
  }

}
