// swift-tools-version:6.4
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

// swiftlint:disable prefixed_toplevel_constant

import PackageDescription

let package = Package(
  name: "BoltDocsetIndexBuilder",
  platforms: [
    .macOS(.v27),
  ],
  products: [
    .executable(
      name: "index-builder",
      targets: ["BoltDocsetIndexBuilder"]
    ),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    .package(url: "https://github.com/apple/swift-log", from: "1.10.1"),
    .package(path: "../BoltServices"),
  ],
  targets: [
    .executableTarget(
      name: "BoltDocsetIndexBuilder",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Logging", package: "swift-log"),
        .product(name: "BoltDocsetIndexing", package: "BoltServices"),
      ],
      swiftSettings: [
        .unsafeFlags(["-warn-soft-deprecated"]),
        .enableUpcomingFeature("ApproachableConcurrency"),
        .enableUpcomingFeature("MemberImportVisibility"),
      ]
    ),
  ]
)

// swiftlint:enable prefixed_toplevel_constant
