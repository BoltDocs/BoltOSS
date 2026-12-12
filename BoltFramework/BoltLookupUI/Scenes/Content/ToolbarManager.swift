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

import Combine
import UIKit

import Overture
import SnapKit

import BoltLocalizations
import BoltModuleExports
import BoltRxSwift
import BoltUIFoundation
import BoltUtils

protocol ToolbarManagerDelegate: AnyObject {

  func toolbarManagerDidTapGoBack(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapGoForward(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapTableOfContents(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapBookmarkAndHistory(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapZoomIn(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapZoomOut(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapBookmark(_ toolbarManager: ToolbarManager)
  func toolbarManagerDidTapShare(_ toolbarManager: ToolbarManager)

  func toolbarManagerGetBookmarkItemStatus(_ toolbarManager: ToolbarManager) -> ToolbarItemStatus

  func toolbarManager(_ toolbarManager: ToolbarManager, updateToolbarItems items: [UIBarButtonItem])

}

enum ToolbarMode: Equatable {
  case normal
  case search(scope: SearchScope)
}

enum ToolbarItemStatus {
  case normal, selected, disabled
}

final class ToolbarManager: HasDisposeBag {

  private weak var delegate: ToolbarManagerDelegate?

  var mode: ToolbarMode = .normal {
    didSet {
      if mode != oldValue {
        updateToolbarItems(forMode: mode)
      }
    }
  }

  private let sceneState: SceneState
  private let findInPageViewModel: FindInPageToolbarViewModel

  private var cancellables = Set<AnyCancellable>()

  init(
    sceneState: SceneState,
    findInPageToolbarViewModel: FindInPageToolbarViewModel,
    delegate: ToolbarManagerDelegate
  ) {
    self.sceneState = sceneState
    self.findInPageViewModel = findInPageToolbarViewModel
    self.delegate = delegate
    setupBindings()
  }

  private func setupBindings() {
    sceneState.lookupHasTableOfContents
      .drive(tableOfContentsButton.rx.isEnabled)
      .disposed(by: disposeBag)

    sceneState.canShareCurrentDocPage
      .drive(shareButton.rx.isEnabled)
      .disposed(by: disposeBag)

    findInPageViewModel.$resultsText
      .receive(on: DispatchQueue.main)
      .sink { [weak self] text in
        guard let self = self else {
          return
        }
        findInPageResultCountLabel.text = text
      }
      .store(in: &cancellables)

    findInPageViewModel.$navigationButtonEnabled
      .receive(on: DispatchQueue.main)
      .sink { [weak self] enabled in
        guard let self = self else {
          return
        }
        findInPagePreviousButton.isEnabled = enabled
        findInPageNextButton.isEnabled = enabled
      }
      .store(in: &cancellables)

    updateToolbarItems(forMode: mode)
  }

  var backButtonEnabled: Binder<Bool> { backButton.rx.isEnabled }
  var forwardButtonEnabled: Binder<Bool> { forwardButton.rx.isEnabled }

  private lazy var backButton = UIBarButtonItem(
    image: UIImage(systemName: "chevron.left"),
    style: .plain,
    target: self,
    action: #selector(backButtonTapped(_:))
  )

  private lazy var forwardButton = UIBarButtonItem(
    image: UIImage(systemName: "chevron.right"),
    style: .plain,
    target: self,
    action: #selector(forwardButtonTapped(_:))
  )

  private lazy var tableOfContentsButton = UIBarButtonItem(
    image: UIImage(systemName: "list.bullet"),
    style: .plain,
    target: self,
    action: #selector(tableOfContentsButtonTapped(_:))
  )

  private lazy var bookmarkAndHistoryButton: UIBarButtonItem? = {
    return UIBarButtonItem(
      image: UIImage(systemName: "book"),
      style: .plain,
      target: self,
      action: #selector(bookmarkAndHistoryButtonTapped(_:))
    )
  }()

  private lazy var shareButton = UIBarButtonItem(
    image: UIImage(systemName: "square.and.arrow.up"),
    style: .plain,
    target: self,
    action: #selector(shareButtonTapped(_:))
  )

  private lazy var moreButton = UIBarButtonItem(
    image: UIImage(systemName: "ellipsis"),
    menu: UIMenu(
      title: "",
      children: [
        update(
          UIMenu(
            title: "",
            options: [.displayInline],
            children: [
              UIAction(
                title: "Lookup-Toolbar-smallerText".boltLocalized,
                image: UIImage(systemName: "textformat.size.smaller")
              ) { [weak self] _ in
                guard let self = self else {
                  return
                }
                delegate?.toolbarManagerDidTapZoomOut(self)
              },
              UIAction(
                title: "Lookup-Toolbar-largerText".boltLocalized,
                image: UIImage(systemName: "textformat.size.larger")
              ) { [weak self] _ in
                guard let self = self else {
                  return
                }
                delegate?.toolbarManagerDidTapZoomIn(self)
              },
            ]
          )
        ) {
          $0.preferredElementSize = .medium
        },
        UIDeferredMenuElement.uncached { [weak self] completion in
          guard let self = self else {
            return completion([])
          }
          completion([makeBookmarkAction()])
        },
      ]
    )
  )

  private func makeBookmarkAction() -> UIAction {
    let status = delegate?.toolbarManagerGetBookmarkItemStatus(self) ?? .disabled
    guard status != .disabled else {
      return UIAction(
        title: "Lookup-Toolbar-addToBookmarks".boltLocalized,
        image: UIImage(systemName: "bookmark"),
        attributes: [.disabled]
      ) { _ in }
    }
    let isBookmarked = status == .selected
    return UIAction(
      title: isBookmarked ? "Lookup-Toolbar-removeFromBookmarks".boltLocalized : "Lookup-Toolbar-addToBookmarks".boltLocalized,
      image: isBookmarked ? UIImage(systemName: "bookmark.fill") : UIImage(systemName: "bookmark")
    ) { [weak self] _ in
      guard let self = self else {
        return
      }
      delegate?.toolbarManagerDidTapBookmark(self)
    }
  }

  private lazy var findInPageResultCountLabel: UILabel = {
    let label = UILabel()
    label.font = UIFont.systemFont(ofSize: 14)
    label.textColor = .secondaryLabel
    label.textAlignment = .left
    return label
  }()

  private lazy var findInPageResultCountItem: UIBarButtonItem = {
    let containerView = UIView()
    containerView.addSubview(findInPageResultCountLabel)
    findInPageResultCountLabel.snp.makeConstraints { make in
      make.leading.equalToSuperview().offset(12)
      make.trailing.equalToSuperview().offset(-6)
      make.top.bottom.equalToSuperview()
    }
    return UIBarButtonItem(customView: containerView)
  }()

  private lazy var findInPagePreviousButton: UIBarButtonItem = {
    let button = UIBarButtonItem(
      image: UIImage(systemName: "chevron.up"),
      style: .plain,
      target: self,
      action: #selector(findInPagePreviousButtonTapped)
    )
    return button
  }()

  private lazy var findInPageNextButton: UIBarButtonItem = {
    let button = UIBarButtonItem(
      image: UIImage(systemName: "chevron.down"),
      style: .plain,
      target: self,
      action: #selector(findInPageNextButtonTapped)
    )
    return button
  }()

  private func updateToolbarItems(forMode mode: ToolbarMode) {
    let toolbarItems: [UIBarButtonItem] = {
      let flexibleSpace = UIBarButtonItem.flexibleSpace()
      switch mode {
      case .normal:
        let items = [
          backButton,
          forwardButton,
          tableOfContentsButton,
          bookmarkAndHistoryButton,
          shareButton,
          moreButton,
        ].compactMap { $0 }
        return items
      case let .search(scope):
        var items = [UIBarButtonItem]()
        if scope == .docPage {
          items += [
            flexibleSpace,
            findInPageResultCountItem,
            findInPagePreviousButton,
            findInPageNextButton,
          ]
        }
        return items
      }
    }()
    delegate?.toolbarManager(self, updateToolbarItems: toolbarItems)
  }

  @objc func backButtonTapped(_ sender: Any?) {
    delegate?.toolbarManagerDidTapGoBack(self)
  }

  @objc func forwardButtonTapped(_ sender: Any?) {
    delegate?.toolbarManagerDidTapGoForward(self)
  }

  @objc func tableOfContentsButtonTapped(_ sender: Any?) {
    delegate?.toolbarManagerDidTapTableOfContents(self)
  }

  @objc func bookmarkAndHistoryButtonTapped(_ sender: Any?) {
    delegate?.toolbarManagerDidTapBookmarkAndHistory(self)
  }

  @objc func shareButtonTapped(_ sender: Any?) {
    delegate?.toolbarManagerDidTapShare(self)
  }

  @objc func findInPagePreviousButtonTapped(_ sender: Any?) {
    findInPageViewModel.previousButtonTapped()
  }

  @objc func findInPageNextButtonTapped(_ sender: Any?) {
    findInPageViewModel.nextButtonTapped()
  }

}
