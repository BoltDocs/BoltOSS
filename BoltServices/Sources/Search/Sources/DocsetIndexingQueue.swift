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

import Dispatch

import Logging

import BoltDocsetIndexing
import BoltUtils

final actor DocsetIndexingQueue: LoggerProvider {

  private var indexerQueue = [DocsetSearchIndex]()

  private let dispatchQueue = DispatchQueue(
    label: "app.BoltDocs.Bolt.DocsetIndexingQueue",
    qos: .userInitiated,
    attributes: [.concurrent]
  )

  private var maxConcurrentTasks: Int

  private let semaphore: DispatchSemaphore

  init(maxConcurrentTasks: Int) {
    self.maxConcurrentTasks = maxConcurrentTasks
    semaphore = DispatchSemaphore(value: maxConcurrentTasks)
  }

  func addSearchIndexToQueue(_ index: DocsetSearchIndex) {
    guard
      DocsetIndexer.canCreateSearchIndex(for: index),
      // FIXME: remove this condition, make indexDBQueue mutable and re-create it on error
      index.indexDBQueue != nil
    else {
      return
    }
    indexerQueue.append(index)
    index.updateStatus(.queuedToIndex)
    Self.logger.info("added searchIndex: \(index) to indexer queue, queue size: \(self.indexerQueue.count)")
    indexNextDocset()
  }

  private func indexNextDocset() {
    dispatchQueue.async { [weak self] in
      guard let self = self else {
        return
      }
      semaphore.wait()
      Task {
        guard let index = await self.popFirstIndex() else {
          self.semaphore.signal()
          return
        }

        guard DocsetIndexer.canCreateSearchIndex(for: index) else {
          Self.logger.error("ignoring searchIndex: \(index): already initialized")
          self.semaphore.signal()
          await self.indexNextDocset()
          return
        }

        await DocsetIndexer.performIndex(forSearchIndex: index)
        self.semaphore.signal()
        await self.indexNextDocset()
      }
    }
  }

  private func popFirstIndex() -> DocsetSearchIndex? {
    guard !indexerQueue.isEmpty else {
      return nil
    }
    return indexerQueue.remove(at: 0)
  }

}
