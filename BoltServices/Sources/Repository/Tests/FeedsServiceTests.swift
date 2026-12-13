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

import Combine
import Foundation
import XCTest

import FactoryKit

import BoltDatabase
import BoltNetworkingTestStubs
import BoltTypes
import BoltUtils

@testable import BoltRepository

final class FeedsServiceTests: NetworkingStubbedTestCase {

  @LazyInjected(\.feedsService)
  private var feedsService: FeedsService

  func testFetchCustomFeeds() async throws {
    let testFeed = CustomFeed(entity: CustomFeedEntity(name: "Test1", urlString: "https://boltdocs.app/feed"))

    try feedsService.insertCustomFeed(testFeed)

    try await Task.sleep(for: .milliseconds(500))

    let fetchedFeeds = try await self.feedsService.fetchAllFeeds(forRepository: .custom, cacheIfPossible: true)
    XCTAssertEqual(try XCTUnwrap(fetchedFeeds as? [CustomFeed]), [testFeed])
  }

  func testCustomFeedsOperations() async throws {
    var cancellableBag = Set<AnyCancellable>()

    let testExpectation = XCTestExpectation()

    let testFeed = CustomFeed(entity: CustomFeedEntity(name: "Test1", urlString: "https://boltdocs.app/feed"))

    // force the observation to start first
    feedsService.customFeedsObservable()
      .sink { _ in }
      .cancel()

    let expectedResult: [[String]] = [[], [testFeed.id], []]

    var results = [[String]]()

    let insertionExpectation = XCTestExpectation()

    feedsService.customFeedsObservable()
      .prefix(expectedResult.count)
      .eraseToAnyPublisher()
      .sink(receiveCompletion: { _ in
        XCTAssertEqual(results, expectedResult)
        testExpectation.fulfill()
      }, receiveValue: { val in
        results.append(val.map { $0.id })
        if results.last == [testFeed.id] {
          insertionExpectation.fulfill()
        }
      })
      .store(in: &cancellableBag)

    do {
      try feedsService.insertCustomFeed(testFeed)
      await fulfillment(of: [insertionExpectation], timeout: 5)
      try feedsService.deleteCustomFeed(testFeed)
    } catch {
      XCTFail("error thrown: \(error)")
    }

    await fulfillment(of: [testExpectation], timeout: 0.5)
  }

}
