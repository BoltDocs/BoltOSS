//
// Copyright (C) 2025 Bolt Contributors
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

import UIKit

import BoltBrowserUI
import BoltDatabase
import BoltDocsets
import BoltLocalizations
import BoltModuleExports
import BoltRxSwift
import BoltTypes
import BoltUIFoundation
import BoltUtils

import FactoryKit
import Logging
import Overture
import SnapKit

public final class LookupContentViewController: UIViewController, HasDisposeBag, LoggerProvider {

  @Injected(\.libraryDatabase)
  private var libraryDatabase: LibraryDatabase

  @Injected(\.docPageURLConverter)
  private var docPageURLConverter: DocPageURLConverter

  private let systemNavigationBarShadowColor: UIColor? = {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithOpaqueBackground()
    return appearance.shadowColor
  }()

  private let sceneState: SceneState
  private let routingState: LookupRoutingState

  private let browserViewController: BrowserViewController
  private let searchResultsController: LookupSearchResultsController

  private let scopeBar: LookupSearchScopeBar

  private let lookupSearchController: LookupSearchController

  private var toolbarManager: ToolbarManager!

  private lazy var toolbar = UIToolbar()

  private var toolbarMode: ToolbarMode = .normal {
    didSet {
      toolbarManager.mode = toolbarMode
    }
  }

  public init(sceneState: SceneState) {
    self.sceneState = sceneState
    self.routingState = LookupRoutingState(sceneState: sceneState)

    scopeBar = LookupSearchScopeBar()
    scopeBar.titles = LookupSearchScope.allCases.map { $0.displayTitle }

    browserViewController = BrowserViewController(sceneState: sceneState)
    searchResultsController = LookupSearchResultsController(sceneState: sceneState, routingState: routingState)

    lookupSearchController = LookupSearchController(
      sceneState: sceneState,
      routingState: routingState
    )

    super.init(nibName: nil, bundle: nil)

    let findInPageViewModel = FindInPageToolbarViewModel(sceneState: sceneState)
    toolbarManager = ToolbarManager(
      sceneState: sceneState,
      findInPageToolbarViewModel: findInPageViewModel,
      delegate: self
    )
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("\(#function) not implemented")
  }

  override public func viewDidLoad() {
    super.viewDidLoad()

    navigationController?.isToolbarHidden = false

    with(navigationItem) {
      $0.largeTitleDisplayMode = .never
      $0.searchController = lookupSearchController
      $0.hidesSearchBarWhenScrolling = false
      $0.preferredSearchBarPlacement = .stacked
    }

    let _ = lookupSearchController.view

    view.addSubview(scopeBar)
    scopeBar.snp.makeConstraints {
      $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide)
    }

    addChild(browserViewController) {
      view.addSubview($0)
      $0.snp.makeConstraints {
        $0.top.equalTo(view.safeAreaLayoutGuide)
        $0.bottom.equalToSuperview()
        $0.leading.trailing.equalTo(view.safeAreaLayoutGuide)
      }
    }

    updateScopeBarVisible(false)
    updateSearchResultsVisible(false)

    scopeBar.selectedIndexDidChange
      .emit(with: self) { owner, index in
        guard let selectedScope = SearchScope(index: index) else {
          return
        }
        owner.routingState.selectSearchScope(selectedScope)
      }
      .disposed(by: disposeBag)

    browserViewController.canGoBackDriver
      .drive(toolbarManager.backButtonEnabled)
      .disposed(by: disposeBag)

    browserViewController.canGoForwardDriver
      .drive(toolbarManager.forwardButtonEnabled)
      .disposed(by: disposeBag)

    browserViewController.currentURLDriver
      .drive(with: self) { owner, currentURL in
        owner.sceneState.dispatch(action: .updateDocPageCurrentURL(currentURL))
      }
      .disposed(by: disposeBag)

    browserViewController.pageVisitSignal
      .emit(with: self) { owner, visit in
        owner.recordHistory(visit)
      }
      .disposed(by: disposeBag)

    routingState.presentsLookupListDriver
      .drive(with: self) { owner, presentsLookupList in
        owner.updateSearchResultsVisible(presentsLookupList)
      }
      .disposed(by: disposeBag)

    routingState.searchScope
      .map { $0.index }
      .drive(scopeBar.selectedItemIndex)
      .disposed(by: disposeBag)

    routingState.hasTableOfContents
      .drive(with: self) { owner, hasTableOfContents in
        owner.scopeBar.titles = hasTableOfContents ? [
          LookupSearchScope.types.displayTitle,
          LookupSearchScope.docPage.displayTitle,
          LookupSearchScope.tableOfContents.displayTitle,
        ] : [
          LookupSearchScope.types.displayTitle,
          LookupSearchScope.docPage.displayTitle,
        ]
      }
      .disposed(by: disposeBag)

