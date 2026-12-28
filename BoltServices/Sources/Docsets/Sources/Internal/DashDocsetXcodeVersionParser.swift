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

struct DashDocsetXcodeVersionParser {

  static func xcodeMajorVersion(forInfoVersion infoVersion: String) -> Int? {
    let fields = infoVersion.split(separator: "-", omittingEmptySubsequences: false)
    guard fields.allSatisfy({ !$0.isEmpty }) else {
      return nil
    }
    switch fields.count {
    case 3:
      return xcodeMajorVersion(fromSourceVersion: fields[0])
    case 6:
      guard
        fields[1] == "com.apple.MobileAsset.AppleDeveloperDocumentation",
        let version = fields[3].wholeMatch(of: #/([0-9]+)(?:\.[0-9]+){0,2}/#)
      else {
        return nil
      }
      return Int(version.1)
    default:
      return nil
    }
  }

  private static func xcodeMajorVersion(fromSourceVersion sourceVersion: Substring) -> Int? {
    guard sourceVersion.wholeMatch(of: #/[0-9]{17}/#) != nil else {
      return nil
    }
    return xcodeMajorVersionMapping[sourceVersion.prefix(2)] ?? xcodeMajorVersionMapping[sourceVersion.prefix(3)]
  }

  private static let xcodeMajorVersionMapping: [Substring: Int] = [
    "11": 8,
    "12": 8,
    "13": 9,
    "140": 9,
    "141": 9,
    "142": 10,
    "143": 10,
    "144": 10,
    "145": 10,
    "146": 11,
    "147": 11,
    "148": 11,
    "149": 11,
    "15": 11,
    "16": 11,
    "17": 12,
    "18": 12,
    "19": 13,
    "20": 13,
    "21": 14,
    "22": 15,
    "23": 16,
    "24": 26,
  ]

}
