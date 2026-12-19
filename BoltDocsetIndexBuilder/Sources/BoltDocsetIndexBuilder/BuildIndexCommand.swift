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

import ArgumentParser
import Logging

import BoltDocsetIndexing

struct BuildIndex: AsyncParsableCommand {

  static let configuration = CommandConfiguration(commandName: "build-index")

  @Argument(help: "Path to the docset to build the index.")
  var docsetPath: String

  @Flag(help: "Store content in the query index table.")
  var storeQueryIndexContent = false

  private var docsetURL: URL { URL(filePath: docsetPath) }

  func validate() throws {
    var isDirectory: ObjCBool = false
    guard
      docsetURL.pathExtension == "docset",
      FileManager.default.fileExists(atPath: docsetPath, isDirectory: &isDirectory),
      isDirectory.boolValue
    else {
      throw ValidationError("'\(docsetPath)' is not a docset bundle.")
    }
  }

  func run() async throws {
    let index = await DocsetSearchIndex(
      docsetPath: docsetPath,
      identifier: docsetURL.deletingPathExtension().lastPathComponent,
      isAppleAPIDocset: isAppleAPIDocset()
    )
    if DocsetIndexer.canCreateSearchIndex(for: index) {
      await DocsetIndexer.performIndex(forSearchIndex: index, contentlessQueryIndex: !storeQueryIndexContent)
    } else if index.status == .ready {
      Logger(label: "build-index").info("Skipping indexing for \(docsetPath): index is up to date.")
    }

    switch index.status {
    case .ready:
      return
    case let .error(error):
      throw error
    default:
      throw ExitCode.failure
    }
  }

  private func isAppleAPIDocset() -> Bool {
    let rawPlatformFamily: String? = {
      let infoPlistURL = docsetURL.appending(path: "Contents/Info.plist")
      do {
        let infoDictionary = try NSDictionary(contentsOf: infoPlistURL, error: ())
        return infoDictionary["DocSetPlatformFamily"] as? String
      } catch {
        Logger(label: "build-index").warning("Failed to read Info.plist at \(infoPlistURL), error: \(error)")
      }
      return nil
    }()
    return rawPlatformFamily == "apple"
  }

}
