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
import UIKit

import FactoryKit
import RxCocoa
import RxSwift

import BoltModuleExports
import BoltRxSwift
import BoltServices
import BoltUIFoundation
import BoltUtils
import RoutableNavigation

struct LookupRouteElement: RouteElement {

  enum RoutingType: Equatable {

    case initial
    case types(docset: Docset, type: EntryType)
    case entries(docset: Docset)

    var hash: String {
      switch self {
      case .initial:
        return "initial"
      case let .types(docset: docset, type: type):
        return "types_\(docset.identifier)_\(type.singular)"
      case let .entries(docset: docset):
        return "entries_\(docset.identifier)"
      }
    }

  }

  let routingType: RoutingType
  let routeHash: String

  init(type: RoutingType) {
    self.routingType = type
    self.routeHash = type.hash
  }

}

final class LookupRoutingState: HasDisposeBag {

  @Injected(\.docPageURLConverter)
  private var docPageURLConverter: DocPageURLConverter

  private let sceneState: SceneState
  let routingCoordinator = NavigationRouteCoordinator<LookupRouteElement>()

  private var preservedSearchQuery = ""

  init(sceneState: SceneState) {
    self.sceneState = sceneState

    sceneState.currentDocset
      .drive(with: self) { owner, _ in
        owner.clearRoutingState()
      }
      .disposed(by: disposeBag)

    searchQuery
      .filter { _ in sceneState.lookupSearchScopeValue == .docPage }
      .drive(with: self) { owner, query in
        owner.sceneState.dispatch(action: .findInPage(query: query))
      }
      .disposed(by: disposeBag)
  }

  func setupScopeRouting() {
    sceneState.currentDocset
      .drive(with: self) { owner, docset in
        if let docset = docset {
          owner.routingCoordinator.changeRoute([LookupRouteElement(type: .entries(docset: docset))])
        } else {
          owner.routingCoordinator.changeRoute([LookupRouteElement(type: .initial)])
        }
      }
      .disposed(by: disposeBag)
  }

  var searchScope: Driver<SearchScope> { sceneState.lookupSearchScope }

  var docPageCurrentURL: Driver<URL?> { sceneState.docPageCurrentURL }

  var sceneTitle: Driver<String> { sceneState.lookupSceneTitle }

  var hasTableOfContents: Driver<Bool> { sceneState.lookupHasTableOfContents }

  var appleDocCurrentLanguage: Driver<AppleDocLanguage> { sceneState.lookupAppleDocCurrentLanguageDriver }

  private let searchQueryRelay = BehaviorRelay<String>(value: "")
  lazy var searchQuery: Driver<String> = { searchQueryRelay.asDriver() }()

  lazy var presentsLookupListDriver: Driver<Bool> = {
    Driver.combineLatest(
      sceneState.lookupListVisible,
      sceneState.lookupSearchScope
    )
    .map { lookupListVisible, searchScope in
      return lookupListVisible &&
        (searchScope == .types || searchScope == .tableOfContents)
    }
  }()
  var presentsLookupList: Bool { sceneState.lookupSearchScopeValue == .types }

  private let updateSearchTextRelay = PublishRelay<String>()
  lazy var updateSearchText: Signal<String> = { updateSearchTextRelay.asSignal() }()

  private let dismissSearchSubject = PublishSubject<Void>()
  lazy var dismissSearchDriver: Signal<Void> = { dismissSearchSubject.asSignalOnErrorJustIgnore() }()

  lazy var tokenColor: Driver<BoltColorResource?> = {
    return routingCoordinator.currentRoute
      .map { route -> BoltColorResource? in
        guard route.elements.count >= 2 else {
          return nil
        }

        let secondElement = route.elements[1]

        switch secondElement.routingType {
        case .initial:
          return nil
        case .entries:
          return nil
        case let .types(_, type):
          return type.colorResource
        }
      }
      .asDriver()
  }()

