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

import BoltURLSchemes

public struct AppleDocURLScheme: URLScheme {

  public var docsetUUID: String
  public var docsetFileName: String
  public var pagePath: DocsetPagePath
  public var language: String

  public func path(percentEncoded: Bool) -> String {
    percentEncoded ? pagePath.percentEncodedPath : pagePath.path
  }

  public func fragment(percentEncoded: Bool) -> String? {
    percentEncoded ? pagePath.percentEncodedFragment : pagePath.fragment
  }

  public static var scheme = "bolt-apple-doc"

  public var url: URL? {
    var components = URLComponents()
    components.scheme = Self.scheme
    components.host = docsetUUID

    var componentsPath = path(percentEncoded: true)
    if !componentsPath.isEmpty, !componentsPath.starts(with: "/") {
      componentsPath = "/" + componentsPath
    }

    components.percentEncodedPath = componentsPath

    if !language.isEmpty {
      components.queryItems = [URLQueryItem(name: "language", value: language)]
    }

    components.percentEncodedFragment = fragment(percentEncoded: true)

    return components.url
  }

  public init(docsetUUID: String, pagePath: DocsetPagePath, language: String) {
    self.docsetUUID = docsetUUID
    self.docsetFileName = ""
    self.pagePath = pagePath
    self.language = language
  }

  public init(docsetUUID: String, path: String, language: String, fragment: String?) {
    self.init(
      docsetUUID: docsetUUID,
      pagePath: DocsetPagePath(path: path, fragment: fragment),
      language: language
    )
  }

  public init?(url: URL) {
    // bolt-apple-doc://UUID/path?language=lang#anchor
    guard
      let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      components.scheme == Self.scheme,
      !components.path.isEmpty,
      let id = components.host,
      let docsetFileName = LibraryDocsetsFileSystemBridge.docsetFileName(forInstallationId: id)
    else {
      return nil
    }

    self.docsetUUID = id
    self.docsetFileName = docsetFileName

    self.pagePath = DocsetPagePath(
      path: components.path,
      percentEncodedPath: components.percentEncodedPath,
      fragment: components.fragment,
      percentEncodedFragment: components.percentEncodedFragment
    )
    let languageItem = components.queryItems?.first { $0.name == "language" }
    self.language = languageItem?.value ?? ""
  }

  public init?(urlString: String) {
    guard let url = URL(string: urlString) else {
      return nil
    }
    self.init(url: url)
  }

}
