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
    private let localJamiId = "local"
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func message(_ id: String, replyTo: String = "", minute: Double = 0,
                         author: String = "author1", incoming: Bool = true) -> MessageModel {
        return MessageModel(withId: id, receivedDate: start.addingTimeInterval(minute * 60),
                            content: "hello", authorURI: author, incoming: incoming)
            .updating { $0.reply = replyTo }
    }

    private func threads(_ oldestFirst: [MessageModel]) -> MessageThreads {
        return MessageThreads(newestFirst: oldestFirst.reversed(), localJamiId: localJamiId)
    }

    func testNestedRepliesJoinTheRootThread() {
        let result = threads([message("a"), message("b", replyTo: "a"), message("c", replyTo: "b")])

        XCTAssertNil(result.rootId(of: "a"))
        XCTAssertEqual(result.rootId(of: "b"), "a")
        XCTAssertEqual(result.rootId(of: "c"), "a")
        XCTAssertEqual(result.summary(of: "a")?.replyCount, 2)
    }

    func testRepliesWithoutLoadedRootStayUnthreaded() {
        let result = threads([message("b", replyTo: "a"), message("c", replyTo: "b")])

        XCTAssertFalse(result.isReplyInThread("b"))
        XCTAssertFalse(result.isReplyInThread("c"))
        XCTAssertNil(result.summary(of: "b"))
    }

    func testReplyCycleStaysUnthreaded() {
        let result = threads([message("a", replyTo: "b"), message("b", replyTo: "a")])

        XCTAssertFalse(result.isReplyInThread("a"))
        XCTAssertFalse(result.isReplyInThread("b"))
    }

    func testSummaryUsesNewestReplyAndDistinctRecentAuthors() {
        let result = threads([
            message("root"),
            message("r1", replyTo: "root", minute: 1, author: "author1"),
            message("r2", replyTo: "root", minute: 2, author: "author2"),
            message("r3", replyTo: "root", minute: 3, author: "author3"),
            message("r4", replyTo: "root", minute: 4, author: "", incoming: false),
            message("r5", replyTo: "root", minute: 5, author: "author3")
        ])

        XCTAssertEqual(result.summary(of: "root"),
                       ThreadSummary(replyCount: 5,
                                     lastReplyDate: start.addingTimeInterval(5 * 60),
                                     recentAuthors: ["author3", localJamiId, "author2"]))
    }
}
