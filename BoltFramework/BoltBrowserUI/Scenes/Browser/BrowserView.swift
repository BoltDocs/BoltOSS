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

import UIKit
import WebKit

import Logging
import Overture
import RxCocoa
import RxSwift
import RxWebKit
import SnapKit

import BoltBrowserUIResources
import BoltRxSwift
import BoltServices
import BoltTypes
import BoltUtils

final class BrowserView: UIView, LoggerProvider {

  lazy var url: Binder<URL> = {
    Binder<URL>(webView) { target, url in
      target.load(URLRequest(url: url))
    }
  }()

  lazy var canGoBack: Driver<Bool> = {
    return webView.rx.canGoBack.asDriverOnErrorJustIgnore()
  }()

  lazy var canGoForward: Driver<Bool> = {
    return webView.rx.canGoForward.asDriverOnErrorJustIgnore()
  }()

  var currentURL: URL? {
    return webView.url
  }

  lazy var currentURLDriver: Driver<URL?> = {
    return webView.rx.url.asDriverOnErrorJustIgnore()
  }()

  private var titleRelay = BehaviorRelay<String>(value: "")
  lazy var title: Driver<String> = {
    return titleRelay.asDriverOnErrorJustIgnore()
  }()

  lazy var estimatedProgress: Driver<Double> = {
    return webView.rx.estimatedProgress
      .asDriverOnErrorJustIgnore()
  }()

  private let pageVisitRelay = BehaviorRelay<PageVisit?>(value: nil)
  lazy var pageVisitSignal: Signal<PageVisit> = {
    pageVisitRelay
      .compactMap { $0 }
      .asSignal(onErrorSignalWith: .never())
  }()

  private let findInPageCurrentIndexSubject = PublishRelay<Int>()
  lazy var findInPageCurrentIndex: Signal<Int> = { findInPageCurrentIndexSubject.asSignal() }()

  private let findInPageTotalResultsSubject = PublishRelay<Int>()
  lazy var findInPageTotalResults: Signal<Int> = { findInPageTotalResultsSubject.asSignal() }()

  private var webView: WKWebView!

  private var scaleFactor: CGFloat = 1.0 {
    didSet {
      updatePageZoom(scaleFactor)
    }
  }

  private var isAppleAPIDocset: Bool

  private var disposeBag = DisposeBag()

  init(
    initialPage: WebContent,
    enablesJavaScript: Bool,
    isAppleAPIDocset: Bool
  ) {
    self.isAppleAPIDocset = isAppleAPIDocset

    super.init(frame: .zero)

    setupWebView(initialPage: initialPage, enablesJavaScript: enablesJavaScript)
  }

  private func setupWebView(initialPage: WebContent, enablesJavaScript: Bool) {
    let isAppleAPIDocset = isAppleAPIDocset

    let configuration = update(WKWebViewConfiguration()) {
      let pagePreferences = update(WKWebpagePreferences()) {
        $0.allowsContentJavaScript = enablesJavaScript
        $0.preferredContentMode = UserDefaults.standard.enablesDesktopMode ? .desktop : .recommended
      }

      let userContentController = update(WKUserContentController()) {
        if
          let scriptPath = Bundle.boltBrowserUI.path(forResource: "Assets/FindInPage", ofType: "js"),
          let script = try? String(contentsOfFile: scriptPath, encoding: .utf8)
        {
          $0.addUserScript(
            WKUserScript(
              source: script,
              injectionTime: .atDocumentEnd,
              forMainFrameOnly: true
            )
          )
        }
        let findInPageHandler = FindInPageMessageHandler(delegate: self)
        $0.add(findInPageHandler, name: findInPageHandler.name)
        if isAppleAPIDocset {
          let appleDocMessageHandler = AppleDocMessageHandler(delegate: self)
          $0.add(appleDocMessageHandler, name: appleDocMessageHandler.name)
        }
      }

      $0.websiteDataStore = UserDefaults.standard.disablesPrivateBrowsing ? .default() : .nonPersistent()
      $0.defaultWebpagePreferences = pagePreferences
      $0.setURLSchemeHandler(DocsetFileURLSchemeHandler(), forURLScheme: DocsetFileURLScheme.scheme)
      if isAppleAPIDocset {
        $0.setURLSchemeHandler(AppleDocURLSchemeHandler(), forURLScheme: AppleDocURLScheme.scheme)
      }
      $0.userContentController = userContentController
    }

    webView = update(WKWebView(frame: .zero, configuration: configuration)) {
      $0.navigationDelegate = self
    }

    webView.rx.title
      .subscribe(with: self) { owner, title in
        owner.updateCurrentPageVisitTitleIfNeeded(for: owner.webView)
        owner.titleRelay.accept(title ?? "")
      }
      .disposed(by: disposeBag)

    let scrollView = webView.scrollView
    scrollView.keyboardDismissMode = .interactiveWithAccessory

    if UserDefaults.standard.webViewInspectable {
      webView.isInspectable = true
    }

    webView.allowsBackForwardNavigationGestures = false

    webView.evaluateJavaScript("navigator.userAgent") { [weak self] result, error in
      if let error = error {
        Self.logger.error("evaluateJavaScript(navigator.userAgent) failed: \(error)")
        return
      }
      guard
        let self = self,
        let userAgent = result as? String,
        let customUserAgent = customUserAgent(forUserAgent: userAgent)
      else {
        return
      }
      webView.customUserAgent = customUserAgent
    }

    addSubview(webView)
    webView.snp.makeConstraints {
      $0.edges.equalTo(self)
    }

    switch initialPage {
    case let .url(url):
      webView.load(URLRequest(url: url))
    case let .fileURL(url, baseURL):
      webView.loadFileURL(url, allowingReadAccessTo: baseURL)
    case let .html(htmlString):
      webView.loadHTMLString(htmlString, baseURL: nil)
    }

  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("\(#function) is not implemented")
  }

