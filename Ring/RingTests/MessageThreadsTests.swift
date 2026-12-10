/*
 *  Copyright (C) 2026 Savoir-faire Linux Inc.
 *
 *  This program is free software; you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation; either version 3 of the License, or
 *  (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program; if not, write to the Free Software
 *  Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
 */

import XCTest
@testable import Ring

final class MessageThreadsTests: XCTestCase {
    private func message(_ id: String, replyTo: String = "") -> MessageModel {
        return MessageModel(withId: id, receivedDate: Date(), content: "hello", authorURI: jamiId2, incoming: true)
            .updating { $0.id = id; $0.reply = replyTo }
    }

    private func threads(_ oldestFirst: [MessageModel]) -> MessageThreads {
        return MessageThreads(newestFirst: oldestFirst.reversed())
    }

    func testNestedRepliesJoinTheRootThread() {
        let result = threads([message("a"), message("b", replyTo: "a"), message("c", replyTo: "b")])

        XCTAssertNil(result.rootId(of: "a"))
        XCTAssertEqual(result.rootId(of: "b"), "a")
        XCTAssertEqual(result.rootId(of: "c"), "a")
        XCTAssertEqual(result.summary(of: "a")?.replyCount, 2)
        XCTAssertEqual(Set(result.replies(of: "a")), ["b", "c"])
    }

    func testRepliesWithoutLoadedRootStayUnthreaded() {
        let result = threads([message("b", replyTo: "a"), message("c", replyTo: "b")])

        XCTAssertFalse(result.isReplyInThread("b"))
        XCTAssertFalse(result.isReplyInThread("c"))
        XCTAssertNil(result.summary(of: "b"))
    }

    func testThreadsDoNotDependOnLoadingOrder() {
        let oldestFirst = [message("a"), message("b", replyTo: "a"), message("c", replyTo: "b"), message("d", replyTo: "a")]
        let loadedNewestFirst = MessageThreads(newestFirst: oldestFirst.reversed())
        let loadedOldestFirst = MessageThreads(newestFirst: oldestFirst)

        XCTAssertEqual(loadedNewestFirst, loadedOldestFirst)
        XCTAssertEqual(loadedNewestFirst.rootId(of: "c"), "a")
        XCTAssertEqual(loadedNewestFirst.summary(of: "a")?.replyCount, 3)
    }

    func testFiltersListWhatTheyShow() {
        let index = threads([message("a"), message("b", replyTo: "a"), message("c")])

        XCTAssertEqual(["a", "b", "c"].filter { TimelineFilter.conversation.lists($0, in: index) }, ["a", "b", "c"])
        XCTAssertEqual(["a", "b", "c"].filter { TimelineFilter.threadedView.lists($0, in: index) }, ["a", "c"])
        XCTAssertEqual(["a", "b", "c"].filter { TimelineFilter.thread(rootId: "a").lists($0, in: index) }, ["a", "b"])
    }

    func testReplyCycleStaysUnthreaded() {
        let result = threads([message("a", replyTo: "b"), message("b", replyTo: "a")])

        XCTAssertFalse(result.isReplyInThread("a"))
        XCTAssertFalse(result.isReplyInThread("b"))
    }
}