    Driver.combineLatest(
      sceneState.currentDocset,
      browserViewController.currentURLDriver
    )
    .map { currentDocset, currentURL -> Bool in
      guard let currentURL = currentURL else {
        return false
      }
      if currentURL.isHTTPURL {
        return true
      }
      guard let docset = currentDocset else {
        return false
      }
      return docset.canResolveOnlineURL(forPathFragment: currentURL.pathFragment)
    }
    .drive(with: self) { owner, canResolveOnlineURL in
      owner.sceneState.dispatch(action: .updateCanShareCurrentDocPage(canResolveOnlineURL))
    }
    .disposed(by: disposeBag)

    view.addSubview(toolbar)
    toolbar.snp.makeConstraints {
      $0.leading.trailing.bottom.equalTo(view.safeAreaLayoutGuide)
      #if targetEnvironment(macCatalyst)
      $0.bottom.equalToSuperview().inset(20)
      #else
      $0.bottom.equalTo(view.safeAreaLayoutGuide)
      #endif
    }

    sceneState.lookupListVisible
      .drive(with: self) { owner, lookupListVisible in
        owner.updateScopeBarVisible(lookupListVisible)
      }
      .disposed(by: disposeBag)

    Driver.combineLatest(
      sceneState.lookupListVisible,
      sceneState.lookupSearchScope
    )
    .drive(with: self) { owner, value in
      let (lookupListVisible, searchScope) = value
      owner.updateNavigationBarAppearance(
        forLookupListVisible: lookupListVisible,
        showsDocPage: searchScope == .docPage
      )
      let mode: ToolbarMode = {
        if lookupListVisible {
          return .search(scope: searchScope)
        } else {
          return .normal
        }
      }()
      owner.toolbarMode = mode
    }
    .disposed(by: disposeBag)

    // If current URL matches homePageURL, or URL is blank, display title from Docset
    Driver.combineLatest(
      browserViewController.titleDriver,
      browserViewController.currentURLDriver,
      sceneState.currentDocset
    )
    .map { pageTitle, currentURL, currentDocset -> String in
      guard let docset = currentDocset else {
        return "Browser-BrowserController-defaultTitle".boltLocalized
      }
      guard let currentURL = currentURL else {
        return docset.displayName
      }
      if currentURL.isBlank || currentURL == docset.indexPageURL {
        return docset.displayName
      }
      return pageTitle
    }
    .drive(with: self) { owner, title in
      owner.title = title
      owner.sceneState.dispatch(action: .updateLookupSceneTitle(title))
    }
    .disposed(by: disposeBag)
  }

  override public func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
    if presentedViewController == lookupSearchController {
      lookupSearchController.onDismiss(animated: flag)
    }
    super.dismiss(animated: flag, completion: completion)
  }

  // MARK: - Private

  func updateScopeBarVisible(_ visible: Bool) {
    scopeBar.isHidden = !visible
    browserViewController.view.snp.remakeConstraints { make in
      if visible {
        make.top.equalTo(scopeBar.snp.bottom)
      } else {
        make.top.equalTo(view.safeAreaLayoutGuide)
      }
      make.bottom.equalToSuperview()
      make.leading.trailing.equalTo(view.safeAreaLayoutGuide)
    }
  }

  private func updateSearchResultsVisible(_ visible: Bool) {
    if visible {
      addChild(searchResultsController) {
        view.addSubview($0)
        $0.snp.makeConstraints {
          $0.top.equalTo(scopeBar.snp.bottom)
          $0.leading.trailing.bottom.equalToSuperview()
        }
      }
    } else {
      removeChild(searchResultsController) {
        $0.removeFromSuperview()
      }
    }
  }

  private func updateNavigationBarAppearance(
    forLookupListVisible lookupVisible: Bool,
    showsDocPage: Bool
  ) {
    if navigationItem.standardAppearance == nil {
      navigationItem.standardAppearance = UINavigationBarAppearance()
    }
    if navigationItem.scrollEdgeAppearance == nil {
      navigationItem.scrollEdgeAppearance = UINavigationBarAppearance()
    }

    if lookupVisible, !showsDocPage {
      navigationItem.standardAppearance?.configureWithDefaultBackground()
      navigationItem.scrollEdgeAppearance?.configureWithDefaultBackground()
    } else {
      navigationItem.standardAppearance?.configureWithDefaultBackground()
      navigationItem.standardAppearance?.shadowColor = systemNavigationBarShadowColor
      navigationItem.scrollEdgeAppearance?.configureWithDefaultBackground()
    }
  }

  private func presentActivityViewController(forURL url: URL) {
    let activityViewController = UIActivityViewController(
      activityItems: [url],
      applicationActivities: [ SafariActivity() ]
    )
    present(activityViewController, animated: true)
  }

  private func pagePath(for url: URL?) -> String? {
    guard let url, !url.isBlank else {
      return nil
    }
    if let path = docPageURLConverter.pagePath(forURL: url) {
      return path
    } else if url.isHTTPURL {
      return url.absoluteString
    }
    return nil
  }

  private func recordHistory(_ visit: PageVisit) {
    guard
      let docset = sceneState.currentDocsetValue,
      let path = pagePath(for: visit.url)
    else {
      return
    }
    let item = HistoryItem(
      title: !visit.title.isEmpty ? visit.title : "Lookup-AddToBookMark-defaultTitle".boltLocalized,
      path: path,
      docsetID: docset.versionIndependentIdentifier,
      visitedAt: visit.visitedAt
    )
    do {
      try libraryDatabase.upsertHistoryItem(item)
    } catch {
      Self.logger.error("Failed to record history for page visit: \(visit), error: \(error)")
    }
  }

  private func toggleCurrentPageBookmark() {
    guard
      let docset = sceneState.currentDocsetValue,
      let path = pagePath(for: browserViewController.currentURL)
    else {
      return
    }
    let title = {
      if !browserViewController.titleValue.isEmpty {
        return browserViewController.titleValue
      }
      return "Lookup-AddToBookMark-defaultTitle".boltLocalized
    }()
    let bookmark = Bookmark(title: title, path: path, docsetID: docset.versionIndependentIdentifier)
    do {
      _ = try libraryDatabase.toggleBookmark(bookmark)
    } catch {
      Self.logger.error("Failed to toggle bookmark: \(bookmark), error: \(error)")
    }
  }

}

