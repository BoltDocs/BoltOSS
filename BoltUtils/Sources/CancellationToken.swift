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

import Synchronization

public final class CancellationToken: Sendable {

  private let cancelled = Mutex(false)

  public var isCancelled: Bool {
    cancelled.withLock { $0 }
  }

  public init() { }

  public func cancel() {
    cancelled.withLock { $0 = true }
  }

  public func checkCancellation() throws(CancellationError) {
    if isCancelled {
      throw CancellationError()
    }
  }

}
