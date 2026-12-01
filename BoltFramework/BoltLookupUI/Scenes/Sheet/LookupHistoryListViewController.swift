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

import UIKit

import Overture

import BoltLibraryUIResources
import BoltLocalizations
import BoltRxSwift
import BoltServices
import BoltUIFoundation
import BoltUtils

final class LookupHistoryListViewController: UITableViewController, HasDisposeBag, LoggerProvider {

  var onSelectPage: ((String) -> Void)?

  private let viewModel: LookupHistoryListViewModel

  private let docsetIcon: UIImage?

  private lazy var contentUnavailableView = BoltContentUnavailableUIView(
    configuration: BoltContentUnavailableViewConfiguration(
      image: BoltImageResource(named: "overview-icons/history", in: .boltLibraryUI).platformImage!,
      imageSize: CGSize(width: 142, height: 142),
      message: "Lookup-HistoryList-emptyTitle".boltLocalized,
      shouldDisplayIndicator: false,
      showsMessage: true,
      showsDetailButton: false,
      showsRetryButton: false
    )
  )

  init(context: LookupSheetContext) {
    viewModel = LookupHistoryListViewModel(context: context)
    docsetIcon = context.docset.iconImageForList?.image
    super.init(style: .plain)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("\(#function) not implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()

    view.backgroundColor = .systemBackground

    tableView.register(UITableViewCell.self, forCellReuseIdentifier: "History")

    viewModel.historyItems
      .drive(with: self) { owner, historyItems in
        owner.tableView.reloadData()
        owner.tableView.backgroundView = historyItems.isEmpty ? owner.contentUnavailableView : nil
      }
      .disposed(by: disposeBag)
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    return viewModel.historyItemsValue.count
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let historyItem = viewModel.historyItemsValue[indexPath.row]

    let cell = tableView.dequeueReusableCell(withIdentifier: "History", for: indexPath)

    let configuration = update(cell.defaultContentConfiguration()) {
      $0.text = historyItem.title
      if historyItem.path.isHTTPURL() {
        $0.image = UIImage(
          systemName: "globe",
          withConfiguration: PlatformImage.SymbolConfiguration(
            pointSize: 16
          )
        )!
      } else {
        $0.image = docsetIcon
      }
      $0.textProperties.numberOfLines = 1
      $0.imageProperties.reservedLayoutSize = CGSize(width: 30, height: 30)
    }
    cell.contentConfiguration = configuration

    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    onSelectPage?(viewModel.historyItemsValue[indexPath.row].path)
    dismiss(animated: true)
  }

}
