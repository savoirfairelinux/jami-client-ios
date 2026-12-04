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

final class ConversationCategoryTests: XCTestCase {

    private let everyType: [ConversationType] = [.oneToOne, .adminInvitesOnly, .invitesOnly, .publicChat, .feed, .sip]

    func testAllIncludesEveryConversation() {
        for type in everyType {
            XCTAssertTrue(ConversationCategory.all.includes(type), "\(type)")
        }
    }

    func testDirectConversationsAreContactsOnly() {
        for type in [ConversationType.oneToOne, .sip] {
            XCTAssertEqual(specificCategories(of: type), [.contacts], "\(type)")
        }
    }

    func testGroupModesAreGroupsOnly() {
        for type in [ConversationType.adminInvitesOnly, .invitesOnly, .publicChat] {
            XCTAssertEqual(specificCategories(of: type), [.groups], "\(type)")
        }
    }

    func testFeedsAreFeedsOnly() {
        XCTAssertEqual(specificCategories(of: .feed), [.feeds])
    }

    func testJamiAccountOffersAllContactsGroupsFeedsInOrder() {
        XCTAssertEqual(ConversationCategory.available(isSipAccount: false), [.all, .contacts, .groups, .feeds])
    }

    func testSipAccountHasNoCategories() {
        XCTAssertEqual(ConversationCategory.available(isSipAccount: true), [])
    }

    func testEveryCategoryHasATitle() {
        for category in ConversationCategory.allCases {
            XCTAssertFalse(category.title.isEmpty, "\(category)")
        }
    }

    func testUnreadGroupMarksGroupsAndAll() {
        let unread = ConversationCategory.withUnread([(type: .oneToOne, unreadMessages: 0),
                                                      (type: .invitesOnly, unreadMessages: 3)])
        XCTAssertEqual(unread, [.all, .groups])
    }

    func testUnreadDirectConversationMarksContactsAndAll() {
        let unread = ConversationCategory.withUnread([(type: .oneToOne, unreadMessages: 1),
                                                      (type: .publicChat, unreadMessages: 0)])
        XCTAssertEqual(unread, [.all, .contacts])
    }

    func testNothingUnreadMarksNothing() {
        let unread = ConversationCategory.withUnread([(type: .oneToOne, unreadMessages: 0),
                                                      (type: .adminInvitesOnly, unreadMessages: 0)])
        XCTAssertEqual(unread, [])
    }

    func testUnreadFeedMarksFeedsAndAll() {
        XCTAssertEqual(ConversationCategory.withUnread([(type: .feed, unreadMessages: 2)]), [.all, .feeds])
    }

    func testFeedInvitationIsFiledUnderFeeds() {
        let invitation = RequestModel(withDictionary: [RequestModel.RequestKey.mode.rawValue: "\(ConversationType.feed.rawValue)",
                                                       RequestModel.RequestKey.conversationId.rawValue: "feed",
                                                       RequestModel.RequestKey.from.rawValue: "peer"],
                                      accountId: "account",
                                      type: .conversation)
        XCTAssertEqual(specificCategories(of: invitation.conversationType), [.feeds])
    }

    func testGroupInvitationIsFiledUnderGroups() {
        let invitation = RequestModel(withDictionary: [RequestModel.RequestKey.mode.rawValue: "\(ConversationType.invitesOnly.rawValue)",
                                                       RequestModel.RequestKey.conversationId.rawValue: "group",
                                                       RequestModel.RequestKey.from.rawValue: "peer"],
                                      accountId: "account",
                                      type: .conversation)
        XCTAssertEqual(specificCategories(of: invitation.conversationType), [.groups])
    }

    func testContactRequestIsFiledUnderContacts() {
        let request = RequestModel(withDictionary: [RequestModel.RequestKey.from.rawValue: "peer"],
                                   accountId: "account",
                                   type: .contact)
        XCTAssertEqual(specificCategories(of: request.conversationType), [.contacts])
    }

    private func specificCategories(of type: ConversationType) -> [ConversationCategory] {
        return ConversationCategory.allCases.filter { $0 != .all && $0.includes(type) }
    }
}
