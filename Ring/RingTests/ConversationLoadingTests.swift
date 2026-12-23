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
import Combine
@testable import Ring

final class ConversationLoadingTests: XCTestCase {
    private var adapter: ObjCMockConversationsAdapter!
    private var service: ConversationsService!
    private var cancellables = Set<AnyCancellable>()

    override func setUp() {
        super.setUp()
        adapter = ObjCMockConversationsAdapter()
        adapter.info = ["mode": "0", "title": title1]
        adapter.preferences = ["ignoreNotifications": "false"]
        adapter.members = []
        let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(), dbConnections: DBContainer())
        service = ConversationsService(withConversationsAdapter: adapter, dbManager: dbManager)
    }

    func testOlderMessagesLoadFromOldestMessage() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", parent: "b"), self.message("b", parent: "a")],
                        fromLoaded: true, into: conversationId, service: service)
            self.insert([self.message("d", parent: "c")], fromLoaded: false, into: conversationId, service: service)
        }
        let requested = expectation(description: "Older messages requested")
        adapter.onLoad = { from, until in
            guard !from.isEmpty else { return }
            XCTAssertEqual(from, "b")
            XCTAssertNil(until)
            requested.fulfill()
        }

        service.loadOlderMessages(of: conversation)
        wait(for: [requested], timeout: 2)
    }

    func testMessagesUntilTargetLoadFromOldestMessage() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", parent: "b"), self.message("b", parent: "a")],
                        fromLoaded: true, into: conversationId, service: service)
        }
        let requested = expectation(description: "Messages until target requested")
        adapter.onLoad = { from, until in
            guard until != nil else { return }
            XCTAssertEqual(from, "b")
            XCTAssertEqual(until, "a")
            requested.fulfill()
        }

        service.loadMessages(of: conversation, until: "a")
        wait(for: [requested], timeout: 2)
    }

    func testAllMessagesLoadedOnceFirstMessageIsLoadedUntilCleared() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", parent: "b"), self.message("b", parent: "a")],
                        fromLoaded: true, into: conversationId, service: service)
            let conversation = service.getConversationForId(conversationId: conversationId, accountId: accountId1)
            XCTAssertEqual(conversation?.allMessagesLoaded, false)
            self.insert([self.message("a", parent: "")], fromLoaded: true, into: conversationId, service: service)
            XCTAssertEqual(conversation?.allMessagesLoaded, true)
        }
        let cleared = expectation(description: "Messages cleared")

        service.updateConversationMessages(conversationId: conversation.id)
        service.readMessages(of: conversation) { _ in
            XCTAssertFalse(conversation.allMessagesLoaded)
            cleared.fulfill()
        }
        wait(for: [cleared], timeout: 2)
    }

    func testOlderMessagesLoadOnceUntilThePageArrives() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", parent: "b"), self.message("b", parent: "a")],
                        fromLoaded: true, into: conversationId, service: service)
        }
        let requested = expectation(description: "Older messages requested once")
        requested.assertForOverFulfill = true
        adapter.requestId = 1
        adapter.onLoad = { from, _ in
            guard !from.isEmpty else { return }
            requested.fulfill()
        }

        service.loadOlderMessages(of: conversation)
        service.loadOlderMessages(of: conversation)
        wait(for: [requested], timeout: 2)
        XCTAssertTrue(conversation.isLoadingOlderMessages)

        deliverPage([], requestId: 7)
        XCTAssertTrue(conversation.isLoadingOlderMessages)
        deliverPage([message("a", parent: "")], requestId: 1)
        XCTAssertFalse(conversation.isLoadingOlderMessages)
    }

    func testEmptyPageEndsLoading() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("b", parent: "a")], fromLoaded: true, into: conversationId, service: service)
        }
        adapter.requestId = 1

        service.loadOlderMessages(of: conversation)
        deliverPage([], requestId: 1)
        XCTAssertFalse(conversation.isLoadingOlderMessages)
    }

    func testPageOfSkippedMessagesLoadsUntilTheNextPage() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", parent: "b")], fromLoaded: true, into: conversationId, service: service)
        }
        adapter.requestId = 1
        service.loadOlderMessages(of: conversation)
        adapter.requestId = 2

        deliverPage([message("b", parent: "a").updating { $0.type = .merge }], requestId: 1)
        XCTAssertTrue(conversation.isLoadingOlderMessages)
        deliverPage([], requestId: 2)
        XCTAssertFalse(conversation.isLoadingOlderMessages)
    }

    func testUnsentRequestDoesNotBlockLoading() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("b", parent: "a")], fromLoaded: true, into: conversationId, service: service)
        }
        let requested = expectation(description: "Older messages requested again")
        requested.expectedFulfillmentCount = 2
        adapter.onLoad = { from, _ in
            guard !from.isEmpty else { return }
            requested.fulfill()
        }

        service.loadOlderMessages(of: conversation)
        service.loadOlderMessages(of: conversation)
        wait(for: [requested], timeout: 2)
        XCTAssertFalse(conversation.isLoadingOlderMessages)
    }

    func testMessagesUntilTargetLoadWhileOlderMessagesLoad() throws {
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.message("c", parent: "b")], fromLoaded: true, into: conversationId, service: service)
        }
        let requested = expectation(description: "Messages until target requested")
        adapter.requestId = 1
        adapter.onLoad = { _, until in
            guard until != nil else { return }
            requested.fulfill()
        }

        service.loadOlderMessages(of: conversation)
        service.loadMessages(of: conversation, until: "a")
        wait(for: [requested], timeout: 2)
    }

    func testFeedRowLoadsOlderMessagesUntilAPost() throws {
        adapter.info = ["mode": "5", "title": title1]
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.comment("c", parent: "b")], fromLoaded: true, into: conversationId, service: service)
        }
        let requested = expectation(description: "Older messages requested")
        adapter.requestId = 1
        adapter.onLoad = { from, _ in
            guard !from.isEmpty else { return }
            XCTAssertEqual(from, "c")
            requested.fulfill()
        }

        let row = makeRow(for: conversation)
        wait(for: [requested], timeout: 2)
        deliverPage([post("b", parent: "a")], requestId: 1)

        waitForLastMessage("b", in: row)
    }

    func testFeedRowStopsLoadingAfterManyComments() throws {
        adapter.info = ["mode": "5", "title": title1]
        let conversation = try readyConversation { service, conversationId in
            let comments = (1...200).reversed().map { self.comment("\($0)", parent: "\($0 - 1)") }
            self.insert(comments, fromLoaded: true, into: conversationId, service: service)
        }
        let requested = expectation(description: "Older messages requested")
        requested.isInverted = true
        adapter.onLoad = { from, _ in
            guard !from.isEmpty else { return }
            requested.fulfill()
        }

        let row = makeRow(for: conversation)
        wait(for: [requested], timeout: 0.5)
        XCTAssertTrue(row.isFeed)
        XCTAssertEqual(row.lastMessage, "")
    }

    func testRowShowsThePostOnceTheConversationBecomesAFeed() throws {
        adapter.info = ["mode": "2", "title": title1]
        let conversation = try readyConversation { service, conversationId in
            self.insert([self.comment("c", parent: "b"), self.post("b", parent: "")],
                        fromLoaded: true, into: conversationId, service: service)
        }
        let row = makeRow(for: conversation)
        waitForLastMessage("c", in: row)

        adapter.info = ["mode": "5", "title": title1]
        _ = try readyConversation { _, _ in }

        waitForLastMessage("b", in: row)
    }

    private func post(_ id: String, parent: String) -> MessageModel {
        return message(id, parent: parent).updating { $0.content = id }
    }

    private func comment(_ id: String, parent: String) -> MessageModel {
        return post(id, parent: parent).updating { $0.reply = "post" }
    }

    private func waitForLastMessage(_ text: String, in row: ConversationRowVM) {
        let shown = expectation(description: "\(text) shown")
        row.$lastMessage
            .first { $0 == text }
            .sink { _ in shown.fulfill() }
            .store(in: &cancellables)
        wait(for: [shown], timeout: 2)
    }

    private func makeRow(for conversation: ConversationModel) -> ConversationRowVM {
        let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(), dbConnections: DBContainer())
        let injectionBag = InjectionBag(
            withDaemonService: DaemonService(dRingAdaptor: DRingAdapter()),
            withAccountService: AccountsService(withAccountAdapter: AccountAdapter(), dbManager: dbManager),
            withNameService: NameService(withNameRegistrationAdapter: NameRegistrationAdapter()),
            withConversationService: service,
            withContactsService: ContactsService(withContactsAdapter: ContactsAdapter(), dbManager: dbManager),
            withPresenceService: PresenceService(withPresenceAdapter: PresenceAdapter()),
            withNetworkService: NetworkService(),
            withCallService: CallService(),
            withVideoService: VideoService(),
            withAudioService: AudioService(),
            withDataTransferService: DataTransferService(withDataTransferAdapter: DataTransferAdapter()),
            withProfileService: ProfilesService(withProfilesAdapter: ProfilesAdapter()),
            withLocationSharingService: LocationSharingService(),
            withRequestsService: RequestsService(withRequestsAdapter: RequestsAdapter()),
            withSystemService: SystemService(withSystemAdapter: SystemAdapter()),
            withPeerSharingService: TestPeerSharingFactory.createService(),
            withCollaborationService: CollaborationService(withCollaborationAdapter: ObjCMockCollaborationAdapter()))
        let row = ConversationRowVM(with: injectionBag)
        row.conversation = conversation
        return row
    }

    // Inserts a loaded page on the service's queue, as the daemon's answer would be.
    private func deliverPage(_ messages: [MessageModel], requestId: Int) {
        let delivered = expectation(description: "Page inserted")
        service.onEvent = { [weak service] event in
            guard let service = service, case let .swarmLoaded(accountId, conversationId, _, _) = event else { return }
            _ = service.insertMessages(messages: messages, accountId: accountId, localJamiId: jamiId1,
                                       conversationId: conversationId, fromLoaded: true, requestId: requestId)
            delivered.fulfill()
        }
        service.eventSource.conversationLoaded(conversationId: conversationId1, accountId: accountId1,
                                               messages: [], requestId: requestId)
        wait(for: [delivered], timeout: 2)
    }

    private func message(_ id: String, parent: String) -> MessageModel {
        return MessageModel(withInfo: [MessageAttributes.interactionId.rawValue: id,
                                       MessageAttributes.type.rawValue: MessageType.text.rawValue,
                                       MessageAttributes.author.rawValue: jamiId2],
                            localJamiId: jamiId1)
            .updating { $0.parentId = parent }
    }

    private func insert(_ messages: [MessageModel], fromLoaded: Bool, into conversationId: String,
                        service: ConversationsService) {
        XCTAssertTrue(service.insertMessages(messages: messages, accountId: accountId1, localJamiId: jamiId1,
                                             conversationId: conversationId, fromLoaded: fromLoaded))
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
