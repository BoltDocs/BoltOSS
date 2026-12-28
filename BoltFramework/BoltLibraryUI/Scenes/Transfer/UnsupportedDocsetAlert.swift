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

import UIKit

import BoltLocalizations
import BoltServices
import BoltUIFoundation

@MainActor
struct UnsupportedDocsetAlert {

  static func present(
    forReason reason: DocsetUnsupportedReason,
    docsetInfo: DocsetInfo,
    proceedHandler: @escaping () -> Void
  ) {
    let title: String
    let message: String

    switch reason {
    case .dashDocsetUnsupported:
      title = "Library-Transfer-UnsupportedDocsetAlert-title".boltLocalized
      message = "Library-Transfer-UnsupportedDocsetAlert-dashDocsetMessage".boltLocalized(docsetInfo.bundleDisplayName)
    case .appleDocsetVersionUnknown:
      title = "Library-Transfer-UnsupportedDocsetAlert-title".boltLocalized
      message = "Library-Transfer-UnsupportedDocsetAlert-appleDocsetUnknownMessage".boltLocalized
    case let .appleDocsetVersionUnsupported(xcodeMajorVersion):
      title = "Library-Transfer-UnsupportedDocsetAlert-title".boltLocalized
      message = "Library-Transfer-UnsupportedDocsetAlert-appleDocsetUnsupportedMessage".boltLocalized(xcodeMajorVersion)
    }

    GlobalUI.presentAlertController(
      UIAlertController.alert(
        withTitle: title,
        message: message,
        confirmAction: (
          UIKitLocalizations.ok,
          UIAlertAction.Style.default,
          proceedHandler
        ),
        cancelAction: (UIKitLocalizations.cancel, nil)
      )
    )
  }

}