  // MARK: - Methods

  func goBack() {
    webView.goBack()
  }

  func goForward() {
    webView.goForward()
  }

  func zoomIn() {
    scaleFactor += 0.25
  }

  func zoomOut() {
    scaleFactor -= 0.25
  }

  func findInPage(query: String) {
    Self.logger.debug("find in page with query: \(query)")
    let escapedQuery = query.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    webView.evaluateJavaScript("window.__bolt__.find(\"\(escapedQuery)\")")
  }

  func findPreviousInPage() {
    webView.evaluateJavaScript("window.__bolt__.findPrevious()")
  }

  func findNextInPage() {
    webView.evaluateJavaScript("window.__bolt__.findNext()")
  }

  // MARK: - Private

  private func customUserAgent(forUserAgent userAgent: String) -> String? {
    let appVersion = InfoValues.appVersion
    guard !userAgent.isEmpty, !appVersion.isEmpty else {
      return nil
    }
    return userAgent + " Bolt/\(appVersion)"
  }

  private func updatePageZoom(_ scaleFactor: CGFloat) {
    // Use the private `viewScale` property to properly handle page zooming.
    // See also: https://github.com/mozilla-mobile/firefox-ios/blob/a4d5dbf/BrowserKit/Sources/WebEngine/WKWebview/WKEngineSession.swift#L295
    webView.setValue(scaleFactor, forKey: "viewScale")
  }

}

extension BrowserView: WKNavigationDelegate {

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    emitPageVisitIfNeeded(for: webView)
  }

  @objc(_webView:navigation:didSameDocumentNavigation:)
  // swiftlint:disable:next attributes
  func webView(_ webView: WKWebView, navigation: WKNavigation?, didSameDocumentNavigation navigationType: Int) {
    emitPageVisitIfNeeded(for: webView)
  }

  private func emitPageVisitIfNeeded(for webView: WKWebView) {
    guard let url = webView.url else {
      return
    }
    pageVisitRelay.accept(PageVisit(url: url, title: webView.title ?? "", visitedAt: Date()))
  }

  private func updateCurrentPageVisitTitleIfNeeded(for webView: WKWebView) {
    if
      var pageVisit = pageVisitRelay.value,
      pageVisit.url == webView.url,
      let title = webView.title,
      !title.isEmpty,
      title != pageVisit.title
    {
      pageVisit.title = title
      pageVisitRelay.accept(pageVisit)
    }
  }

}

extension BrowserView: FindInPageMessageHandlerDelegate {

  func findInPageHandler(
    _: FindInPageMessageHandler,
    didUpdateCurrentResult currentResult: Int
  ) {
    findInPageCurrentIndexSubject.accept(currentResult)
  }

  func findInPageHandler(
    _: FindInPageMessageHandler,
    didUpdateTotalResults totalResults: Int
  ) {
    findInPageTotalResultsSubject.accept(totalResults)
  }

}

extension BrowserView: AppleDocMessageHandlerDelegate {

  func appleDocMessageHandlerDidRender(_: AppleDocMessageHandler) { }

  func appleDocMessageHandlerDidRequestCodeColors(_: AppleDocMessageHandler) { }

}
