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

import BoltTypes

import FactoryKit

private enum UnsupportedLocalDocsetPlatformFamily: String {

  case manPages = "manPages"
  case stackOverflowOnline = "soonline"
  case stackOverflowOffline = "sooffline"

}

public enum DocsetUnsupportedReason {

  case dashDocsetUnsupported
  case appleDocsetVersionUnknown
  case appleDocsetVersionUnsupported(_ xcodeMajorVersion: Int)

}

public protocol DocsetSupportChecker {

  func isDocsetSupported(docsetInfo: DocsetInfo) -> (Bool, DocsetUnsupportedReason?)

}

final class DocsetSupportCheckerImp: DocsetSupportChecker {

  private static let supportedXcodeMajorVersions: [Int] = [12, 13, 14, 15, 26, 27]

  func isDocsetSupported(docsetInfo: DocsetInfo) -> (Bool, DocsetUnsupportedReason?) {
    let platformFamily = docsetInfo.platformFamily
    if platformFamily.isApple {
      guard
        let xcodeVersion = docsetInfo.appleDocInfo?.xcodeDocsVersion,
        let xcodeMajorVersion = DashDocsetXcodeVersionParser.xcodeMajorVersion(forInfoVersion: xcodeVersion)
      else {
        return (false, .appleDocsetVersionUnknown)
      }
      if Self.supportedXcodeMajorVersions.contains(xcodeMajorVersion) {
        return (true, nil)
      } else {
        return (false, .appleDocsetVersionUnsupported(xcodeMajorVersion))
      }
    } else if UnsupportedLocalDocsetPlatformFamily(rawValue: platformFamily.rawValue) != nil {
      return (false, .dashDocsetUnsupported)
    }
    return (true, nil)
  }

}

public extension Container {

  var docsetSupportChecker: Factory<DocsetSupportChecker> {
    self { DocsetSupportCheckerImp() }.cached
  }

}