extension LookupContentViewController: ToolbarManagerDelegate {

  func toolbarManagerDidTapGoBack(_ toolbarManager: ToolbarManager) {
    browserViewController.goBack()
  }

  func toolbarManagerDidTapGoForward(_ toolbarManager: ToolbarManager) {
    browserViewController.goForward()
  }

  func toolbarManagerDidTapTableOfContents(_ toolbarManager: ToolbarManager) {
    lookupSearchController.presentTableOfContents()
  }

  func toolbarManagerDidTapBookmarkAndHistory(_ toolbarManager: ToolbarManager) {
    guard let docset = sceneState.currentDocsetValue else {
      return
    }

    let context = LookupSheetContext(
      docset: docset,
      currentPage: {
        guard let path = pagePath(for: browserViewController.currentURL) else {
          return nil
        }
        return LookupSheetContext.CurrentPage(
          path: path,
          title: browserViewController.titleValue
        )
      }()
    )

    LookupSheetViewController.present(from: self, context: context, delegate: self)
  }

  func toolbarManagerDidTapZoomIn(_ toolbarManager: ToolbarManager) {
    browserViewController.zoomIn()
  }

  func toolbarManagerDidTapZoomOut(_ toolbarManager: ToolbarManager) {
    browserViewController.zoomOut()
  }

  func toolbarManagerDidTapBookmark(_ toolbarManager: ToolbarManager) {
    toggleCurrentPageBookmark()
  }

  func toolbarManagerGetBookmarkItemStatus(_ toolbarManager: ToolbarManager) -> ToolbarItemStatus {
    guard
      let docset = sceneState.currentDocsetValue,
      let path = pagePath(for: browserViewController.currentURL)
    else {
      return .disabled
    }
    let isBookmarked = (try? libraryDatabase.containsBookmark(forPath: path, docsetID: docset.versionIndependentIdentifier)) ?? false
    return isBookmarked ? .selected : .normal
  }

  func toolbarManagerDidTapShare(_ toolbarManager: ToolbarManager) {
    guard let currentURL = browserViewController.currentURL else {
      return
    }
    if currentURL.isHTTPURL {
      presentActivityViewController(forURL: currentURL)
      return
    }
    guard let docset = sceneState.currentDocsetValue else {
      return
    }
    if let onlinePageURL = docset.onlineURL(forPathFragment: currentURL.pathFragment) {
      presentActivityViewController(forURL: onlinePageURL)
    }
  }

  func toolbarManager(_ toolbarManager: ToolbarManager, updateToolbarItems items: [UIBarButtonItem]) {
    if case .normal = toolbarMode {
      toolbarItems = items
      toolbar.items = []
    } else {
      toolbar.items = items
      toolbarItems = []
    }
  }

}

extension LookupContentViewController: LookupSheetViewControllerDelegate {

  func lookupSheetViewControllerOnToggleBookmark(_ viewController: LookupSheetViewController) {
    toggleCurrentPageBookmark()
  }

  func lookupSheetViewController(_ viewController: LookupSheetViewController, didSelectPageWithPath path: String) {
    if
      let docset = sceneState.currentDocsetValue,
      let url = docPageURLConverter.url(
        forEntryPath: path,
        docsetUUID: docset.uuidString,
        isAppleAPIDocset: docset.isAppleAPIDocset
      )
    {
      sceneState.dispatch(action: .docPageLoadURL(url))
    }
  }

}
