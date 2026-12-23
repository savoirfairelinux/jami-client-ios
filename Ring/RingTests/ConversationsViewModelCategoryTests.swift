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

final class ConversationsViewModelCategoryTests: XCTestCase {

    private var injectionBag: InjectionBag!
    private var contactRow: ConversationRowVM!
    private var groupRow: ConversationRowVM!
    private var dataSource: TestableFilteredDataSource!
    private var viewModel: ConversationsViewModel!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let dBManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(),
                                  dbConnections: DBContainer())
        injectionBag = InjectionBag(withDaemonService: DaemonService(dRingAdaptor: DRingAdapter()),
                                    withAccountService: AccountsService(withAccountAdapter: AccountAdapter(), dbManager: dBManager),
                                    withNameService: NameService(withNameRegistrationAdapter: NameRegistrationAdapter()),
                                    withConversationService: ConversationsService(withConversationsAdapter: ConversationsAdapter(), dbManager: dBManager),
                                    withContactsService: ContactsService(withContactsAdapter: ContactsAdapter(), dbManager: dBManager),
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
        contactRow = ConversationRowVM(with: injectionBag)
        contactRow.conversation = ConversationModel(type: .oneToOne)
        groupRow = ConversationRowVM(with: injectionBag)
        groupRow.conversation = ConversationModel(type: .invitesOnly)
        dataSource = TestableFilteredDataSource(conversations: [contactRow, groupRow], injectionBag: injectionBag)
        viewModel = ConversationsViewModel(with: injectionBag,
                                           conversationsSource: dataSource,
                                           stateEmitter: ConversationStatePublisher())
    }

    override func tearDownWithError() throws {
        viewModel = nil
        dataSource = nil
        contactRow = nil
        groupRow = nil
        injectionBag = nil
        try super.tearDownWithError()
    }

    func testSearchListsConversationsOfEveryCategory() {
        viewModel.select(.groups)
        XCTAssertEqual(viewModel.filteredConversations.map(\.id), [groupRow.id])

        viewModel.setSearchActive(true)
        XCTAssertEqual(viewModel.filteredConversations.map(\.id), [contactRow.id, groupRow.id])

        viewModel.setSearchActive(false)
        XCTAssertEqual(viewModel.category, .groups)
        XCTAssertEqual(viewModel.filteredConversations.map(\.id), [groupRow.id])
    }

    func testSearchFindsAFeedWithOnlyItsOwnerByName() {
        var info = ConversationInfo(type: .feed)
        info.title = "Trail notes"
        info.setParticipants(from: [["uri": "owner"]], accountURI: "owner")
        groupRow.conversation = ConversationModel(info: info)
        groupRow.swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: groupRow.conversation)

        XCTAssertTrue(groupRow.matches("trail"))
        XCTAssertTrue(groupRow.matches("owner"))
        XCTAssertFalse(groupRow.matches("recipes"))
    }
}
