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

import RxCocoa
import RxSwift

struct LookupListSection {

  let title: String?
  let items: [LookupListCellItem]

  init(title: String? = nil, items: [LookupListCellItem]) {
    self.title = title
    self.items = items
  }

}

@MainActor
protocol LookupListViewModel {

  var title: Driver<String> { get }

  var isAppleAPIDocset: Bool { get }

  var hasSearchConstraints: Driver<Bool> { get }

  var showsLoadingIndicator: Driver<Bool> { get }

  var results: Driver<Result<[LookupListSection], Error>> { get }

  var itemSelected: PublishRelay<LookupListCellItem> { get }

  func onClickCancel()

}
