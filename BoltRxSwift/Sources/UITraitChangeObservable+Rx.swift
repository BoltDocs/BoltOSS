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

#if canImport(UIKit)

import UIKit

import RxCocoa
import RxSwift

public extension Reactive where Base: UITraitChangeObservable & UITraitEnvironment {

  @MainActor
  func traitChanges(traits: [UITrait]) -> ControlEvent<UITraitCollection> {
    let source: Observable<UITraitCollection> = Observable.create { [weak target = base] observer in
      MainScheduler.ensureRunningOnMainThread()

      guard let target = target else {
        observer.on(.completed)
        return Disposables.create()
      }

      let registration = target.registerForTraitChanges(traits) { (traitEnvironment: Base, _) in
        observer.on(.next(traitEnvironment.traitCollection))
      }

      return Disposables.create { [weak target] in
        target?.unregisterForTraitChanges(registration)
      }
    }
    .take(until: deallocated)

    return ControlEvent(events: source)
  }

}

#endif
