/*
 *  Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

final class ConversationDestructiveActionTests: XCTestCase {

    func createConversation(conversationId: String, jamiId: String, type: ConversationType, accountId: String) -> ConversationModel {
        let uri = JamiURI.init(schema: URIType.ring, infoHash: jamiId)
        var info = ConversationInfo(type: type)
        info.participants = [ConversationParticipant(jamiId: uri.hash ?? "")]
        info.hash = uri.hash ?? ""
        return ConversationModel(id: conversationId, accountId: accountId, info: info)
    }

    func testSmartListDestructiveActions_SwarmOneToOne() {
        // Arrange
        let conversation = createConversation(conversationId: conversationId1, jamiId: jamiId1, type: .oneToOne, accountId: accountId1)

        // Act
        let actions = ConversationDestructiveAction.availableActions(for: conversation)

        // Assert
        XCTAssertEqual(actions, [.blockContact, .removeContact, .removeConversation])
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.title(for: conversation), L10n.Swarm.removeConversation)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationMessage(for: conversation), L10n.Alerts.confirmRemoveOneToOneConversation)
    }

    func testSmartListDestructiveActions_SwarmGroup() {
        // Arrange
        var info = ConversationInfo(type: .invitesOnly)
        info.addParticipant(jamiId: jamiId1)
        info.addParticipant(jamiId: jamiId2)
        info.addParticipant(jamiId: jamiId3)
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)

        // Act
        let actions = ConversationDestructiveAction.availableActions(for: conversation)

        // Assert
        XCTAssertEqual(actions, [.removeConversation])
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.title(for: conversation), L10n.Swarm.leaveConversation)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationMessage(for: conversation), L10n.Alerts.confirmLeaveConversation)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationButtonTitle(for: conversation), L10n.Global.leave)
    }

    func testSmartListDestructiveActions_Sip() {
        // Arrange
        let uri = JamiURI(schema: .sip, infoHash: sipTestNumber1)
        var info = ConversationInfo(type: .sip)
        info.participants = [ConversationParticipant(jamiId: uri.hash ?? "")]
        info.hash = sipTestNumber1
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)

        // Act
        let actions = ConversationDestructiveAction.availableActions(for: conversation)

        // Assert
        XCTAssertEqual(actions, [.removeConversation])
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.title(for: conversation), L10n.Swarm.removeConversation)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationMessage(for: conversation), L10n.Alerts.confirmDeleteConversation)
    }

    private func createFeed(localRole: ParticipantRole, isSynchronizing: Bool = false) -> ConversationModel {
        var owner = ConversationParticipant(jamiId: jamiId1, isLocal: localRole == .admin)
        owner.role = .admin
        var subscriber = ConversationParticipant(jamiId: jamiId2, isLocal: localRole != .admin)
        subscriber.role = .member
        var info = ConversationInfo(type: .feed)
        info.participants = [owner, subscriber]
        info.isSynchronizing = isSynchronizing
        return ConversationModel(id: conversationId1, accountId: accountId1, info: info)
    }

    func testSubscriberUnsubscribesFromAFeed() {
        let feed = createFeed(localRole: .member)

        XCTAssertEqual(ConversationDestructiveAction.availableActions(for: feed), [.removeConversation])
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.title(for: feed), L10n.Swarm.unsubscribe)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationMessage(for: feed), L10n.Alerts.confirmUnsubscribe)
    }

    func testSynchronizingFeedIsRemovedWithoutAssumingTheRole() {
        let feed = createFeed(localRole: .member, isSynchronizing: true)

        XCTAssertEqual(ConversationDestructiveAction.removeConversation.title(for: feed), L10n.Swarm.removeConversation)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationMessage(for: feed), L10n.Alerts.confirmDeleteConversation)
    }

    func testOwnerRemovesAFeed() {
        let feed = createFeed(localRole: .admin)

        XCTAssertEqual(ConversationDestructiveAction.removeConversation.title(for: feed), L10n.Swarm.removeFeed)
        XCTAssertEqual(ConversationDestructiveAction.removeConversation.confirmationMessage(for: feed), L10n.Alerts.confirmRemoveFeed)
    }
}
