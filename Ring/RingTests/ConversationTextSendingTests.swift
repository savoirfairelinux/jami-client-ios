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

final class ConversationTextSendingTests: XCTestCase {
    private var adapter: ObjCMockConversationsAdapter!
    private var service: ConversationsService!
    private let account = AccountModel(withAccountId: accountId1)

    override func setUp() {
        super.setUp()
        adapter = ObjCMockConversationsAdapter()
        let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(), dbConnections: DBContainer())
        service = ConversationsService(withConversationsAdapter: adapter, dbManager: dbManager)
    }

    func testSwarmTextIsSentWithItsReplyTarget() {
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1,
                                             info: ConversationInfo(type: .oneToOne))
        var sent: [String]?
        adapter.onSendSwarmMessage = { sent = [$0, $1, $2] }
        adapter.onSendMessage = { _, _ in XCTFail("Sent as a SIP message") }

        service.sendText("hello", to: conversation, parentId: "root", from: account)

        XCTAssertEqual(sent, [conversationId1, "hello", "root"])
    }

    func testSipTextIsSentToTheContact() {
        var info = ConversationInfo(type: .sip)
        info.participants = [ConversationParticipant(jamiId: sipTestNumber1)]
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)
        var sent: (to: String, text: String)?
        adapter.onSendMessage = { sent = ($0, $1) }
        adapter.onSendSwarmMessage = { _, _, _ in XCTFail("Sent as a swarm message") }

        service.sendText("hello", to: conversation, parentId: "", from: account)

        XCTAssertEqual(sent?.to, sipTestNumber1)
        XCTAssertEqual(sent?.text, "hello")
    }

    func testSwarmTextIsNotSentBeforeTheConversationExists() {
        let conversation = ConversationModel(id: "", accountId: accountId1, info: ConversationInfo(type: .oneToOne))
        adapter.onSendSwarmMessage = { _, _, _ in XCTFail("Sent without a conversation") }

        service.sendText("hello", to: conversation, parentId: "", from: account)
    }
}
