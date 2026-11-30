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

import BoltTypes
import BoltURLSchemes

public struct DocsetFileURLScheme: URLScheme {

  public var docsetUUID: String
  public var docsetFileName: String
  public var pagePath: DocsetPagePath

  public func path(percentEncoded: Bool) -> String {
    percentEncoded ? pagePath.percentEncodedPath : pagePath.path
  }

  public func fragment(percentEncoded: Bool) -> String? {
    percentEncoded ? pagePath.percentEncodedFragment : pagePath.fragment
  }

  public static var scheme = "bolt-doc-file"

  public var url: URL? {
    var urlPath = path(percentEncoded: true)
    if !urlPath.isEmpty, !urlPath.starts(with: "/") {
      urlPath = "/" + urlPath
    }
    if let fragment = fragment(percentEncoded: true) {
      urlPath += "#\(fragment)"
    }
    let resURL = URL(string: "\(Self.scheme)://\(docsetUUID)\(urlPath)")
    return resURL
  }

  public init(docsetUUID: String, pathFragment: String) {
    self.docsetUUID = docsetUUID
    self.docsetFileName = ""
    self.pagePath = DocsetPagePath(pathFragment: pathFragment)
  }

  public init?(url: URL) {
    // bolt-doc-file://UUID/xxxxxx.html
    guard
      let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      components.scheme == Self.scheme,
      let id = components.host,
      let docsetFileName = LibraryDocsetsFileSystemBridge.docsetFileName(forInstallationId: id)
    else {
      return nil
    }
    self.docsetUUID = id
    self.docsetFileName = docsetFileName
    self.pagePath = DocsetPagePath(
      path: components.path,
      fragment: components.fragment
    )
  }

  public init?(urlString: String) {
    guard let url = URL(string: urlString) else {
      return nil
    }
    self.init(url: url)
  }

}
