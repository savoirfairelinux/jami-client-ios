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

// swiftlint:disable file_length
class ConversationContentVM: ObservableObject {
    let messagePane: MessagePaneVM
    @Published var shouldShowMap: Bool = false
    @Published var coordinates = [LocationSharingAnnotation]()
    @Published var locationSharingiewModel: LocationSharingViewModel = LocationSharingViewModel()
    @Published var isTemporary: Bool = false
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
    @Published var syncMessage = ""
    private let log = SwiftyBeaver.self
    var currentAccountAvatar: UIImage = UIImage()
    var myContactsLocation: CLLocationCoordinate2D?
    var myCoordinate: CLLocationCoordinate2D?
    var temporaryPeerProfile: Profile?

    var accountService: AccountsService
    var profileService: ProfilesService
    var locationSharingService: LocationSharingService
    var conversationService: ConversationsService
    var nameService: NameService
    var requestsService: RequestsService
    var presenceService: PresenceService
    var currentlyTypingUsers: Set<String> = []
    private var typingNamesDisposeBag = DisposeBag()
    let callBannerViewModel: CallBannerViewModel

    private let callBannerStateSubject = PublishSubject<State>()
    lazy var callBannerState: Observable<State> = {
        return self.callBannerStateSubject.asObservable()
    }()

    let disposeBag = DisposeBag()

    /// The conversation the screen shows. It is replaced when a temporary
    /// conversation becomes a real one.
    private let conversationSource: BehaviorRelay<ConversationModel?>
    var conversation: ConversationModel! {
        return conversationSource.value
    }

    func load(_ conversation: ConversationModel) {
        self.messagePane.load(conversation)
    }

    @Published var typingIndicatorText = ""

    init (injectionBag: InjectionBag, row: ConversationRowVM) {
        let conversation = row.conversationChanges
        self.requestsService = injectionBag.requestsService
        self.conversationSource = conversation
        self.accountService = injectionBag.accountService
        self.profileService = injectionBag.profileService
        self.conversationService = injectionBag.conversationsService
        self.nameService = injectionBag.nameService
        self.presenceService = injectionBag.presenceService
        self.locationSharingService = injectionBag.locationSharingService
        self.messagePane = MessagePaneVM(injectionBag: injectionBag, row: row)
        self.callBannerViewModel = CallBannerViewModel(injectionBag: injectionBag,
                                                       conversation: conversation.asObservable(),
                                                       state: self.callBannerStateSubject)

        self.subscribeLocationEvents()
        self.subscribeUserAvatarForLocationSharing()
        self.subscribeToTypingStatus()
    }

    func subscribeBestName(bestName: Observable<String>) {
        self.messagePane.composer.subscribeBestName(bestName: bestName)
    }

    var syncTitle: String {
        return isFeed ? L10n.Feed.syncingTitle : L10n.Conversation.syncingTitle
    }

    private var isFeed: Bool {
        return conversation?.type == .feed
    }

    func updateSyncMessageIfNeeded() {
        if name.isEmpty { return }
        self.syncMessage = isFeed ? L10n.Feed.syncingMessage(name) : L10n.Conversation.synchronizationMessage(name)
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
}

// MARK: Location sharing
extension ConversationContentVM {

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
