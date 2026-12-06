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

import FactoryKit

public extension FeedEntry {

  static func localFeedEntryFromDocsetFile(_ docsetPath: String) -> Self? {
    return LibraryDocsetsFileSystemBridge.feedEntryFromLocalDocset(docsetPath)
  }

  static func localFeedEntryFromDocsetFile(
    docsetPath: String,
    docsetInfo: DocsetInfo
  ) -> FeedEntry? {
    return LibraryDocsetsFileSystemBridge.feedEntryFromLocalDocset(docsetPath: docsetPath, docsetInfo: docsetInfo)
  }

}
