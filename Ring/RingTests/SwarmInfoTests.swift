/*
 *  Copyright (C) 2023 Savoir-faire Linux Inc.
 *
 *  Author: Kateryna Kostiuk <kateryna.kostiuk@savoirfairelinux.com>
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

final class SwarmInfoTests: XCTestCase {

    private final class MockConversationsService: ConversationsService {
        var storedInfos = [String: String]()
        var updatedInfos: [String: String]?

        override func getConversationInfo(conversationId: String,
                                          accountId: String) -> [String: String] {
            return storedInfos
        }

        override func updateConversationInfos(accountId: String,
                                              conversationId: String,
                                              infos: [String: String]) {
            updatedInfos = infos
        }
    }

    var injectionBag: InjectionBag!
    var swarmInfo: SwarmInfo!
    private var conversationsService: MockConversationsService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let dBManager = DBManager(conversationHelper: ConversationDataHelper(),
                                  interactionHepler: InteractionDataHelper(),
                                  dbConnections: DBContainer())
        let daemonService = DaemonService(dRingAdaptor: DRingAdapter())
        let nameService = NameService(withNameRegistrationAdapter: NameRegistrationAdapter())
        let presenceService = PresenceService(withPresenceAdapter: PresenceAdapter())
        let videoService = VideoService()
        let audioService = AudioService()
        let callService = CallService()
        let systemService = SystemService(withSystemAdapter: SystemAdapter())
        let networkService = NetworkService()
        let accountService: AccountsService = AccountsService(withAccountAdapter: AccountAdapter(), dbManager: dBManager)
        let contactsService: ContactsService = ContactsService(withContactsAdapter: ContactsAdapter(), dbManager: dBManager)
        let profileService: ProfilesService =
            ProfilesService(withProfilesAdapter: ProfilesAdapter())
        let dataTransferService: DataTransferService =
            DataTransferService(withDataTransferAdapter: DataTransferAdapter())
        conversationsService = MockConversationsService(withConversationsAdapter: ConversationsAdapter(),
                                                        dbManager: dBManager)
        let locationSharingService: LocationSharingService =
            LocationSharingService()
        let requestsService: RequestsService =
            RequestsService(withRequestsAdapter: RequestsAdapter())

        injectionBag = InjectionBag(withDaemonService: daemonService,
                                    withAccountService: accountService,
                                    withNameService: nameService,
                                    withConversationService: conversationsService,
                                    withContactsService: contactsService,
                                    withPresenceService: presenceService,
                                    withNetworkService: networkService,
                                    withCallService: callService,
                                    withVideoService: videoService,
                                    withAudioService: audioService,
                                    withDataTransferService: dataTransferService,
                                    withProfileService: profileService,
                                    withLocationSharingService: locationSharingService,
                                    withRequestsService: requestsService,
                                    withSystemService: systemService,
                                    withPeerSharingService: TestPeerSharingFactory.createService(),
                                    withCollaborationService: CollaborationService(withCollaborationAdapter: ObjCMockCollaborationAdapter()))
        swarmInfo = SwarmInfo(injectionBag: injectionBag,
                              conversation: ConversationModel(info: ConversationInfo(type: .invitesOnly)))
    }

    override func tearDownWithError() throws {
        try super.tearDownWithError()
        injectionBag = nil
        swarmInfo = nil
        conversationsService = nil
    }

    func createParticipant(jamiId: String, role: ParticipantRole, registeredName: String,
                           profileName: String) -> ParticipantInfo {
        let participant = ParticipantInfo(jamiId: jamiId, role: role, profileService: injectionBag.profileService)
        participant.registeredName.accept(registeredName)
        participant.profileName.accept(profileName)
        return participant
    }

    func testParticipantsString_ExcludesInactiveParticipantsFromGeneratedTitle() {
        // Arrange
        let activeAdmin = createParticipant(jamiId: jamiId1, role: .admin, registeredName: "",
                                            profileName: "Eli")
        let activeMember = createParticipant(jamiId: jamiId2, role: .member, registeredName: "",
                                             profileName: "Dana")
        let activeInvited = createParticipant(jamiId: jamiId3, role: .invited, registeredName: "",
                                              profileName: "Mariah")
        let activeOverflow = createParticipant(jamiId: jamiId4, role: .member, registeredName: "",
                                               profileName: "Christine")
        let inactiveBanned = createParticipant(jamiId: "inactiveBanned", role: .banned, registeredName: "",
                                               profileName: "Al")
        let inactiveLeft = createParticipant(jamiId: "inactiveLeft", role: .left, registeredName: "",
                                             profileName: "Bo")

        // Act
        swarmInfo.participants.accept([activeAdmin, activeMember, activeInvited, activeOverflow,
                                       inactiveBanned, inactiveLeft])

        // Assert
        XCTAssertEqual(swarmInfo.participantsString.value, "Eli, Dana, Mariah, + 1")
        XCTAssertEqual(Set(swarmInfo.participantsNames.value), Set(["Eli", "Dana", "Mariah", "Christine"]))
        XCTAssertFalse(swarmInfo.participantsString.value.contains("Al"))
        XCTAssertFalse(swarmInfo.participantsString.value.contains("Bo"))
    }

    func testHasParticipantWithRegisteredName_True() {
        // Arrange
        let participant = createParticipant(jamiId: jamiId1, role: .admin, registeredName: registeredName1,
                                            profileName: "")
        swarmInfo.participants.accept([participant])
        // Act
        let result = swarmInfo.hasParticipantWithRegisteredName(name: registeredName1)
        // Assert
        XCTAssertTrue(result)
    }

    func testHasParticipantWithRegisteredName_False() {
        // Arrange
        let participant = createParticipant(jamiId: jamiId1, role: .admin, registeredName: registeredName1,
                                            profileName: "")
        swarmInfo.participants.accept([participant])
        // Act
        let result = swarmInfo.hasParticipantWithRegisteredName(name: registeredName2)
        // Assert
        XCTAssertFalse(result)
    }

    func testContainsSearchQuery_QuerIsRegisteredName_True() {
        // Arrange
        let participant = createParticipant(jamiId: jamiId1, role: .admin, registeredName: registeredName1,
                                            profileName: "")
        swarmInfo.participants.accept([participant])
        // Act
        let result = swarmInfo.contains(searchQuery: registeredName1)
        // Assert
        XCTAssertTrue(result)
    }

    func testContainsSearchQuery_QueryIsProfileName_True() {
        // Arrange
        let participant = createParticipant(jamiId: jamiId1, role: .admin, registeredName: "",
                                            profileName: profileName1)
        swarmInfo.participants.accept([participant])
        // Act
        let result = swarmInfo.contains(searchQuery: profileName1)
        // Assert
        XCTAssertTrue(result)
    }

    func testContainsSearchQuery_QueryIsJamiId_True() {
        // Arrange
        let participant = createParticipant(jamiId: jamiId1, role: .admin, registeredName: "",
                                            profileName: "")
        swarmInfo.participants.accept([participant])
        // Act
        let result = swarmInfo.contains(searchQuery: jamiId1)
        // Assert
        XCTAssertTrue(result)
    }

    func testContainsSearchQuery_QueryIsTitle_True() {
        // Arrange
        let swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: makeGroupConversation(title: title1))
        // Act
        let result = swarmInfo.contains(searchQuery: title1)
        // Assert
        XCTAssertTrue(result)
    }

    func testContainsSearchQuery_False() {
        // Arrange
        let participant = createParticipant(jamiId: jamiId1, role: .admin, registeredName: "",
                                            profileName: "")
        swarmInfo.participants.accept([participant])
        // Act
        let result = swarmInfo.contains(searchQuery: "test")
        // Assert
        XCTAssertFalse(result)
    }

    func testCallTargetForGroupConversationUsesResolvedURIWithoutDisplayName() {
        var info = ConversationInfo(type: .invitesOnly)
        info.addParticipant(jamiId: jamiId1)
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)
        let viewModel = makeSwarmInfoViewModel(conversation: conversation, title: title1)

        let target = viewModel.callTarget

        XCTAssertEqual(target?.uri, "swarm:\(conversationId1)")
        XCTAssertEqual(target?.displayName, "")
    }

    func testSwarmProfileActionsPlaceEditAfterCallActions() {
        XCTAssertEqual(SwarmProfileAction.available(canCall: true, canEdit: true,
                                                    canAddParticipants: false),
                       [.audioCall, .videoCall, .editProfile])
    }

    func testSwarmProfileActionsHideEditWithoutPermission() {
        XCTAssertEqual(SwarmProfileAction.available(canCall: true, canEdit: false,
                                                    canAddParticipants: false),
                       [.audioCall, .videoCall])
    }

    func testEditProfileActionUsesStandardEditSymbol() {
        XCTAssertEqual(SwarmProfileAction.editProfile.systemImage, "square.and.pencil")
    }

    func testProfileEditingIsAvailableForOneToOneContact() {
        XCTAssertTrue(SwarmInfoVM.profileEditingAllowed(isCoreDialog: true,
                                                        hasRemoteParticipant: true,
                                                        canUpdateProfile: false))
    }

    func testProfileEditingIsUnavailableForConversationWithYourself() {
        XCTAssertFalse(SwarmInfoVM.profileEditingAllowed(isCoreDialog: true,
                                                         hasRemoteParticipant: false,
                                                         canUpdateProfile: false))
    }

    func testProfileEditingIsAvailableForSwarmAdmin() {
        XCTAssertTrue(SwarmInfoVM.profileEditingAllowed(isCoreDialog: false,
                                                        hasRemoteParticipant: true,
                                                        canUpdateProfile: true))
    }

    func testProfileEditingIsUnavailableForSwarmMember() {
        XCTAssertFalse(SwarmInfoVM.profileEditingAllowed(isCoreDialog: false,
                                                         hasRemoteParticipant: true,
                                                         canUpdateProfile: false))
    }

    func testOneToOneProfileEditorEditsTheLocalContactProfile() {
        var info = ConversationInfo(type: .oneToOne)
        info.addParticipant(jamiId: jamiId1)
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)
        let viewModel = makeSwarmInfoViewModel(conversation: conversation, title: title1)

        guard let editingConversation = viewModel.conversationToEdit else {
            return XCTFail("Expected profile editing to be available")
        }
        XCTAssertTrue(editingConversation === conversation)
        let model = ConversationProfileEditorVM(conversation: editingConversation,
                                                injectionBag: injectionBag)
        XCTAssertFalse(model.isSwarm)
    }

    func testContactProfileActionsPlaceEditAfterCallActions() {
        let actions = ContactActions.make(isJamiAccount: true,
                                          isKnownContact: true,
                                          canEditProfile: true)

        XCTAssertEqual(actions.map(\.kind),
                       [.audioCall, .videoCall, .editProfile, .sendMessage,
                        .leaveConversation, .blockContact])
    }

    func testContactProfileActionsHideEditWhenEditingIsUnavailable() {
        let actions = ContactActions.make(isJamiAccount: true,
                                          isKnownContact: false,
                                          canEditProfile: false)

        XCTAssertEqual(actions.map(\.kind), [.audioCall, .videoCall, .sendMessage])
    }

    func testEditActionLabelStandsAloneWithoutTheHint() {
        XCTAssertEqual(SwarmProfileAction.editProfile.accessibilityLabel(for: title1, kind: .group),
                       L10n.ProfileEditor.editGroup)
        XCTAssertEqual(SwarmProfileAction.editProfile.accessibilityLabel(for: title1, kind: .contact),
                       L10n.ProfileEditor.editContact)
    }

    func testEditActionHintDistinguishesGroupFromContact() {
        XCTAssertEqual(SwarmProfileAction.editProfile.accessibilityHint(kind: .group),
                       L10n.ProfileEditor.editGroupHint)
        XCTAssertEqual(SwarmProfileAction.editProfile.accessibilityHint(kind: .contact),
                       L10n.ProfileEditor.editContactHint)
    }

    func testCallActionsHaveNoAccessibilityHint() {
        XCTAssertTrue(SwarmProfileAction.audioCall.accessibilityHint(kind: .group).isEmpty)
        XCTAssertTrue(SwarmProfileAction.videoCall.accessibilityHint(kind: .contact).isEmpty)
    }

    func testWhitespaceOnlyTitleFallsBackToParticipantNames() {
        let swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: makeGroupConversation())
        swarmInfo.participantsNames.accept(["Alice"])
        swarmInfo.title.accept("")
        let derivedTitle = swarmInfo.finalTitle.value

        swarmInfo.title.accept("   ")

        XCTAssertEqual(swarmInfo.finalTitle.value, derivedTitle)
    }

    func testTypeFollowsTheConversation() {
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: ConversationInfo(type: .feed))

        XCTAssertEqual(SwarmInfo(injectionBag: injectionBag, conversation: conversation).type.value, .feed)
    }

    func testSurroundingWhitespaceIsStrippedFromTitle() {
        let swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: makeGroupConversation(title: "  Team  "))

        XCTAssertEqual(swarmInfo.finalTitle.value, "Team")
    }

    func testSurroundingWhitespaceIsNotAProfileChange() {
        conversationsService.storedInfos = [ConversationAttributes.title.rawValue: "Team",
                                            ConversationAttributes.description.rawValue: "Weekly sync"]
        let model = ConversationProfileEditorVM(conversation: makeGroupConversation(),
                                                injectionBag: injectionBag)

        model.name = " Team "
        model.description = "Weekly sync  "

        XCTAssertFalse(model.hasChanges)
    }

    func testEmptyConversationAvatarDoesNotMaskParticipantAvatar() {
        let swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: makeGroupConversation())
        let bag = DisposeBag()
        var emissions = [Data?]()
        swarmInfo.finalAvatarData
            .subscribe(onNext: { emissions.append($0) })
            .disposed(by: bag)

        swarmInfo.avatarData.accept(Data())

        XCTAssertNil(emissions.last ?? nil)
    }

    func testConversationAvatarIsUsedWhenItHasContent() {
        let swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: makeGroupConversation())
        let avatar = Data([0x01, 0x02, 0x03])
        let bag = DisposeBag()
        var emissions = [Data?]()
        swarmInfo.finalAvatarData
            .subscribe(onNext: { emissions.append($0) })
            .disposed(by: bag)

        swarmInfo.avatarData.accept(avatar)

        XCTAssertEqual(emissions.last ?? nil, avatar)
    }

    func testSavingTrimsSurroundingWhitespace() {
        let model = ConversationProfileEditorVM(conversation: makeGroupConversation(),
                                                injectionBag: injectionBag)

        model.name = "  Team  "
        model.description = "  Weekly sync  "
        model.save()

        XCTAssertEqual(conversationsService.updatedInfos?[ConversationAttributes.title.rawValue], "Team")
        XCTAssertEqual(conversationsService.updatedInfos?[ConversationAttributes.description.rawValue],
                       "Weekly sync")
    }

    func testCoreDialogResolvesTitleFromParticipantNotFromInfos() {
        var info = ConversationInfo(type: .oneToOne)
        info.addParticipant(jamiId: jamiId1)
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)
        let swarmInfo = SwarmInfo(injectionBag: injectionBag, conversation: conversation)

        XCTAssertTrue(swarmInfo.title.value.isEmpty)
        XCTAssertFalse(swarmInfo.finalTitle.value.isEmpty)
    }

    func testOneToOneEndsWhenPeerLeft() {
        let swarmInfo = makeSwarmInfo(type: .oneToOne, members: [(jamiId1, "admin"), (jamiId2, "left")])

        XCTAssertTrue(swarmInfo.conversationEnded.value)
    }

    func testConversationWithYourselfIsNotEnded() {
        let swarmInfo = makeSwarmInfo(type: .oneToOne, members: [(jamiId1, "admin")])

        XCTAssertFalse(swarmInfo.conversationEnded.value)
    }

    func testGroupIsNotEndedForRemainingAdmin() {
        let swarmInfo = makeSwarmInfo(type: .invitesOnly, members: [(jamiId1, "admin")])

        XCTAssertFalse(swarmInfo.conversationEnded.value)
    }

    func testBannedMembersAreKeptApartFromParticipants() {
        let swarmInfo = makeSwarmInfo(type: .invitesOnly,
                                      members: [(jamiId1, "admin"), (jamiId2, "member"), (jamiId3, "banned")])

        XCTAssertEqual(Set(swarmInfo.participants.value.map(\.jamiId)), [jamiId1, jamiId2])
        XCTAssertEqual(swarmInfo.bannedParticipants.value.map(\.jamiId), [jamiId3])
    }

    func testBlockedMembersAreShownOnlyToUsersAllowedToUnban() {
        let banned = createParticipant(jamiId: jamiId3, role: .banned, registeredName: "", profileName: "Al")
        var restricted = ConversationInfo(type: .invitesOnly)
        restricted.permissions = ConversationPermissions(names: ["text"])
        let cases: [(info: ConversationInfo, expected: [String])] = [
            (ConversationInfo(type: .invitesOnly), [jamiId3]),
            (restricted, [])
        ]

        for testCase in cases {
            let swarmInfo = TestableSwarmInfo(participants: [], containsSearchQuery: false,
                                              hasParticipantWithRegisteredName: false)
            swarmInfo.conversation = ConversationModel(id: conversationId1, accountId: accountId1,
                                                       info: testCase.info)
            swarmInfo.bannedParticipants.accept([banned])

            let viewModel = SwarmInfoVM(with: injectionBag, swarmInfo: swarmInfo)

            XCTAssertEqual(viewModel.blockedMembers.map(\.jamiId), testCase.expected)
            XCTAssertTrue(viewModel.members.isEmpty)
        }
    }

    func testInviteSearchSurvivesContactUpdateAndDropsStaleSelection() {
        let contacts = injectionBag.contactsService.contacts
        contacts.accept([ContactModel(withDictionary: ["id": jamiId2]),
                         ContactModel(withDictionary: ["id": jamiId3])])
        let viewModel = makeSwarmInfoViewModel(conversation: makeGroupConversation(), title: "")
        viewModel.updateContactList()
        waitUntil { viewModel.participantsRows.count == 2 }
        viewModel.selections = [jamiId2, jamiId3]
        viewModel.inviteSearchText = jamiId3

        contacts.accept([ContactModel(withDictionary: ["id": jamiId3]),
                         ContactModel(withDictionary: ["id": jamiId4])])
        waitUntil { viewModel.selections == [jamiId3] }

        XCTAssertEqual(viewModel.participantsRows.map(\.id), [jamiId3])
    }

    func testInviteSheetCountsSelectionsAndReportsEmptySearch() {
        injectionBag.contactsService.contacts.accept([ContactModel(withDictionary: ["id": jamiId2])])
        let viewModel = makeSwarmInfoViewModel(conversation: makeGroupConversation(), title: "")
        viewModel.updateContactList()
        waitUntil { viewModel.participantsRows.count == 1 }

        viewModel.selections = [jamiId2]
        XCTAssertEqual(viewModel.inviteButtonTitle, L10n.Swarm.inviteOneMember)
        viewModel.selections = [jamiId2, jamiId3]
        XCTAssertEqual(viewModel.inviteButtonTitle, L10n.Swarm.inviteMemberCount(2))

        XCTAssertFalse(viewModel.showsNoInviteResults)
        viewModel.inviteSearchText = "no such contact"
        XCTAssertTrue(viewModel.showsNoInviteResults)
    }

    private func makeSwarmInfo(type: ConversationType, members: [(uri: String, role: String)]) -> SwarmInfo {
        var info = ConversationInfo(type: type)
        info.setParticipants(from: members.map { ["uri": $0.uri, "role": $0.role] }, accountURI: jamiId1)
        let conversation = ConversationModel(id: conversationId1, accountId: accountId1, info: info)
        return SwarmInfo(injectionBag: injectionBag, conversation: conversation)
    }

    private func makeSwarmInfoViewModel(conversation: ConversationModel,
                                        title: String) -> SwarmInfoVM {
        let testableSwarmInfo = TestableSwarmInfo(participants: [],
                                                  containsSearchQuery: false,
                                                  hasParticipantWithRegisteredName: false)
        testableSwarmInfo.conversation = conversation
        let viewModel = SwarmInfoVM(with: injectionBag, swarmInfo: testableSwarmInfo)
        viewModel.title = title
        return viewModel
    }
}

private extension SwarmInfoTests {
    func makeGroupConversation(title: String = "") -> ConversationModel {
        var info = ConversationInfo(type: .invitesOnly)
        info.title = title
        return ConversationModel(id: conversationId1, accountId: accountId1, info: info)
    }
}
