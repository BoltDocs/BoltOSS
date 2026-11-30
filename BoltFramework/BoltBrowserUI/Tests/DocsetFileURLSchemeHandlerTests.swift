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
import Testing

@testable import BoltBrowserUI
import BoltBrowserUITestResources
import BoltServices
import BoltUtils

final class DocsetFileURLSchemeHandlerTests {

  private let docsetUUID: String
  private let docsetURL: URL
  private let installationURL: URL

  init() throws {
    docsetURL = try #require(Bundle.boltBrowserUITests.url(forResource: "TestResources/Bash", withExtension: "docset"))
    docsetUUID = UUID().uuidString
    installationURL = LocalFileSystem.docsetsURL.appending(path: docsetUUID)

    try FileManager.default.createDirectory(at: installationURL, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: docsetURL, to: installationURL.appending(path: docsetURL.lastPathComponent))
  }

  deinit {
    try? FileManager.default.removeItem(at: installationURL)
  }

  private static let fragmentPathCases: [String] = [
    "/bash/index.html#section",
    "/bash/index.html#",
    "/bash/index.html#//apple_ref/c/func/example",
  ]

  @Test func loadTarix() async throws {
    var scheme = DocsetFileURLScheme(docsetUUID: docsetUUID, pathFragment: "/bash/index.html")
    scheme.docsetFileName = docsetURL.lastPathComponent

    let data = await DocsetFileURLSchemeHandler.loadTarix(fromScheme: scheme)
    let expected = try Data(contentsOf: docsetURL.appending(path: "Contents/Resources/Documents/bash/index.html"))
    #expect(data == expected)
  }

  @Test func loadFile() throws {
    var scheme = DocsetFileURLScheme(docsetUUID: docsetUUID, pathFragment: "/bash/index.html")
    scheme.docsetFileName = docsetURL.lastPathComponent

    let data = DocsetFileURLSchemeHandler.loadFile(fromScheme: scheme)
    let expected = try Data(contentsOf: docsetURL.appending(path: "Contents/Resources/Documents/bash/index.html"))
    #expect(data == expected)
  }

  @Test(arguments: fragmentPathCases)
  // swiftlint:disable:next attributes
  func loadTarixWithFragments(pathFragment: String) async throws {
    var scheme = DocsetFileURLScheme(docsetUUID: docsetUUID, pathFragment: pathFragment)
    scheme.docsetFileName = docsetURL.lastPathComponent

    let data = await DocsetFileURLSchemeHandler.loadTarix(fromScheme: scheme)
    let expected = try Data(contentsOf: docsetURL.appending(path: "Contents/Resources/Documents/bash/index.html"))
    #expect(data == expected)
  }

  @Test(arguments: fragmentPathCases)
  // swiftlint:disable:next attributes
  func loadFileWithFragments(pathFragment: String) throws {
    var scheme = DocsetFileURLScheme(docsetUUID: docsetUUID, pathFragment: pathFragment)
    scheme.docsetFileName = docsetURL.lastPathComponent

    let data = DocsetFileURLSchemeHandler.loadFile(fromScheme: scheme)
    let expected = try Data(contentsOf: docsetURL.appending(path: "Contents/Resources/Documents/bash/index.html"))
    #expect(data == expected)
  }

}
