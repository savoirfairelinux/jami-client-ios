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
import RxSwift
@testable import Ring

final class ConversationReadReceiptsTests: XCTestCase {
    private var adapter: ObjCMockConversationsAdapter!
    private var service: ConversationsService!

    override func setUp() {
        super.setUp()
        adapter = ObjCMockConversationsAdapter()
        adapter.info = ["mode": "2", "title": title1]
        adapter.preferences = ["ignoreNotifications": "false"]
        adapter.members = [["uri": jamiId1, "role": "admin", "lastDisplayed": "local"],
                           ["uri": jamiId2, "role": "member", "lastDisplayed": "b"]]
        let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(), dbConnections: DBContainer())
        service = ConversationsService(withConversationsAdapter: adapter, dbManager: dbManager)
    }

    func testReadPositionsComeFromOtherMembers() throws {
        let conversation = try readyConversation { _, _ in }

        XCTAssertEqual(receipts(of: conversation).readPositions, [jamiId2: "b"])
    }

    func testReadPositionMovesOnlyToNewerMessages() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", from: jamiId1), self.message("b", from: jamiId1),
                         self.message("a", from: jamiId1)], into: conversationId, service: service)
            self.displayed("a", by: jamiId2, service: service)
            XCTAssertEqual(self.receipts(of: service, conversationId).readPositions, [jamiId2: "b"])
            self.displayed("c", by: jamiId2, service: service)
        }

        XCTAssertEqual(receipts(of: conversation).readPositions, [jamiId2: "c"])
    }

    func testLoadedMessagesCarryNewerReadPositions() throws {
        let conversation = try readyConversation { service, conversationId in
            let read = self.message("c", from: jamiId1).updating { $0.statusForParticipant = [jamiId2: .displayed] }
            self.insert([read, self.message("b", from: jamiId1)], into: conversationId, service: service)
        }

        XCTAssertEqual(receipts(of: conversation).readPositions, [jamiId2: "c"])
    }

    func testLastDeliveredIsNewerThanEveryReadPosition() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", from: jamiId1, status: .sent), self.message("b", from: jamiId1, status: .sent)],
                        into: conversationId, service: service)
            XCTAssertEqual(self.receipts(of: service, conversationId).lastDelivered, "c")
            self.displayed("c", by: jamiId2, service: service)
        }

        XCTAssertNil(receipts(of: conversation).lastDelivered)
    }

    func testReaderOfAHiddenMessageShowsUnderTheNewestListedOneBeforeIt() {
        let readers = MessageTimelineVM.readers(of: [jamiId2: "reply", jamiId1: "c"], loadedNewestFirst: ["c", "reply", "b", "a"],
                                                listed: ["c", "b", "a"])

        XCTAssertEqual(readers, ["b": [jamiId2], "c": [jamiId1]])
    }

    // MARK: helpers

    private func receipts(of conversation: ConversationModel) -> ReadReceipts {
        var receipts = ReadReceipts.none
        _ = conversation.readReceipts.take(1).subscribe(onNext: { receipts = $0 })
        return receipts
    }

    private func receipts(of service: ConversationsService, _ conversationId: String) -> ReadReceipts {
        guard let conversation = service.getConversationForId(conversationId: conversationId, accountId: accountId1) else {
            return .none
        }
        return receipts(of: conversation)
    }

    private func displayed(_ messageId: String, by jamiId: String, service: ConversationsService) {
        service.messageStatusChanged(.displayed, for: messageId, from: accountId1, to: jamiId, in: conversationId1)
    }

    private func message(_ id: String, from author: String, status: MessageStatus = .sending) -> MessageModel {
        return MessageModel(withInfo: [MessageAttributes.interactionId.rawValue: id,
                                       MessageAttributes.type.rawValue: MessageType.text.rawValue,
                                       MessageAttributes.author.rawValue: author],
                            localJamiId: jamiId1)
            .updating { $0.status = status }
    }

    private func insert(_ messages: [MessageModel], into conversationId: String, service: ConversationsService) {
        XCTAssertTrue(service.insertMessages(messages: messages, accountId: accountId1, localJamiId: jamiId1,
                                             conversationId: conversationId, fromLoaded: true))
    }

    private func readyConversation(_ setUp: @escaping (ConversationsService, String) -> Void) throws -> ConversationModel {
        let ready = expectation(description: "Conversation ready")
        service.onEvent = { [weak service] event in
            guard let service = service, case let .conversationReady(accountId, conversationId) = event else { return }
            service.conversationReady(conversationId: conversationId, accountId: accountId, accountURI: jamiId1)
            setUp(service, conversationId)
            ready.fulfill()
        }
        service.eventSource.conversationReady(conversationId: conversationId1, accountId: accountId1)
        wait(for: [ready], timeout: 2)
        return try XCTUnwrap(service.getConversationForId(conversationId: conversationId1, accountId: accountId1))
    }
}
