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

import Combine
import Foundation

import BoltDatabase
import BoltTypes
import BoltUtils

import FactoryKit
import Logging

public enum LibraryInstallationQueryResult: Hashable {

  case docset(_: Docset)
  case broken(_: DocsetInstallation)

  public var record: LibraryRecord {
    switch self {
    case let .docset(docset):
      return docset
    case let .broken(installation):
      return installation
    }
  }

}

public extension Container {

  var libraryDocsetsManager: Factory<LibraryDocsetsManager> { self { LibraryDocsetsManagerImp() }.cached }

}

public protocol LibraryDocsetsManager {

  var installedDocsets: [LibraryInstallationQueryResult] { get }
  var installedDocsetsPublisher: AnyPublisher<[LibraryInstallationQueryResult], Never> { get }

  var installedRecords: [LibraryRecord] { get }
  var installedRecordsPublisher: AnyPublisher<[LibraryRecord], Never> { get }

  func installOrUpdateDocset(forEntry entry: FeedEntry, usingTarix: Bool) -> AnyPublisher<InstallationProgress, Error>

  func installLocalDocset(forFeedEntry feedEntry: FeedEntry, atPath docsetPath: String) throws

  func uninstallDocset(forRecord record: LibraryRecord, deleteBookmarksAndHistory: Bool) throws

  func updateDocsetInstallation(_ update: DocsetInstallationUpdate) throws

  func updateInstalledDocsetsOrder(_ records: [LibraryRecord]) throws

  func updateDocsetLatestVersion(_ version: String, record: LibraryRecord) throws

}

final class LibraryDocsetsManagerImp: LibraryDocsetsManager, LoggerProvider {

  @Injected(\.libraryDatabase)
  private var libraryDatabase: LibraryDatabase

  @Injected(\.docsetInstaller)
  private var docsetInstaller: DocsetInstaller

  private var cancellables = Set<AnyCancellable>()

  private lazy var _installedDocsets = CurrentValueSubject<[LibraryInstallationQueryResult], Never>([])

  var installedDocsets: [LibraryInstallationQueryResult] {
    return _installedDocsets.value
  }

  var installedDocsetsPublisher: AnyPublisher<[LibraryInstallationQueryResult], Never> {
    return _installedDocsets
      .eraseToAnyPublisher()
  }

  var installedRecords: [LibraryRecord] {
    return _installedDocsets.value.map { result in
      switch result {
      case let .docset(docset):
        return docset
      case let .broken(installation):
        return installation
      }
    }
  }

  var installedRecordsPublisher: AnyPublisher<[LibraryRecord], Never> {
    return _installedDocsets
      .map { result in
        return result.map { res in
          switch res {
          case let .docset(docset):
            return docset
          case let .broken(installation):
            return installation
          }
        }
      }
      .eraseToAnyPublisher()
  }

  init() {
    libraryDatabase.allDocsetInstallations
      .map { array in
        array.compactMap { installation -> LibraryInstallationQueryResult in
          if let docset = LibraryDocsetsFileSystemBridge.docset(withInstallation: installation) {
            return .docset(docset)
          } else {
            return .broken(installation)
          }
        }
      }
      .assign(to: \.value, on: _installedDocsets)
      .store(in: &cancellables)
  }

  func installOrUpdateDocset(forEntry entry: FeedEntry, usingTarix: Bool) -> AnyPublisher<InstallationProgress, Error> {
    if entry.isTrackedAsLatest {
      let outdatedRecords = installedRecords.filter { record in
        return
          record.installedAsLatestVersion &&
          record.repository == entry.feed.repository &&
          record.name == entry.feed.id &&
          record.version.rawValue != entry.version
      }
      for record in outdatedRecords {
        Self.logger.info("DocsetUninstaller: uninstalling outdated record: \(record.identifier)")
        do {
          try uninstallDocset(forRecord: record, deleteBookmarksAndHistory: false)
        } catch {
          Self.logger.info("DocsetUninstaller: failed to uninstall outdated record: \(record.identifier), \(error)")
        }
      }
    }
    return docsetInstaller.installDocset(forEntry: entry, usingTarix: usingTarix)
  }

  func installLocalDocset(
    forFeedEntry feedEntry: FeedEntry,
    atPath docsetPath: String
  ) throws {
    let uuid = UUID()

    let fileManager = FileManager.default

    let newDocsetName = feedEntry.feed.id.appendingPathExtension("docset")

    let containerPath = LocalFileSystem.docsetsAbsolutePath
      .appendingPathComponent(uuid.uuidString)

    try fileManager.createDirectory(atPath: containerPath, withIntermediateDirectories: true)

    let destPath = containerPath
      .appendingPathComponent(newDocsetName)

    try fileManager.moveItem(atPath: docsetPath, toPath: destPath)

    try docsetInstaller.installDocset(
      forEntry: feedEntry,
      docsetPath: destPath,
      uuid: uuid
    )
  }

  // MARK: - Uninstall

  func uninstallDocset(forRecord record: LibraryRecord, deleteBookmarksAndHistory: Bool) throws {
    let installationPath = LocalFileSystem.docsetsAbsolutePath.appendingPathComponent(record.uuidString)
    if FileManager.default.fileExists(atPath: installationPath) {
      try FileManager.default.removeItem(atPath: installationPath)
    }

    try libraryDatabase.deleteDocsetInstallation(withUUID: record.uuid)

    let identifier = record.versionIndependentIdentifier

    if deleteBookmarksAndHistory {
      do {
        try libraryDatabase.deleteBookmarks(byDocsetID: identifier)
      } catch {
        Self.logger.warning("DocsetUninstaller: failed to delete bookmarks for record: \(record.identifier), error: \(error)")
      }
      do {
        try libraryDatabase.deleteHistoryItems(byDocsetID: identifier)
      } catch {
        Self.logger.warning("DocsetUninstaller: failed to delete histories for record: \(record.identifier), error: \(error)")
      }
    }
  }

  func updateDocsetInstallation(_ update: DocsetInstallationUpdate) throws {
    try libraryDatabase.updateDocsetInstallation(update)
  }

  func updateInstalledDocsetsOrder(_ records: [LibraryRecord]) throws {
    try libraryDatabase.updateDocsetInstallationOrder(records)
  }

  func updateDocsetLatestVersion(_ version: String, record: LibraryRecord) throws {
    try libraryDatabase.updateDocsetInstallation(
      DocsetInstallationUpdate(uuid: record.uuid, latestVersion: version)
    )
  }

}
