//
// Copyright (C) 2023 Bolt Contributors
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

import FactoryKit

import BoltRxSwift
import BoltServices
import BoltURLSchemes
import BoltUtils

public extension Container {

  var distributionService: Factory<DistributionService?> { self { nil }.cached }
  var analyticsService: Factory<AnalyticsService?> { self { nil }.cached }
  var crashesService: Factory<CrashesService?> { self { nil }.cached }

}

public protocol DistributionService {

  @MainActor
  func checkForUpdate()

}

public enum LookupSearchScope: Equatable {
  case types
  case docPage
  case tableOfContents
}

public enum AppleDocLanguage: Sendable, Equatable {
  case swift, objc
}

public enum SceneAction {

  case lookupListVisibilityChange(_: Bool)
  case updateLookupSearchScope(_: LookupSearchScope)
  case updateCurrentDocset(_: Docset)
  case updateDocPageCurrentURL(_: URL?)
  case updateCanShareCurrentDocPage(_: Bool)
  case updateLookupSceneTitle(_: String)
  case updateLookupHasTableOfContents(_: Bool)
  case updateLookupAppleDocCurrentLanguage(_: AppleDocLanguage)
  case docPageLoadURL(_: URL)
  case findInPage(query: String)
  case findPreviousInPage
  case findNextInPage
  case updateFindInPageCurrentIndex(_: Int)
  case updateFindInPageTotalResults(_: Int)

  case onPresentLibrary
  case onPresentSettings
  case onPresentDownloads
  case onPresentUpdates

}

public class SceneState: HasDisposeBag {

  private let _onPresentLibrary = PublishRelay<Void>()
  public lazy var onPresentLibrary: Signal<Void> = { _onPresentLibrary.asSignal() }()

  private let _onPresentSettings = PublishRelay<Void>()
  public lazy var onPresentSettings: Signal<Void> = { _onPresentSettings.asSignal() }()

  private let _onPresentDownloads = PublishRelay<Void>()
  public lazy var onPresentDownloads: Signal<Void> = { _onPresentDownloads.asSignal() }()

  private let _onPresentDocsetUpdates = PublishRelay<Void>()
  public lazy var onPresentDocsetUpdates: Signal<Void> = {
    return _onPresentDocsetUpdates.asSignal()
  }()

  private let _lookupListVisible = BehaviorRelay<Bool>(value: false)
  public lazy var lookupListVisible: Driver<Bool> = { _lookupListVisible.asDriver() }()

  private let _lookupSearchScope = BehaviorRelay<LookupSearchScope>(value: .types)
  public var lookupSearchScopeValue: LookupSearchScope { _lookupSearchScope.value }
  public lazy var lookupSearchScope: Driver<LookupSearchScope> = { _lookupSearchScope.asDriver() }()

  private let _currentDocset = BehaviorRelay<Docset?>(value: nil)
  public var currentDocsetValue: Docset? { _currentDocset.value }
  public lazy var currentDocset: Driver<Docset?> = { _currentDocset.asDriver() }()

  private let _docPageCurrentURL = BehaviorRelay<URL?>(value: nil)
  public lazy var docPageCurrentURL: Driver<URL?> = { _docPageCurrentURL.asDriver() }()

  private let _canShareCurrentDocPage = BehaviorRelay<Bool>(value: false)
  public lazy var canShareCurrentDocPage: Driver<Bool> = { _canShareCurrentDocPage.asDriver() }()

  private let _lookupSceneTitle = BehaviorRelay<String>(value: "")
  public lazy var lookupSceneTitle: Driver<String> = { _lookupSceneTitle.asDriver() }()

  private let _lookupHasTableOfContents = BehaviorRelay<Bool>(value: false)
  public lazy var lookupHasTableOfContents: Driver<Bool> = { _lookupHasTableOfContents.asDriver() }()

  private let _lookupAppleDocCurrentLanguage = BehaviorRelay<AppleDocLanguage>(value: .swift)
  public var lookupAppleDocCurrentLanguage: AppleDocLanguage { _lookupAppleDocCurrentLanguage.value }
  public lazy var lookupAppleDocCurrentLanguageDriver: Driver<AppleDocLanguage> = { _lookupAppleDocCurrentLanguage.asDriver() }()

  private let _docPageLoadURL = PublishRelay<URL>()
  public lazy var docPageLoadURL: Signal<URL> = { _docPageLoadURL.asSignal() }()

  private let _findInPageQuery = PublishRelay<String>()
  public lazy var findInPageQuery: Signal<String> = { _findInPageQuery.asSignal() }()

  private let _findPreviousInPage = PublishRelay<Void>()
  public lazy var findPreviousInPage: Signal<Void> = { _findPreviousInPage.asSignal() }()

  private let _findNextInPage = PublishRelay<Void>()
  public lazy var findNextInPage: Signal<Void> = { _findNextInPage.asSignal() }()

  private let _findInPageCurrentIndex = PublishRelay<Int>()
  public lazy var findInPageCurrentIndex: Signal<Int> = { _findInPageCurrentIndex.asSignal() }()

  private let _findInPageTotalResults = PublishRelay<Int>()
  public lazy var findInPageTotalResults: Signal<Int> = { _findInPageTotalResults.asSignal() }()

  public let actions = PublishRelay<SceneAction>()

  public func dispatch(action: SceneAction) {
    switch action {
    case let .lookupListVisibilityChange(visibility):
      _lookupListVisible.accept(visibility)
    case let .updateLookupSearchScope(value):
      _lookupSearchScope.accept(value)
    case let .updateCurrentDocset(docset):
      _currentDocset.accept(docset)
    case let .updateDocPageCurrentURL(url):
      _docPageCurrentURL.accept(url)
    case let .updateCanShareCurrentDocPage(value):
      _canShareCurrentDocPage.accept(value)
    case let .updateLookupSceneTitle(title):
      _lookupSceneTitle.accept(title)
    case let .updateLookupHasTableOfContents(value):
      _lookupHasTableOfContents.accept(value)
    case let .updateLookupAppleDocCurrentLanguage(language):
      _lookupAppleDocCurrentLanguage.accept(language)
    case let .docPageLoadURL(url):
      _docPageLoadURL.accept(url)
    case let .findInPage(query: query):
      _findInPageQuery.accept(query)
    case .findPreviousInPage:
      _findPreviousInPage.accept(())
    case .findNextInPage:
      _findNextInPage.accept(())
    case let .updateFindInPageCurrentIndex(value):
      _findInPageCurrentIndex.accept(value)
    case let .updateFindInPageTotalResults(value):
      _findInPageTotalResults.accept(value)
    case .onPresentLibrary:
      _onPresentLibrary.accept(())
    case .onPresentSettings:
      _onPresentSettings.accept(())
    case .onPresentDownloads:
      _onPresentDownloads.accept(())
    case .onPresentUpdates:
      _onPresentDocsetUpdates.accept(())
    }
  }

  public init() {
    actions
      .subscribe(on: MainScheduler.instance)
      .subscribe(with: self) { owner, action in
        owner.dispatch(action: action)
      }
      .disposed(by: disposeBag)
  }

}
