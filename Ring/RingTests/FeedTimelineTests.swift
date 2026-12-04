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

final class FeedTimelineTests: XCTestCase {

    private func message(type: MessageType = .text, replyTo: String = "") -> MessageModel {
        return MessageModel(withId: UUID().uuidString, receivedDate: Date(), content: "body",
                            authorURI: "owner", incoming: true)
            .updating {
                $0.type = type
                $0.reply = replyTo
            }
    }

    func testTextAndFilesArePosts() {
        XCTAssertTrue(FeedTimeline.listsAsPost(message(type: .text)))
        XCTAssertTrue(FeedTimeline.listsAsPost(message(type: .fileTransfer)))
    }

    func testCommentIsNeverAPostEvenBeforeItsPostLoads() {
        XCTAssertFalse(FeedTimeline.listsAsPost(message(replyTo: "postNotLoadedYet")))
    }

    func testFileCommentIsNotAPost() {
        XCTAssertFalse(FeedTimeline.listsAsPost(message(type: .fileTransfer, replyTo: "post")))
    }

    func testFeedEventsAreHidden() {
        let events: [MessageType] = [.initial, .contact(.join), .contact(.add), .contact(.remove),
                                     .contact(.ban), .contact(.unban), .profile, .merge]
        for type in events {
            XCTAssertFalse(FeedTimeline.listsAsPost(message(type: type)), "\(type)")
        }
    }
}
