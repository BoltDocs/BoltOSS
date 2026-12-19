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

import FactoryKit

public protocol DocPageURLConverter: AnyObject {

  func url(forEntryPath entryPath: String, docsetUUID uuidString: String) -> URL?

  func pagePath(forURL url: URL) -> String?

}

public extension Container {

  var docPageURLConverter: Factory<DocPageURLConverter> { self { DocPageURLConverterImp() }.cached }

}

final class DocPageURLConverterImp: DocPageURLConverter {

  func url(forEntryPath entryPath: String, docsetUUID uuidString: String) -> URL? {
    if let url = URL(string: entryPath), let scheme = url.scheme, !scheme.isEmpty {
      if
        let dashAppleAPIScheme = DashAppleAPIEntryURL(string: entryPath),
        let docPath = dashAppleAPIScheme.docPath,
        !docPath.isEmpty
      {
        let language = dashAppleAPIScheme.languagePrefix.flatMap { appleDocURLLanguage(fromLanguagePrefix: $0) } ?? ""
        // FIXME: check if path and fragment are ensured to be non-encoded
        return AppleDocURLScheme(
          docsetUUID: uuidString,
          path: docPath,
          language: language,
          fragment: dashAppleAPIScheme.fragment
        ).url
      }
      return url
    } else if let docsetFileURL = DocsetFileURLScheme(docsetUUID: uuidString, pathFragment: entryPath).url {
      return docsetFileURL
    }
    return nil
  }

  func pagePath(forURL url: URL) -> String? {
    if DocsetFileURLScheme(url: url) != nil {
      var path = url.path(percentEncoded: true)
      if let fragment = url.fragment(percentEncoded: true) {
        path += "#" + fragment
      }
      return path
    } else if let appleDocScheme = AppleDocURLScheme(url: url) {
      // FIXME: properly handle fragments and add related tests
      return appleDocScheme.path(percentEncoded: false)
    }
    return nil
  }

  private func appleDocURLLanguage(fromLanguagePrefix languagePrefix: DashAppleAPIEntryURL.LanguagePrefix) -> String? {
    switch languagePrefix {
    case .objc:
      return "objc"
    case .swift:
      return "swift"
    case .data:
      return nil
    }
  }

}
