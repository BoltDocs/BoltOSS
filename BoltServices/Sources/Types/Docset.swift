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

import Foundation

#if os(iOS)
import UIKit
#else
import AppKit
#endif

import BoltUtils

public struct DocsetInfo: Sendable {

  public enum Format: Sendable {
    case dash, zDash
  }

  public enum PlatformFamily: Sendable, RawRepresentable {
    public typealias RawValue = String

    case mainOrOther(name: String)
    case cheatsheet
    case userContributed(name: String)

    public init?(rawValue: String) {
      switch rawValue {
      case "cheatsheet":
        self = .cheatsheet
      case let str where str.starts(with: "usercontrib"):
        let family = str.replacingOccurrences(of: "usercontrib", with: "")
        self = .userContributed(name: family)
      default:
        self = .mainOrOther(name: rawValue)
      }
    }

    public var rawValue: String {
      switch self {
      case .cheatsheet:
        return "cheatsheet"
      case let .userContributed(name: name):
        return "usercontrib\(name)"
      case let .mainOrOther(name):
        return name
      }
    }

    public var name: String {
      switch self {
      case .cheatsheet:
        return "cheatsheet"
      case let .userContributed(name: name):
        return name
      case let .mainOrOther(name):
        return name
      }
    }

    public var isApple: Bool { rawValue == "apple" }
  }

  // - SeeAlso: dash-ios/DHUserRepo.mL308
  public struct Keyword: Sendable {

    public let inAppSearch: String

    // for dash-plugin:// schemes
    // - SeeAlso: https://kapeli.com/dash_plugins
    public let pluginScheme: String

    public let webSearch: String

    public init(
      inAppSearch: String,
      pluginScheme: String,
      webSearch: String
    ) {
      self.inAppSearch = inAppSearch
      self.pluginScheme = pluginScheme
      self.webSearch = webSearch
    }
  }

  public struct AppleDocInfo: Sendable {
    public let xcodeDocsVersion: String
    public let usesBrotli: Bool

    public init(xcodeDocsVersion: String, usesBrotli: Bool) {
      self.xcodeDocsVersion = xcodeDocsVersion
      self.usesBrotli = usesBrotli
    }
  }

  public let bundleIdentifier: String
  public let bundleVersion: String
  public let bundleDisplayName: String

  public let format: Self.Format
  public let generatorFamily: String?
  public let platformFamily: Self.PlatformFamily
  public let nameShorteningFamily: String?

  public let isJavaScriptEnabled: Bool
  public let fallbackURL: URL?
  public let shouldBlockContents: Bool

  public let declaredInStyle: Bool

  public let indexPagePath: String?

  public let keyword: Self.Keyword

  public let appleDocInfo: AppleDocInfo?

  public init(
    bundleIdentifier: String,
    bundleVersion: String,
    bundleDisplayName: String,
    format: Format,
    platformFamily: PlatformFamily,
    generatorFamily: String?,
    nameShorteningFamily: String?,
    isJavaScriptEnabled: Bool,
    fallbackURL: URL?,
    shouldBlockContents: Bool,
    declaredInStyle: Bool,
    indexPagePath: String?,
    keyword: Keyword,
    appleDocInfo: AppleDocInfo?
  ) {
    self.bundleIdentifier = bundleIdentifier
    self.bundleVersion = bundleVersion
    self.bundleDisplayName = bundleDisplayName
    self.format = format
    self.platformFamily = platformFamily
    self.generatorFamily = generatorFamily
    self.nameShorteningFamily = nameShorteningFamily
    self.isJavaScriptEnabled = isJavaScriptEnabled
    self.fallbackURL = fallbackURL
    self.shouldBlockContents = shouldBlockContents
    self.declaredInStyle = declaredInStyle
    self.indexPagePath = indexPagePath
    self.keyword = keyword
    self.appleDocInfo = appleDocInfo
  }

}

public struct Docset: LibraryRecord, Sendable {

  public var uuid: UUID
  public var uuidString: String
  public var name: String
  public var version: DocsetVersion
  public var installedAsLatestVersion: Bool
  public var latestVersion: DocsetVersion?
  public var repository: RepositoryIdentifier
  public var identifier: String
  public var versionIndependentIdentifier: String

  public let path: String
  public let icon: EntryIcon

  private let docsetInfo: DocsetInfo

  // MARK: Docset Info Properties

  public var displayName: String { docsetInfo.bundleDisplayName }

  public var generatorFamily: String? { docsetInfo.generatorFamily }
  public var platformFamily: DocsetInfo.PlatformFamily { docsetInfo.platformFamily }

  public var isJavaScriptEnabled: Bool { docsetInfo.isJavaScriptEnabled }
  public var fallbackURL: URL? { docsetInfo.fallbackURL }

  public var indexPagePath: String? { docsetInfo.indexPagePath }
  public var keyword: DocsetInfo.Keyword { docsetInfo.keyword }

  public var isAppleAPIDocset: Bool { docsetInfo.platformFamily.isApple }

  public init(
    installation: DocsetInstallation,
    path: String,
    docsetInfo: DocsetInfo,
    icon: EntryIcon
  ) {
    self.uuid = installation.uuid
    self.uuidString = installation.uuidString
    self.name = installation.name
    self.version = installation.version
    self.installedAsLatestVersion = installation.installedAsLatestVersion
    self.latestVersion = installation.latestVersion
    self.repository = installation.repository
    self.identifier = installation.identifier
    self.versionIndependentIdentifier = installation.versionIndependentIdentifier

    self.path = path
    self.docsetInfo = docsetInfo
    self.icon = icon
  }

}

extension Docset: CustomStringConvertible {

  public var description: String {
    return "Docset(identifier: \(identifier), path: \(path))"
  }

}

extension Docset: EntryIconProvider {

  public static let defaultIconImage: IdentifiableImage = {
    let symbolName = "books.vertical"
    #if os(iOS)
    return IdentifiableImage(
      image: PlatformImage(
        systemName: symbolName,
        withConfiguration: PlatformImage.SymbolConfiguration(
          pointSize: 16
        )
      )!,
      id: symbolName
    )
    #else
    return IdentifiableImage(
      image: PlatformImage(
        systemSymbolName: symbolName,
        accessibilityDescription: nil
      )!
      .withSymbolConfiguration(
        PlatformImage.SymbolConfiguration(
          pointSize: 16,
          weight: .regular
        )
      )!,
      id: symbolName
    )
    #endif
  }()

}

extension Docset: Hashable {

  public static func == (lhs: Self, rhs: Self) -> Bool {
    return lhs.uuid == rhs.uuid
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(uuid)
  }

}
