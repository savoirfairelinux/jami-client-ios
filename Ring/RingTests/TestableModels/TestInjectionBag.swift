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

@testable import Ring

/// Services on adapters that are never driven, for view models that need an
/// injection bag but whose tests don't reach the daemon.
func makeTestInjectionBag() -> InjectionBag {
    let dbManager = DBManager(conversationHelper: ConversationDataHelper(),
                              interactionHepler: InteractionDataHelper(),
                              dbConnections: DBContainer())
    return InjectionBag(withDaemonService: DaemonService(dRingAdaptor: DRingAdapter()),
                        withAccountService: AccountsService(withAccountAdapter: AccountAdapter(), dbManager: dbManager),
                        withNameService: NameService(withNameRegistrationAdapter: NameRegistrationAdapter()),
                        withConversationService: ConversationsService(withConversationsAdapter: ObjCMockConversationsAdapter(),
                                                                      dbManager: dbManager),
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
}
