/*
 * Copyright (C) 2026 Savoir-faire Linux Inc.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
 */

import XCTest
@testable import Ring

final class FeedCreationModelTests: XCTestCase {

    private var adapter: ObjCMockConversationsAdapter!
    private var model: FeedCreationModel!
    private var createdProfile: [String: String]?
    private var createdInviteAllContacts: Bool?

    override func setUp() {
        super.setUp()
        adapter = ObjCMockConversationsAdapter()
        adapter.onStartFeedConversation = { [weak self] profile, inviteAllContacts in
            self?.createdProfile = profile
            self?.createdInviteAllContacts = inviteAllContacts
            return "feed1"
        }
        let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(), dbConnections: DBContainer())
        let service = ConversationsService(withConversationsAdapter: adapter, dbManager: dbManager)
        model = FeedCreationModel(accountId: accountId1, conversationsService: service)
    }

    override func tearDown() {
        adapter = nil
        model = nil
        createdProfile = nil
        createdInviteAllContacts = nil
        super.tearDown()
    }

    func testCreateSendsTrimmedNameOnlyAndInvitesNobodyByDefault() {
        model.name = "  Garden  "
        model.description = "  "

        model.create()

        XCTAssertEqual(createdProfile, [ConversationAttributes.title.rawValue: "Garden"])
        XCTAssertEqual(createdInviteAllContacts, false)
        XCTAssertFalse(model.creationFailed)
    }

    func testCreateSendsWholeProfileAndAllContactsAudience() throws {
        model.name = "Garden"
        model.description = " Weekly news "
        model.avatar = UIImage(color: .red, size: CGSize(width: 10, height: 10))
        model.audience = .allContacts

        model.create()

        let profile = try XCTUnwrap(createdProfile)
        XCTAssertEqual(profile[ConversationAttributes.description.rawValue], "Weekly news")
        XCTAssertFalse(profile[ConversationAttributes.avatar.rawValue, default: ""].isEmpty)
        XCTAssertEqual(createdInviteAllContacts, true)
    }

    func testDaemonRefusalReportsFailure() {
        adapter.onStartFeedConversation = { _, _ in "" }
        model.name = "Garden"

        model.create()

        XCTAssertTrue(model.creationFailed)
    }
}
