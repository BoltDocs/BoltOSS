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

import Overture
import RxCocoa
import RxSwift
import SnapKit

import BoltBrowserUIResources
import BoltLocalizations
import BoltModuleExports
import BoltRxSwift
import BoltServices
import BoltTypes
import BoltUtils

public final class BrowserViewController: UIViewController, HasDisposeBag {

  public enum InitialPage {
    case indexPage(title: String)
    case url(_: URL)
  }

  private var browserView: BrowserView!
  private var progressView: UIProgressView!

  private var browserViewDisposeBag = DisposeBag()

  private let sceneState: SceneState

  private var docset: Docset?

  private let titleRelay = BehaviorRelay<String>(value: "")
  public var titleValue: String { titleRelay.value }
  public lazy var titleDriver: Driver<String> = { titleRelay.asDriver() }()

  private let currentURLRelay = BehaviorRelay<URL?>(value: nil)
  public var currentURL: URL? { currentURLRelay.value }
  public lazy var currentURLDriver: Driver<URL?> = { currentURLRelay.asDriver() }()

  private let canGoBackRelay = BehaviorRelay<Bool>(value: false)
  public lazy var canGoBackDriver: Driver<Bool> = { canGoBackRelay.asDriver() }()

  private let canGoForwardRelay = BehaviorRelay<Bool>(value: false)
  public lazy var canGoForwardDriver: Driver<Bool> = { canGoForwardRelay.asDriver() }()

  private let pageVisitRelay = PublishRelay<PageVisit>()
  public lazy var pageVisitSignal: Signal<PageVisit> = { pageVisitRelay.asSignal() }()

  public init(sceneState: SceneState) {
    self.sceneState = sceneState
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("\(#function) not implemented")
  }

  override public func viewDidLoad() {
    super.viewDidLoad()

    view.backgroundColor = .systemBackground

    setupProgressView()

    sceneState.currentDocset
      .drive(with: self) { owner, docset in
        owner.docset = nil
        guard let docset = docset else {
          return
        }
        let initialPage: BrowserViewController.InitialPage
        if let indexPageURL = docset.indexPageURL {
          initialPage = .url(indexPageURL)
        } else {
          initialPage = .indexPage(title: docset.displayName)
        }
        owner.docset = docset
        owner.setupBrowserView(
          initialPage: initialPage,
          enablesJavaScript: docset.isJavaScriptEnabled,
          isAppleAPIDocset: docset.isAppleAPIDocset
        )
      }
      .disposed(by: disposeBag)

    sceneState.findInPageQuery
      .emit(with: self) { owner, query in
        owner.browserView.findInPage(query: query)
      }
      .disposed(by: disposeBag)

    sceneState.findPreviousInPage
      .emit(with: self) { owner, _ in
        owner.browserView.findPreviousInPage()
      }
      .disposed(by: disposeBag)

    sceneState.findNextInPage
      .emit(with: self) { owner, _ in
        owner.browserView.findNextInPage()
      }
      .disposed(by: disposeBag)
  }

  private func setupBrowserView(
    initialPage: InitialPage,
    enablesJavaScript: Bool,
    isAppleAPIDocset: Bool
  ) {
    browserViewDisposeBag = DisposeBag()
    browserView?.removeFromSuperview()

    let initialPage = Self.webContent(forInitialPage: initialPage)

    browserView = BrowserView(
      initialPage: initialPage,
      enablesJavaScript: enablesJavaScript,
      isAppleAPIDocset: isAppleAPIDocset
    )

    browserView.title
      .drive(titleRelay)
      .disposed(by: browserViewDisposeBag)

    browserView.currentURLDriver
      .drive(currentURLRelay)
      .disposed(by: browserViewDisposeBag)

    browserView.canGoBack
      .drive(canGoBackRelay)
      .disposed(by: browserViewDisposeBag)

    browserView.canGoForward
      .drive(canGoForwardRelay)
      .disposed(by: browserViewDisposeBag)

    browserView.pageVisitSignal
      .emit(to: pageVisitRelay)
      .disposed(by: browserViewDisposeBag)

    sceneState.docPageLoadURL
      .emit(to: browserView.url)
      .disposed(by: browserViewDisposeBag)

    browserView.estimatedProgress
      .map { Float($0) }
      .drive(progressView.rx.progress)
      .disposed(by: browserViewDisposeBag)

    browserView.estimatedProgress
      .map { $0 == 1.0 }
      .drive(progressView.rx.isHidden)
      .disposed(by: browserViewDisposeBag)

    browserView.findInPageCurrentIndex
      .emit(with: self) { owner, currentIndex in
        owner.sceneState.dispatch(action: .updateFindInPageCurrentIndex(currentIndex))
      }
      .disposed(by: browserViewDisposeBag)

    browserView.findInPageTotalResults
      .emit(with: self) { owner, totalResults in
        owner.sceneState.dispatch(action: .updateFindInPageTotalResults(totalResults))
      }
      .disposed(by: browserViewDisposeBag)

    view.insertSubview(browserView, belowSubview: progressView)
    browserView.snp.makeConstraints { make in
      make.edges.equalToSuperview()
    }
  }

  private func setupProgressView() {
    progressView = UIProgressView(progressViewStyle: .bar)
    view.addSubview(progressView)
    progressView.snp.makeConstraints { make in
      make.top.leading.trailing.equalToSuperview()
      make.height.equalTo(2)
    }
  }

  private static func webContent(forInitialPage initialPage: InitialPage) -> WebContent {
    switch initialPage {
    case let .indexPage(title):
      guard
        let htmlPath = Bundle.boltBrowserUI.path(forResource: "Assets/indexPage", ofType: "html"),
        let template = try? String(contentsOfFile: htmlPath, encoding: .utf8) else
      {
        return .url(.blank)
      }
      let localeString = Locale.current.identifier(.bcp47)
      let htmlString = template
        .replacingOccurrences(of: "{{LANG}}", with: localeString)
        .replacingOccurrences(of: "{{TITLE}}", with: title)
        .replacingOccurrences(of: "{{HINT}}", with: "Browser-BrowserController-indexPageHint".boltLocalized)
      return .html(htmlString)
    case let .url(url):
      return .url(url)
    }
  }

}

public extension BrowserViewController {

  func goBack() {
    browserView.goBack()
  }

  func goForward() {
    browserView.goForward()
  }

  func zoomIn() {
    browserView.zoomIn()
  }

  func zoomOut() {
    browserView.zoomOut()
  }

}
