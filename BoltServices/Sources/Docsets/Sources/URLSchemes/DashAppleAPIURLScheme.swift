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

public struct DashAppleAPIURLScheme: URLScheme {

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

  public var url: URL? {
    var components = URLComponents()
    components.scheme = Self.scheme
    components.host = "load"
    components.queryItems = [URLQueryItem(name: "request_key", value: requestKey)]
    components.fragment = fragment
    return components.url
  }

  public init(requestKey: String, fragment: String? = nil) {
    self.requestKey = requestKey
    self.fragment = fragment
  }

  public init?(url: URL) {
    // dash-apple-api://load?request_key=...#...
    guard
      let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      components.scheme == Self.scheme,
      components.host == "load"
    else {
      return nil
    }
    // swiftlint:disable:next trailing_closure
    self.requestKey = components.queryItems?.first(where: { $0.name == "request_key" })?.value
    self.fragment = components.fragment
  }

  public init?(urlString: String) {
    guard let url = URL(string: urlString) else {
      return nil
    }
    self.init(url: url)
  }

}
