// swift-tools-version:6.4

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

// swiftlint:disable prefixed_toplevel_constant

import PackageDescription

let products: [Product] = [
  .library(name: "BoltServices", targets: ["BoltServices"]),
  .library(name: "BoltAppleDocset", targets: ["BoltAppleDocset"]),
  .library(name: "BoltDocsetIndexing", targets: ["BoltDocsetIndexing"]),
]

struct Dependencies {

  static var BoltUtilsTesting: PackageDescription.Target.Dependency {
    .product(name: "BoltUtilsTesting", package: "BoltUtils")
  }

  static var GzipSwift: PackageDescription.Target.Dependency {
    .product(name: "Gzip", package: "GzipSwift")
  }

  static var GRDB: PackageDescription.Target.Dependency {
    .product(name: "GRDB", package: "GRDB.swift")
  }

  static var Overture: PackageDescription.Target.Dependency {
    .product(name: "Overture", package: "BoltUtils")
  }

  static var UUIDShortener: PackageDescription.Target.Dependency {
    .product(name: "UUIDShortener", package: "uuid-shortener")
  }

}

// all modules imported explicitly should be contained in `dependencies`

let moduleTargets: [Target] = [
  .target(
    name: "BoltAppleDocset",
    dependencies: [Dependencies.GRDB, "BoltAppleDocumentation", "BoltDocsets", "BoltTypes", "BoltUtils"],
    path: "./Sources/AppleDocset/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltArchives",
    dependencies: [Dependencies.GRDB, Dependencies.GzipSwift, Dependencies.UUIDShortener, "BoltCombineExtensions", "SWCompressionTAR", "BoltTypes", "BoltUtils"],
    path: "./Sources/Archives/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltNetworking",
    dependencies: ["Alamofire", "SwiftyJSON", "SwiftyXMLParser", "BoltTypes"],
    path: "./Sources/Networking/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltDatabase",
    dependencies: [Dependencies.GRDB, Dependencies.Overture, "BoltCombineExtensions", "BoltTypes"],
    path: "./Sources/Database/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      // https://swiftpackageindex.com/groue/grdb.swift/v7.12.0/documentation/grdb/swiftconcurrency#Shorthand-Closure-Notation
      .enableUpcomingFeature("InferSendableFromCaptures"),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltDocsets",
    dependencies: [Dependencies.GRDB, Dependencies.Overture, "BoltArchives", "BoltDatabase", "BoltRepository", "BoltURLSchemes", "BoltUtils"],
    path: "./Sources/Docsets/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltRepository",
    dependencies: ["SwiftyJSON", "BoltDatabase", "BoltNetworking", "BoltTypes", "BoltURLSchemes", "BoltUtils"],
    path: "./Sources/Repository/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltTypes",
    dependencies: [
      "BoltTypesAssets",
      "BoltUtils",
      .product(name: "FactoryKit", package: "Factory"),
      "SwiftyJSON",
    ],
    path: "./Sources/Types",
    exclude: ["Assets", "Resources"],
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltTypesAssets",
    path: "./Sources/Types",
    sources: ["Assets"],
    resources: [.process("Resources")],
    publicHeadersPath: "./Assets/include"
  ),
  .target(
    name: "BoltDocsetIndexing",
    dependencies: [
      Dependencies.GRDB,
      Dependencies.Overture,
      "BoltRxSwift",
      "BoltTypes",
      "BoltUtils",
    ],
    path: "./Sources/DocsetIndexing/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltSearch",
    dependencies: [
      Dependencies.GRDB,
      "BoltCombineExtensions",
      "BoltDocsetIndexing",
      "BoltDocsets",
      "BoltTypes",
      "BoltUtils",
    ],
    path: "./Sources/Search/Sources",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltURLSchemes",
    dependencies: ["BoltTypes"],
    path: "./Sources/URLSchemes",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltUserGuide",
    dependencies: [
      .product(name: "FactoryKit", package: "Factory"),
      "BoltTypes",
    ],
    path: "./Sources/UserGuide",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
    ]
  ),
  .target(
    name: "BoltServices",
    dependencies: [
      "BoltUtils",
      "BoltAppleDocset",
      "BoltArchives",
      "BoltDatabase",
      "BoltDocsetIndexing",
      "BoltDocsets",
      "BoltRepository",
      "BoltRxSwift",
      "BoltSearch",
      "BoltTypes",
      "BoltURLSchemes",
      "BoltUserGuide",
    ],
    path: "./Sources/BoltServices",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
]

