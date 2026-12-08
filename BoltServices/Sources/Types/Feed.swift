//
// Copyright (C) 2023 Bolt Contributors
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

import BoltUtils

public struct UnavailableContent: Equatable, Sendable {

  public enum Message: Equatable, Sendable {
    case general
    case message(_: String)
  }

  public struct Action: Equatable, Sendable {

    public let title: String
    public let url: URL

    public init(title: String, url: URL) {
      self.title = title
      self.url = url
    }

  }

  public let message: Message
  public let action: Action?

  public init(message: Message, action: Action? = nil) {
    self.message = message
    self.action = action
  }

  public static let general = Self(message: .general)

  public static func message(_ key: String, action: Action? = nil) -> Self {
    return Self(message: .message(key), action: action)
  }

}

public struct FeedAuthor: Equatable {

  public private(set) var name: String
  public private(set) var link: String

  public init(name: String, link: String) {
    self.name = name
    self.link = link
  }

}

public protocol Feed: EntryIconProvider {

  var repository: RepositoryIdentifier { get }

  var id: String { get }
  var displayName: String { get }
  var aliases: [String] { get }
  var author: FeedAuthor? { get }

  var supportsArchiveIndex: Bool { get }

  var icon: EntryIcon { get }

  var isUnavailable: Bool { get }
  var unavailableContent: UnavailableContent? { get }

  func fetchEntries() async throws -> FeedEntries

}
