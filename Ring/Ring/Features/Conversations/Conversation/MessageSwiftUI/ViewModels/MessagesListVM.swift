/*
 *  Copyright (C) 2017-2025 Savoir-faire Linux Inc.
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

import Foundation
import RxSwift
import RxRelay
import RxCocoa
import SwiftUI
import SwiftyBeaver

// swiftlint:disable type_body_length
// swiftlint:disable file_length
class MessagesListVM: ObservableObject {
    // view properties
    let timeline: MessageTimelineVM
    @Published var swarmColor = UIColor.defaultSwarmColor {
        didSet {
            guard oldValue != swarmColor else { return }
            self.timeline.swarmColor = swarmColor
        }
    }
    private var permissions = ConversationPermissions.unrestricted {
        didSet {
            guard oldValue != permissions else { return }
            self.messagePanel.permissions = permissions
            self.timeline.permissions = permissions
        }
    }
    @Published var screenTapped: Bool = false
    @Published var shouldShowMap: Bool = false
    @Published var coordinates = [LocationSharingAnnotation]()
    @Published var locationSharingiewModel: LocationSharingViewModel = LocationSharingViewModel()
    @Published var isTemporary: Bool = false
    @Published var isConversationEnded: Bool = false {
        didSet {
            guard oldValue != isConversationEnded else { return }
            self.timeline.isConversationEnded = isConversationEnded
        }
    }
    @Published var name: String = "" {
        didSet {
            updateSyncMessageIfNeeded()
        }
    }
    var displayNameForTemporary: String {
        let isSelfConversation = conversation.getParticipants().isEmpty
        if isSelfConversation {
            return name.withYourselfSuffix()
        }
        return name
    }

    var firstParticipantJamiId: String? {
        return conversation.getParticipants().first?.jamiId
    }

    @Published var isSyncing: Bool = false
    @Published var isBlocked: Bool = false
    @Published var syncMessage = ""
    var messagePanelTopY: CGFloat = 0
    private let log = SwiftyBeaver.self
    var currentAccountAvatar: UIImage = UIImage()
    var myContactsLocation: CLLocationCoordinate2D?
    var myCoordinate: CLLocationCoordinate2D?
    var temporaryPeerProfile: Profile?

    var accountService: AccountsService
    var profileService: ProfilesService
    var locationSharingService: LocationSharingService
    var conversationService: ConversationsService
    var contactsService: ContactsService
    var nameService: NameService
    var requestsService: RequestsService
    var presenceService: PresenceService
    var transferHelper: TransferHelper
    var messagePanel: MessagePanelVM
    let voiceRecording: VoiceRecordingVM
    var currentlyTypingUsers: Set<String> = []
    private var typingNamesDisposeBag = DisposeBag()
    let callBannerViewModel: CallBannerViewModel
    private let injectionBag: InjectionBag

    let actionHandler: MessageActionHandler

    private let messagePanelStateSubject = PublishSubject<State>()
    lazy var messagePanelState: Observable<State> = {
        return self.messagePanelStateSubject.asObservable()
    }()
    private let callBannerStateSubject = PublishSubject<State>()
    lazy var callBannerState: Observable<State> = {
        return self.callBannerStateSubject.asObservable()
    }()

    var conversationDisposeBag = DisposeBag()
    let disposeBag = DisposeBag()

    /// The conversation the screen shows. It is replaced when a temporary
    /// conversation becomes a real one.
    private let conversationSource: BehaviorRelay<ConversationModel?>
    var conversation: ConversationModel! {
        return conversationSource.value
    }

    /// Shows the conversation, then its messages.
    func load(_ conversation: ConversationModel) {
        self.conversationDisposeBag = DisposeBag()
        self.subscribePermissions(conversation: conversation)
        self.updatePreferences()
        self.messagePanel.canWriteDocuments = conversation.isSwarm()
        self.permissions = conversation.permissions
        self.timeline.load(conversation)
    }

    private func subscribePermissions(conversation: ConversationModel) {
        conversation.infoChanges
            .map { $0.permissions }
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] permissions in
                self?.permissions = permissions
            })
            .disposed(by: self.conversationDisposeBag)
    }

    @Published var typingIndicatorText = ""

    init (injectionBag: InjectionBag, transferHelper: TransferHelper, conversation: BehaviorRelay<ConversationModel?>,
          filter: TimelineFilter = .conversation) {
        self.injectionBag = injectionBag
        self.requestsService = injectionBag.requestsService
        self.conversationSource = conversation
        self.accountService = injectionBag.accountService
        self.profileService = injectionBag.profileService
        self.conversationService = injectionBag.conversationsService
        self.contactsService = injectionBag.contactsService
        self.nameService = injectionBag.nameService
        self.presenceService = injectionBag.presenceService
        self.transferHelper = transferHelper
        self.locationSharingService = injectionBag.locationSharingService
        self.messagePanel = MessagePanelVM(injectionBag: injectionBag, conversation: conversation,
                                           messagePanelState: self.messagePanelStateSubject)
        self.voiceRecording = VoiceRecordingVM(injectionBag: injectionBag,
                                               transferHelper: transferHelper,
                                               conversation: conversation,
                                               messagePanelState: self.messagePanelStateSubject)
        self.actionHandler = MessageActionHandler(injectionBag: injectionBag, conversation: conversation,
                                                  composer: self.messagePanel, voiceRecording: self.voiceRecording)
        self.timeline = MessageTimelineVM(injectionBag: injectionBag, transferHelper: transferHelper,
                                          actionHandler: self.actionHandler, conversation: conversation, filter: filter)
        self.callBannerViewModel = CallBannerViewModel(injectionBag: injectionBag,
                                                       conversation: conversation.asObservable(),
                                                       state: self.callBannerStateSubject)

        if case .thread(let rootId) = filter {
            self.messagePanel.threadRootId = rootId
        }
        self.voiceRecording.onSend = self.messagePanel.send
        self.voiceRecording.onStart = self.messagePanel.discardDraftAttachments
        self.actionHandler.attach(timeline: self.timeline)
        self.subscribeLocationEvents()
        self.subscribeSwarmPreferences()
        self.subscribeUserAvatarForLocationSharing()
        self.subscribeToTypingStatus()
    }

    func subscribeScreenTapped(screenTapped: Observable<Bool>) {
        screenTapped
            .subscribe(onNext: { [weak self] event in
                guard let self = self else { return }
                self.screenTapped = event
            })
            .disposed(by: self.disposeBag)
    }

    private lazy var destructiveActionExecutor = ConversationDestructiveActionExecutor(injectionBag: injectionBag)

    var removeConversationTitle: String {
        ConversationDestructiveAction.removeConversation.title(for: conversation)
    }

    var removeConversationConfirmation: String {
        ConversationDestructiveAction.removeConversation.confirmationMessage(for: conversation)
    }

    var removeConversationButtonTitle: String {
        ConversationDestructiveAction.removeConversation.confirmationButtonTitle(for: conversation)
    }

    func removeConversation() {
        destructiveActionExecutor.perform(.removeConversation, on: conversation)
    }

    func unblock() {
        guard let account = accountService.getAccount(fromAccountId: conversation.accountId),
              conversation.isCoredialog(),
              let jamiId = conversation.getParticipants().first?.jamiId,
              let contact = contactsService.contact(withHash: jamiId) else {
            return
        }

        contactsService.unbanContact(contact: contact, account: account)
        presenceService.subscribeBuddy(withAccountId: account.id,
                                       withJamiId: contact.hash,
                                       withFlag: true)
    }

    func subscribeBestName(bestName: Observable<String>) {
        self.messagePanel.subscribeBestName(bestName: bestName)
    }

    func updateSyncMessageIfNeeded() {
        if name.isEmpty { return }
        self.syncMessage = L10n.Conversation.synchronizationMessage(name)
    }

    func sendRequest() {
        guard let conversation = self.conversation else { return }
        let jamiId: String?
        if let contactJamiId = conversation.getParticipants().first?.jamiId {
            jamiId = contactJamiId
        } else if conversation.isOnlyLocalParticipant() {
            jamiId = conversation.getLocalParticipants()?.jamiId
        } else {
            jamiId = nil
        }
        guard let jamiId = jamiId else { return }
        let payload = self.profileService.accountVCardPayload(accountId: conversation.accountId)
        self.requestsService
            .sendContactRequest(to: jamiId,
                                withAccountId: conversation.accountId,
                                payload: payload,
                                peerProfile: temporaryPeerProfile)
            .subscribe(onCompleted: { [weak self, weak conversation] in
                guard let self = self,
                      let conversation = conversation else { return }
                self.temporaryPeerProfile = nil
                if conversation.isCoredialog() {
                    self.presenceService.subscribeBuddy(withAccountId: conversation.accountId,
                                                        withJamiId: jamiId,
                                                        withFlag: true)
                }
                DispatchQueue.main.async {[weak self] in
                    guard let self = self else { return }
                    self.isTemporary = false
                }
            }, onError: { [weak self] (_) in
                self?.log.error("Error sending contact request")
            })
            .disposed(by: self.disposeBag)
    }

    func subscribeLocationEvents() {
        self.locationSharingService
            .peerUriAndLocationReceived
            .subscribe(onNext: { [weak self] tuple in
                guard let self = self else { return }
                DispatchQueue.main.async {
                    if let coordinates = tuple.1 {
                        self.myContactsLocation = coordinates
                    } else {
                        self.myContactsLocation = nil
                    }
                    self.updateCoordinatesList()
                }
            })
            .disposed(by: self.disposeBag)

        self.locationSharingService.currentLocation
            .subscribe(onNext: { [weak self] myCurrentLocation in
                guard let self = self else { return }
                if let myCurrentLocation = myCurrentLocation {
                    self.myCoordinate = myCurrentLocation.coordinate
                } else {
                    self.myCoordinate = nil
                }
                self.updateCoordinatesList()
            })
            .disposed(by: self.disposeBag)
    }

    func subscribeUserAvatarForLocationSharing() {
        profileService.getAccountProfile(accountId: self.conversation.accountId)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] profile in
                guard let self = self else { return }
                let account = self.accountService.getAccount(fromAccountId: self.conversation.accountId)
                let defaultAvatar = UIImage.defaultJamiAvatarFor(profileName: profile.alias, account: account, size: 16)
                // The view has a max size 50. Create a larger image for better resolution.
                if let photo = profile.photo,
                   let image = photo.createImage(size: 100) {
                    self.currentAccountAvatar = image
                } else {
                    self.currentAccountAvatar = defaultAvatar
                }
                self.updateCoordinatesList()
            })
            .disposed(by: self.disposeBag)
    }

    private func updateCoordinatesList() {
        var coordinates = [LocationSharingAnnotation]()
        if let myContactsLocation = self.myContactsLocation {
            coordinates.append(LocationSharingAnnotation(coordinate: myContactsLocation, avatar: UIImage()))
        }
        if let myLocation = self.myCoordinate {
            coordinates.append(LocationSharingAnnotation(coordinate: myLocation, avatar: self.currentAccountAvatar))
        }
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.coordinates = coordinates
            self.shouldShowMap = self.isAlreadySharingLocation() && !coordinates.isEmpty
        }
    }

    func updateBlockedStatus(blocked: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.isBlocked = blocked
        }
    }

    private func subscribeSwarmPreferences() {
        self.conversationService
            .sharedResponseStream
            .filter({ [weak self] (event) -> Bool in
                return event.eventType == ServiceEventType.conversationPreferencesUpdated &&
                    event.getEventInput(ServiceEventInput.accountId) == self?.conversation.accountId &&
                    event.getEventInput(ServiceEventInput.conversationId) == self?.conversation.id
            })
            .subscribe(onNext: { [weak self] _ in
                self?.updatePreferences()
            })
            .disposed(by: self.disposeBag)
    }

    func subscribeToTypingStatus() {
        conversationService.typingStatusStream
            .filter { [weak self] status in
                guard let self = self else { return false }
                return status.conversationId == self.conversation.id
            }
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] status in
                guard let self = self else { return }
                let typingUsers = self.currentlyTypingUsers
                if status.status == 1 {
                    self.currentlyTypingUsers.insert(status.from)
                } else {
                    self.currentlyTypingUsers.remove(status.from)
                }
                if self.currentlyTypingUsers != typingUsers {
                    self.subscribeTypingNames()
                }
            })
            .disposed(by: disposeBag)
    }

    private func subscribeTypingNames() {
        typingNamesDisposeBag = DisposeBag()
        let jamiIds = Array(currentlyTypingUsers)
        guard !jamiIds.isEmpty,
              let account = accountService.getAccount(fromAccountId: conversation.accountId) else {
            updateTypingIndicatorText(users: jamiIds)
            return
        }
        Observable.combineLatest(jamiIds.map {
            ContactsUtils.bestName(of: $0, account: account, profileService: profileService, nameService: nameService)
        })
        .observe(on: MainScheduler.instance)
        .subscribe(onNext: { [weak self] names in
            self?.updateTypingIndicatorText(users: names)
        })
        .disposed(by: typingNamesDisposeBag)
    }

    private func updateTypingIndicatorText(users: [String]) {
        switch users.count {
        case 0:
            typingIndicatorText = ""
        case 1:
            typingIndicatorText = L10n.Conversation.typingIndicatorOneUser(users[0])
        case 2:
            typingIndicatorText = L10n.Conversation.typingIndicatorTwoUsers(users[0], users[1])
        default:
            let othersTypingCount = users.count - 2

            if othersTypingCount == 1 {
                typingIndicatorText = L10n.Conversation.typingIndicatorOtherUsers(users[0], users[1], othersTypingCount)
            } else {
                typingIndicatorText = L10n.Conversation.typingIndicatorOthersUsers(users[0], users[1], othersTypingCount)
            }
        }
    }

    private func updatePreferences() {
        let preferences = self.conversation.preferences
        let color = UIColor(hexString: preferences.color)
        DispatchQueue.main.async { [weak self] in
            if let color = color {
                self?.swarmColor = color
            }
            self?.messagePanel.defaultEmoji = preferences.symbol
        }
    }

}

// MARK: Location sharing
extension MessagesListVM {

    func isAlreadySharingLocation() -> Bool {
        return peerIsAlreadySharingLocation() || self.isAlreadySharingMyLocation()
    }

    func peerIsAlreadySharingLocation() -> Bool {
        guard let jamiId = self.conversation.getParticipants().first?.jamiId else { return true }
        let accountId = self.conversation.accountId
        return self.locationSharingService
            .isAlreadySharing(accountId: accountId,
                              contactUri: jamiId)
    }

    func isAlreadySharingMyLocation() -> Bool {
        guard let jamiId = self.conversation.getParticipants().first?.jamiId else { return true }
        let accountId = self.conversation.accountId
        return self.locationSharingService.isAlreadySharingMyLocation(accountId: accountId, contactUri: jamiId)
    }

    func startSendingLocation(duration: TimeInterval) {
        guard let jamiId = self.conversation.getParticipants().first?.jamiId else { return }
        self.locationSharingService.startSharingLocation(from: self.conversation.accountId,
                                                         to: jamiId,
                                                         duration: duration)
    }

    func stopSendingLocation() {
        guard let jamiId = self.conversation.getParticipants().first?.jamiId else { return }
        self.locationSharingService.stopSharingLocation(accountId: self.conversation.accountId,
                                                        contactUri: jamiId)
    }

    func getMyLocationSharingRemainedTime() -> Int {
        guard let jamiId = self.conversation.getParticipants().first?.jamiId else { return 0 }
        return self.locationSharingService.getMyLocationSharingRemainedTime(accountId: self.conversation.accountId, contactUri: jamiId)
    }

    func getMyLocationSharingRemainedTimeText() -> String {
        let remainingTime = getMyLocationSharingRemainedTime()
        let hours = remainingTime / 60
        let minutes = remainingTime % 60

        let hourString = hours == 1 ? "hour" : "hours"
        let minuteString = minutes == 1 ? "minute" : "minutes"

        if hours == 0 {
            if minutes == 0 {
                return "0 minutes"
            } else {
                return "\(minutes) \(minuteString)"
            }
        } else {
            if minutes == 0 {
                return "\(hours) \(hourString)"
            } else {
                return "\(hours) \(hourString), \(minutes) \(minuteString)"
            }
        }
    }
}
// swiftlint:enable type_body_length
