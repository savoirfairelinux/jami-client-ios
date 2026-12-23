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
import RxRelay
import RxSwift
import SwiftUI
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

    private func isPost(_ message: MessageModel) -> Bool {
        return TimelineFilter.feed.lists(message, in: .empty)
    }

    func testTextAndFilesArePosts() {
        XCTAssertTrue(isPost(message(type: .text)))
        XCTAssertTrue(isPost(message(type: .fileTransfer)))
    }

    func testCommentIsNeverAPostEvenBeforeItsPostLoads() {
        XCTAssertFalse(isPost(message(replyTo: "postNotLoadedYet")))
    }

    func testFileCommentIsNotAPost() {
        XCTAssertFalse(isPost(message(type: .fileTransfer, replyTo: "post")))
    }

    func testFeedEventsAreHidden() {
        let events: [MessageType] = [.initial, .contact(.join), .contact(.add), .contact(.remove),
                                     .contact(.ban), .contact(.unban), .profile, .merge]
        for type in events {
            XCTAssertFalse(isPost(message(type: type)), "\(type)")
        }
    }

    private func filters(types: BehaviorRelay<ConversationType>, threadedView: BehaviorRelay<Bool>,
                         changes: () -> Void) -> [TimelineFilter] {
        var filters = [TimelineFilter]()
        let subscription = TimelineFilter.mainTimeline(types: types.asObservable(), threadedView: threadedView.asObservable())
            .subscribe(onNext: { filters.append($0) })
        changes()
        subscription.dispose()
        return filters
    }

    func testFeedTypeArrivingLateSwitchesToTheFeedTimeline() {
        let types = BehaviorRelay(value: ConversationType.invitesOnly)

        let result = filters(types: types, threadedView: BehaviorRelay(value: true)) {
            types.accept(.feed)
        }

        XCTAssertEqual(result, [.threadedView, .feed])
    }

    func testFeedIgnoresTheThreadedViewSetting() {
        let threadedView = BehaviorRelay(value: false)

        let result = filters(types: BehaviorRelay(value: .feed), threadedView: threadedView) {
            threadedView.accept(true)
            threadedView.accept(false)
        }

        XCTAssertEqual(result, [.feed])
    }

    func testPostScreenListsThePostAndItsComments() {
        let filter = TimelineFilter.thread(rootId: "post")

        XCTAssertEqual(filter.presentation(for: "post", isFeed: true), .feedPost)
        XCTAssertEqual(filter.presentation(for: "comment", isFeed: true), .feedComment(postId: "post"))
        XCTAssertEqual(filter.presentation(for: "reply", isFeed: false), .bubble)
    }

    func testReaderOfACommentShowsUnderThePost() {
        let filter = TimelineFilter.thread(rootId: "post")
        let ids = ["comment", "post"]

        let readers = MessageTimelineVM.readers(of: ["reader": "comment"], loadedNewestFirst: ids,
                                                listed: Set(ids.filter { filter.presentation(for: $0, isFeed: true).showsReaders }))

        XCTAssertEqual(readers, ["post": ["reader"]])
    }

    func testLikingTwiceBeforeTheFirstIsSentLikesOnce() {
        var sent = [String]()
        let actions = reactionActions(resendDelay: 60) { sent.append($0) }
        let post = message()

        actions.toggle(ReactionActions.like, on: post)
        actions.toggle(ReactionActions.like, on: post)
        XCTAssertEqual(sent, [ReactionActions.like])

        actions.reactionsUpdated(post)
        actions.toggle(ReactionActions.like, on: post)
        XCTAssertEqual(sent.count, 2)
    }

    func testLikeThatWasNotSentCanBeRetried() {
        var sent = [String]()
        let actions = reactionActions(resendDelay: 0) { sent.append($0) }
        let post = message()

        actions.toggle(ReactionActions.like, on: post)
        actions.toggle(ReactionActions.like, on: post)
        XCTAssertEqual(sent.count, 2)
    }

    private func reactionActions(resendDelay: TimeInterval, onSend: @escaping (String) -> Void) -> ReactionActions {
        let adapter = ObjCMockConversationsAdapter()
        adapter.onSendSwarmMessage = { _, message, _ in onSend(message) }
        let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(), dbConnections: DBContainer())
        let service = ConversationsService(withConversationsAdapter: adapter, dbManager: dbManager)
        let actions = ReactionActions(conversationService: service, resendDelay: resendDelay)
        actions.configure(conversation: ConversationModel(type: .feed), localJamiId: "reader")
        return actions
    }

    func testFormattedTextUsesTheRequestedFont() {
        let post = FeedPostVM(message: message())

        for font in [Font.body, .subheadline] {
            guard case .rich(let text) = post.textBody(for: "**nice** work", font: font, linkColor: .blue) else {
                return XCTFail("The text should be formatted")
            }
            XCTAssertTrue(text.runs.allSatisfy { $0.font == font })
        }
    }

    func testURLPostKeepsItsAddress() {
        let address = "https://example.com/_next_/page"
        let post = FeedPostVM(message: message())

        guard case .rich(let text) = post.textBody(for: address, font: .body, linkColor: .blue) else {
            return XCTFail("The address should be a link")
        }

        XCTAssertEqual(String(text.characters), address)
        XCTAssertEqual(text.runs.first?.link, URL(string: address))
    }
}
