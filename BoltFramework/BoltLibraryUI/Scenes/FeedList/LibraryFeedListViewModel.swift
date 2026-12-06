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

import SwiftUI

import FactoryKit

import BoltServices
import BoltUIFoundation
import BoltUserGuide
import BoltUtils

public struct LibraryFeedListUserGuide: Sendable {

  public enum Icon: Sendable {
    case info, question
  }

  public var location: UserGuideLocation
  public var icon: Icon

  public init(location: UserGuideLocation, icon: Icon) {
    self.location = location
    self.icon = icon
  }

  public var iconImageName: String {
    switch icon {
    case .info:
      return "info.circle"
    case .question:
      return "questionmark.circle"
    }
  }

}

protocol LibraryFeedListViewModel: ObservableObject, SendableMetatype {

  init()

  static var title: String { get }
  static var emptyStateImage: UIImage { get }
  static var allowsRefresh: Bool { get }
  static var userGuide: LibraryFeedListUserGuide? { get }

  var feeds: [Feed] { get }

  @MainActor
  func refreshFeeds() async throws(FeedsServiceError)

}

extension LibraryFeedListViewModel {

  func filteredFeeds(searchText: String) -> [Feed] {
    let query = searchText.trimmingWhitespacesAndNewLines().lowercased()
    let result: [Feed]
    if query.isEmpty {
      result = feeds
    } else {
      result = feeds.filter { feed in
        return feed.displayName.lowercased().contains(query) ||
          feed.aliases.contains { $0.lowercased().contains(query) }
      }
    }
    return result.sorted {
      $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
    }
  }

}