let testingUtils: [Target] = [
  .target(
    name: "BoltTestingUtils",
    dependencies: [Dependencies.BoltUtilsTesting, "BoltTypes"],
    path: "./Sources/Testing",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltNetworkingTestStubs",
    dependencies: ["BoltUtils", "BoltNetworking"],
    path: "./Sources/Networking/TestStubs",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
]

let testTargets: [Target] = [
  .testTarget(
    name: "BoltArchivesTests",
    dependencies: ["BoltTestingUtils", "BoltArchives", "BoltArchivesTestResources"],
    path: "./Sources/Archives/Tests",
    exclude: ["Bundle+BoltArchivesTests.swift", "TestResources"],
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
    ]
  ),
  .target(
    name: "BoltArchivesTestResources",
    path: "./Sources/Archives/Tests",
    sources: ["Bundle+BoltArchivesTests.swift"],
    resources: [.copy("./TestResources")],
    swiftSettings: [.enableUpcomingFeature("MemberImportVisibility")]
  ),
  .testTarget(
    name: "BoltDatabaseTests",
    dependencies: [Dependencies.GRDB, "BoltDatabase"],
    path: "./Sources/Database/Tests",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
    ]
  ),
  .testTarget(
    name: "BoltNetworkingTests",
    dependencies: ["BoltNetworking"],
    path: "./Sources/Networking/Tests",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
    ]
  ),
  .testTarget(
    name: "BoltRepositoryTests",
    dependencies: ["BoltRepository", "BoltTestingUtils", "BoltNetworkingTestStubs"],
    path: "./Sources/Repository/Tests",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .testTarget(
    name: "BoltDocsetsTests",
    dependencies: ["BoltDocsets", "BoltDocsetsTestResources", "BoltSearch", "BoltTestingUtils"],
    path: "./Sources/Docsets/Tests",
    exclude: ["Bundle+BoltDocsetsTests.swift"],
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltDocsetsTestResources",
    path: "./Sources/Docsets",
    sources: ["Tests/Bundle+BoltDocsetsTests.swift"],
    resources: [.copy("./TestResources")],
    swiftSettings: [.enableUpcomingFeature("MemberImportVisibility")]
  ),
  .testTarget(
    name: "BoltDocsetIndexingTests",
    dependencies: [Dependencies.GRDB, "BoltDocsetIndexing"],
    path: "./Sources/DocsetIndexing/Tests",
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .testTarget(
    name: "BoltSearchTests",
    dependencies: [
      Dependencies.GRDB,
      "BoltDocsetIndexing",
      "BoltRxSwift",
      "BoltSearch",
      "BoltSearchTestResources",
      "BoltUtils",
    ],
    path: "./Sources/Search/Tests",
    exclude: ["Bundle+BoltSearchTests.swift"],
    swiftSettings: [
      .unsafeFlags(["-warn-soft-deprecated"]),
      .enableUpcomingFeature("MemberImportVisibility"),
      .swiftLanguageMode(.v5),
    ]
  ),
  .target(
    name: "BoltSearchTestResources",
    path: "./Sources/Search",
    sources: ["Tests/Bundle+BoltSearchTests.swift"],
    resources: [.copy("./TestResources")],
    swiftSettings: [.enableUpcomingFeature("MemberImportVisibility")]
  ),
]

let dependencies: [Package.Dependency] = [
  .package(path: "../BoltAppleDocumentation"),
  .package(name: "BoltUtils", path: "../BoltUtils"),
  .package(name: "BoltCombineExtensions", path: "../BoltCombineExtensions"),
  .package(name: "BoltRxSwift", path: "../BoltRxSwift"),
  .package(url: "https://github.com/hmlongco/Factory.git", revision: "2.5.3"),
  .package(url: "https://github.com/BoltDocs/SWCompressionTAR.git", revision: "4.8.6"),
  .package(url: "https://github.com/BoltDocs/GzipSwift.git", revision: "6.1.0"),
  .package(url: "https://github.com/groue/GRDB.swift.git", revision: "v7.4.1"),
  .package(url: "https://github.com/Alamofire/Alamofire.git", revision: "5.10.2"),
  .package(url: "https://github.com/SwiftyJSON/SwiftyJSON.git", revision: "5.0.2"),
  .package(url: "https://github.com/yahoojapan/SwiftyXMLParser.git", revision: "5.6.0"),
  .package(url: "https://github.com/Dean151/uuid-shortener", revision: "v1.0.0"),
]

let package = Package(
  name: "BoltServices",
  platforms: [
    .iOS(.v26),
    .macCatalyst(.v27),
    .macOS(.v27),
  ],
  products: products,
  dependencies: dependencies,
  targets: moduleTargets + testingUtils + testTargets
)

// swiftlint:enable prefixed_toplevel_constant