  lazy var searchTokens: Driver<[UISearchToken]> = {
    return Driver.combineLatest(sceneState.lookupSearchScope, routingCoordinator.currentRoute)
      .map { searchScope, currentRoute -> [UISearchToken] in
        let routeTokens = currentRoute.elements.compactMap { element -> UISearchToken? in
          switch element.routingType {
          case .initial:
            return nil
          case .entries:
            return nil
          case let .types(_, type):
            // images should be manually resized for UISearchToken
            let image = type.iconImage.image.resized(to: CGSize(width: 16, height: 16))
            return UISearchToken(icon: image, text: type.plural)
          }
        }
        let scopeToken = { () -> UISearchToken? in
          switch searchScope {
          case .types:
            if RuntimeEnvironment.showsHomeSearchToken, routeTokens.isEmpty {
              return UISearchToken.token(withSymbolName: "house")
            }
            return nil
          case .docPage:
            return UISearchToken.token(withSymbolName: "doc.text")
          case .tableOfContents:
            return UISearchToken.token(withSymbolName: "list.bullet")
          }
        }()
        return routeTokens + [scopeToken].compactMap { $0 }
      }
  }()

  // MARK: - Interfaces

  func updateHasTableOfContents(_ value: Bool) {
    sceneState.dispatch(action: .updateLookupHasTableOfContents(value))
  }

  func updateSearchQuery(_ query: String) {
    searchQueryRelay.accept(query)
  }

  func dismissSearch() {
    dismissSearchSubject.onNext(())
  }

  func selectSearchScope(_ searchScope: SearchScope) {
    switch searchScope {
    case .types:
      sceneState.dispatch(action: .updateLookupSearchScope(.types))
      restoreSearchQuery()
    case .docPage, .tableOfContents:
      preserveSearchQuery()
      sceneState.dispatch(action: .updateLookupSearchScope(searchScope))
    }
  }

  func selectEntry(docset: Docset, entry: Entry) {
    guard let url = docPageURLConverter.url(
      forEntryPath: entry.path,
      docsetUUID: docset.uuidString,
      isAppleAPIDocset: docset.isAppleAPIDocset
    ) else {
      return
    }

    preserveSearchQuery()

    sceneState.dispatch(action: .docPageLoadURL(url))
    sceneState.dispatch(action: .updateLookupSearchScope(.docPage))
  }

  func deselectEntryOrPop() {
    switch sceneState.lookupSearchScopeValue {
    case .types:
      let routeElements = routingCoordinator.currentRouteValue.elements
      if let lastElement = routeElements.last {
        if case .entries = lastElement.routingType { } else {
          routingCoordinator.pop()
        }
      }
    case .docPage, .tableOfContents:
      sceneState.dispatch(action: .updateLookupSearchScope(.types))
      restoreSearchQuery()
    }
  }

  func onChangeSearchActive(_ active: Bool) {
    sceneState.dispatch(action: .lookupListVisibilityChange(active))
  }

  // MARK: - Private

  private func clearRoutingState() {
    preservedSearchQuery = ""
    updateSearchTextRelay.accept("")
    dismissSearchSubject.onNext(())
    sceneState.dispatch(action: .lookupListVisibilityChange(false))
    sceneState.dispatch(action: .updateLookupSearchScope(.types))
  }

  private func preserveSearchQuery() {
    preservedSearchQuery = searchQueryRelay.value
    searchQueryRelay.accept("")
    updateSearchTextRelay.accept("")
  }

  private func restoreSearchQuery() {
    updateSearchTextRelay.accept(preservedSearchQuery)
    searchQueryRelay.accept(preservedSearchQuery)
    preservedSearchQuery = ""
  }

}

private extension UISearchToken {

  static func token(withSymbolName symbolName: String) -> Self? {
    guard
      let tokenImage = UIImage(systemName: symbolName)?
        .withTintColor(UIColor.white)
    else {
      return nil
    }
    return imageOnlyToken(withImage: tokenImage)
  }

}
