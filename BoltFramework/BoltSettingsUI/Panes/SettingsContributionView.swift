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

import BoltLocalizations
import BoltUIFoundation
import BoltUtils

struct SettingsContributionView: View {

  struct ContributionListItem: View {
    var title: String
    var version: String?
    var url: URL

    @State private var presentingSafariView = false

    var body: some View {
      Button(action: {
        presentingSafariView = true
      }, label: {
        HStack {
          Text(title)
            .lineLimit(1)
          Spacer()
          if let version = version, !version.isEmpty {
            Text(version)
          }
        }
      })
      .safariSheet(url: url, isPresented: $presentingSafariView)
    }
  }

  var body: some View {
    List {
      Section("Settings-About-Contribute-localizationTitle".boltLocalized) {
        ContributionListItem(
          title: "Settings-About-Contribute-helpTranslateButtonTitle".boltLocalized,
          url: URL(string: "https://github.com/BoltDocs/BoltLocalizations")!
        )
      }
      Section(
        content: {
          ContributionListItem(
            title: "BoltOSS",
            url: URL(string: "https://github.com/BoltDocs/BoltOSS")!
          )
        },
        header: { Text("Settings-About-Contribute-openSourceRepositoryTitle".boltLocalized) }
      )
      Section(
        content: {
          ContributionListItem(
            title: "RoutableNavigation",
            url: URL(string: "https://github.com/BoltDocs/RoutableNavigation")!
          )
          ContributionListItem(
            title: "ObjectAssociationHelper",
            url: URL(string: "https://github.com/BoltDocs/ObjectAssociationHelper")!
          )
        },
        header: { Text("Settings-About-Contribute-openSourceLibrariesTitle".boltLocalized) },
        footer: {
          Text("Settings-About-Contribute-openSourceFooter".boltLocalized)
            .textCase(.none)
        }
      )
    }
    .navigationTitle("Settings-About-contributeTitle".boltLocalized)
    .navigationBarTitleDisplayMode(.inline)
  }

}
