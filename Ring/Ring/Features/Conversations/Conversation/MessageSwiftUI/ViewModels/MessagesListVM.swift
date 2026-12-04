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

enum MessageInfo: State {
    case updateRead(messageId: String, message: MessageReadObserver)
    case updateDisplayname(jamiId: String, message: NameObserver)
    case openThread(messageId: String)
}

enum MessagePanelState: State {
    case send(messages: [OutgoingMessage])
    case editMessage(content: String, messageId: String)
    case registerTypingIndicator(typingStatus: Bool)
    case sendPhoto
    case openGalery
    case shareLocation
    case recordVido
    case sendFile
    case newCollabDocument
    case joinActiveCall(call: ActiveCall, withVideo: Bool)
    case microphonePermissionDenied

    func toString() -> String {
        switch self {
        case .send:
            return "send message"
        case .editMessage:
            return "edit message"
        case .openGalery:
            return L10n.Alerts.uploadPhoto
        case .shareLocation:
            return L10n.Alerts.locationSharing
        case .recordVido:
            return L10n.Alerts.recordVideoMessage
        case .sendFile:
            return L10n.Alerts.uploadFile
        case .sendPhoto:
            return L10n.Alerts.sendPhoto
        case .newCollabDocument:
            return L10n.Collab.newDocument
        default:
            return ""
        }
    }

    func imageName() -> String {
        switch self {
        case .openGalery:
            return "photo"
        case .shareLocation:
            return "location"
        case .recordVido:
            return "camera"
        case .sendFile:
            return "doc"
        case .sendPhoto:
            return "camera"
        case .newCollabDocument:
            return "square.and.pencil"
        default:
            return ""
        }

    }
}

// swiftlint:disable type_body_length
// swiftlint:disable file_length
class MessagesListVM: ObservableObject, AvatarRelayProviding {
    // view properties
    let contextMenuModel: ContextMenuVM
    private let reactionActions: ReactionActions
    @Published var messagesModels = [MessageContainerModel]() {
        didSet {
            self.refreshListedMessages()
        }
    }
    @Published private(set) var listedMessages = [MessageContainerModel]()
    @Published private(set) var showsEmptyFeed = false
    private var feedOwnerDisposeBag = DisposeBag()
    private(set) var threads = MessageThreads.empty
    private var isThreadedView = false
    var threadRootId: String? {
        didSet {
            self.messagePanel.threadRootId = threadRootId
        }
    }
    private var threadedViewDisposeBag = DisposeBag()
    @Published var scrollToId: String?
    @Published var scrollToReplyTarget: String? // message id of a reply target that we should scroll
    var temporaryReplyTarget: String? // used to keep a message id of a reply target that we should scroll if this message not loaded yet. ScrollToReplyTarget should be updated after messages loaded
    @Published var swarmColor = UIColor.defaultSwarmColor {
        didSet {
            guard oldValue != swarmColor else { return }
            self.messagesModels.forEach { message in
                message.swarmColorUpdated(color: swarmColor)
            }
        }
    }
    private var permissions = ConversationPermissions.unrestricted {
        didSet {
            guard oldValue != permissions else { return }
            self.messagePanel.permissions = permissions
            self.messagesModels.forEach { message in
                message.messageContent.permissions = permissions
            }
        }
    }
    @Published var atTheBottom = true {
        didSet {
            lastMessageBeforeScroll = atTheBottom ? nil : self.listedMessages.first?.message.id
            if atTheBottom {
                withAnimation { [weak self] in
                    guard let self = self else { return }
                    self.numberOfNewMessages = 0
                }
            }
        }
    }
    @Published var numberOfNewMessages: Int = 0
    @Published var screenTapped: Bool = false
    @Published var shouldShowMap: Bool = false
    @Published var coordinates = [LocationSharingAnnotation]()
    @Published var locationSharingiewModel: LocationSharingViewModel = LocationSharingViewModel()
    @Published var isTemporary: Bool = false
    @Published var isConversationEnded: Bool = false {
        didSet {
            guard oldValue != isConversationEnded else { return }
            self.messagesModels.forEach { message in
                message.messageContent.isConversationEnded = isConversationEnded
            }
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
    var contactAvatar: UIImage = UIImage()
    var currentAccountAvatar: UIImage = UIImage()
    var accountProfileName: String = ""
    var myContactsLocation: CLLocationCoordinate2D?
    var myCoordinate: CLLocationCoordinate2D?
    var temporaryPeerProfile: Profile?

    var accountService: AccountsService
    var profileService: ProfilesService
    var dataTransferService: DataTransferService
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
    var callBannerViewModel: CallBannerViewModel
    private let injectionBag: InjectionBag
    private var avatarFactory: AvatarProviderFactory?

    let actionHandler: MessageActionHandler

    // state
    private let contextStateSubject = PublishSubject<State>()
    lazy var contextMenuState: Observable<State> = {
        return self.contextStateSubject.share()
    }()

    private let messagePanelStateSubject = PublishSubject<State>()
    lazy var messagePanelState: Observable<State> = {
        return self.messagePanelStateSubject.asObservable()
    }()

    var lastMessage = BehaviorRelay<String>(value: "")
    var lastMessageDate = BehaviorRelay<String>(value: "")
    var lastMessageDisposeBag = DisposeBag()

    var conversationDisposeBag = DisposeBag()
    let disposeBag = DisposeBag()

    var lastMessageBeforeScroll: String?

    var loading = true // to avoid a new loading while previous one still executing
    private let cacheLock = NSLock()
    var avatars: ThreadSafeDictionary<String, BehaviorRelay<Data?>>
    var names: ThreadSafeDictionary<String, BehaviorRelay<String>>
    // last read
    // dictionary of participant id and last read message Id
    var lastReadMessageForParticipant: ThreadSafeDictionary<String, String>
    // dictionary of message id and array of participants for whom the message is last read
    // Track last-read participant IDs per message; view will render providers for these IDs
    var lastRead: ThreadSafeDictionary<String, BehaviorRelay<[String]>>
    var lastDelivered: MessageContainerModel? {
        didSet {
            assert(Thread.isMainThread)
            if let previous = oldValue {
                // remove sent mark from previous last delivered message
                previous.displayLastSent(state: false)
            }

            if let new = lastDelivered {
                // display sent mark for last delivered message
                new.displayLastSent(state: true)
            }
        }
    }
    var conversation: ConversationModel! {
        didSet {
            let conversation: ConversationModel = self.conversation
            conversationService.readMessages(of: conversation) { [weak self] snapshot in
                self?.invalidateAndSetupConversationSubscriptions(conversation: conversation, snapshot: snapshot)
            }
            self.updatePreferences()
            self.updateLastDisplayed()
            self.callBannerViewModel = CallBannerViewModel(injectionBag: self.injectionBag, conversation: self.conversation, state: self.messagePanelStateSubject)
            self.messagePanel.canWriteDocuments = self.conversation.isSwarm()
            self.permissions = self.conversation.permissions
            self.voiceRecording.conversation = self.conversation
            let localJamiId = self.accountService.getAccount(fromAccountId: self.conversation.accountId)?.jamiId
            self.reactionActions.configure(conversation: self.conversation, localJamiId: localJamiId)
            self.subscribeThreadedView(conversation: self.conversation)
            self.messagePanel.isFeed = self.isFeed
            self.subscribeFeedOwnerName()
        }
    }

    private func subscribeFeedOwnerName() {
        self.feedOwnerDisposeBag = DisposeBag()
        guard self.isFeed,
              let owner = self.conversation.getParticipants().first(where: { $0.role == .admin }) else {
            self.messagePanel.feedOwnerName = ""
            return
        }
        self.nameRelay(for: owner.jamiId)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] name in
                self?.messagePanel.feedOwnerName = name
            })
            .disposed(by: self.feedOwnerDisposeBag)
    }

    private func subscribeThreadedView(conversation: ConversationModel) {
        self.threadedViewDisposeBag = DisposeBag()
        guard conversation.isSwarm() else {
            self.applyThreadedView(false)
            return
        }
        guard !self.isFeed else {
            self.applyThreadedView(true)
            return
        }
        UserDefaults.standard.rx
            .observe(Bool.self, DefaultsKeys.threadedView(accountId: conversation.accountId))
            .map { $0 ?? false }
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] enabled in
                self?.applyThreadedView(enabled)
            })
            .disposed(by: self.threadedViewDisposeBag)
    }

    private func applyThreadedView(_ enabled: Bool) {
        guard self.isThreadedView != enabled else { return }
        self.isThreadedView = enabled
        self.refreshListedMessages()
        self.computeSequencing()
    }

    private func refreshListedMessages() {
        guard self.isThreadedView || self.threadRootId != nil else {
            self.threads = .empty
            self.listedMessages = self.messagesModels
            self.updateThreadSummaries()
            return
        }
        let localJamiId = self.accountService.getAccount(fromAccountId: self.conversation.accountId)?.jamiId ?? ""
        let threads = MessageThreads(newestFirst: self.messagesModels.map { $0.message }, localJamiId: localJamiId)
        self.threads = threads
        if let rootId = self.threadRootId {
            self.listedMessages = self.messagesModels.filter { $0.id == rootId || threads.rootId(of: $0.id) == rootId }
        } else if self.isFeed {
            self.listedMessages = self.messagesModels.filter { FeedTimeline.listsAsPost($0.message) }
        } else {
            self.listedMessages = self.messagesModels.filter { !threads.isReplyInThread($0.id) }
        }
        self.updateThreadSummaries()
        self.updateFeedLoading()
    }

    var isFeed: Bool {
        return self.conversation?.type == .feed
    }

    private func updateFeedLoading() {
        guard self.isFeed, self.threadRootId == nil else {
            self.showsEmptyFeed = false
            return
        }
        let isComplete = self.allLoaded()
        let showsEmptyFeed = self.listedMessages.isEmpty && isComplete
        if self.showsEmptyFeed != showsEmptyFeed {
            self.showsEmptyFeed = showsEmptyFeed
        }
        if !isComplete && self.listedMessages.count < Self.feedPostsToFillScreen {
            DispatchQueue.main.async { [weak self] in
                self?.loadMore()
            }
        }
    }

    private static let feedPostsToFillScreen = 10

    private func updateThreadSummaries() {
        if let rootId = self.threadRootId {
            let dividerText = self.threads.summary(of: rootId).map { summary in
                summary.replyCount == 1 ? L10n.Conversation.threadOneReply : L10n.Conversation.threadReplies(summary.replyCount)
            }
            if let root = self.getMessage(messageId: rootId), root.messageRow.threadDividerText != dividerText {
                root.messageRow.threadDividerText = dividerText
            }
            return
        }
        for container in self.messagesModels {
            let summary = self.threads.summary(of: container.id)
            if container.stackViewModel.threadSummary != summary {
                container.stackViewModel.threadSummary = summary
            }
        }
    }

    // MARK: - Avatar/Name relay accessors for SwiftUI views
    func avatarRelay(for jamiId: String) -> BehaviorRelay<Data?> {
        let (relay, inserted) = avatars.getOrInsert(key: jamiId) {
            BehaviorRelay<Data?>(value: nil)
        }
        if inserted { getInformationForContact(id: jamiId) }
        return relay
    }

    func nameRelay(for jamiId: String) -> BehaviorRelay<String> {
        let (relay, inserted) = names.getOrInsert(key: jamiId) {
            BehaviorRelay<String>(value: "")
        }
        if inserted { getInformationForContact(id: jamiId) }
        return relay
    }

    func makeAvatarFactory() -> AvatarProviderFactory {
        if let factory = avatarFactory { return factory }
        let factory = AvatarProviderFactory(relayProvider: self, profileService: profileService)
        avatarFactory = factory
        return factory
    }

    func invalidateAndSetupConversationSubscriptions(conversation: ConversationModel, snapshot: [MessageModel]) {
        self.conversationDisposeBag = DisposeBag()
        self.subscribeForNewMessages(conversation: conversation, snapshot: snapshot)
        self.subscribeMessageUpdates(conversation: conversation)
        self.subscribeReactions(conversation: conversation)
        self.subscribePermissions(conversation: conversation)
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

    init (injectionBag: InjectionBag, transferHelper: TransferHelper) {
        self.injectionBag = injectionBag
        self.avatars = ThreadSafeDictionary(lock: cacheLock)
        self.names = ThreadSafeDictionary(lock: cacheLock)
        self.lastReadMessageForParticipant = ThreadSafeDictionary(lock: cacheLock)
        self.lastRead = ThreadSafeDictionary(lock: cacheLock)
        self.actionHandler = MessageActionHandler(injectionBag: injectionBag)
        self.requestsService = injectionBag.requestsService
        self.conversation = ConversationModel(type: .invitesOnly)
        self.accountService = injectionBag.accountService
        self.profileService = injectionBag.profileService
        self.dataTransferService = injectionBag.dataTransferService
        self.conversationService = injectionBag.conversationsService
        self.reactionActions = ReactionActions(conversationService: injectionBag.conversationsService)
        self.contextMenuModel = ContextMenuVM(reactionActions: self.reactionActions)
        self.contactsService = injectionBag.contactsService
        self.nameService = injectionBag.nameService
        self.presenceService = injectionBag.presenceService
        self.transferHelper = transferHelper
        self.locationSharingService = injectionBag.locationSharingService
        self.messagePanel = MessagePanelVM(messagePanelState: self.messagePanelStateSubject)
        self.voiceRecording = VoiceRecordingVM(injectionBag: injectionBag,
                                               transferHelper: transferHelper,
                                               messagePanelState: self.messagePanelStateSubject)
        self.callBannerViewModel = CallBannerViewModel(injectionBag: injectionBag, conversation: self.conversation, state: self.messagePanelStateSubject)

        self.voiceRecording.onSend = self.messagePanel.send
        self.voiceRecording.onStart = self.messagePanel.discardDraftAttachments
        self.actionHandler.conversationActions = self
        self.subscribeLocationEvents()
        self.subscribeSwarmPreferences()
        self.subscribeUserAvatarForLocationSharing()
        self.subscribeReplyTarget()
        self.subscribeMessagesActions()
        self.subscribeToTypingStatus()
        self.subscribeTimeChanges()
    }

    private func subscribeTimeChanges() {
        Observable.merge(NotificationCenter.default.rx.notification(UIApplication.significantTimeChangeNotification),
                         NotificationCenter.default.rx.notification(.NSSystemTimeZoneDidChange))
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in
                guard let self = self else { return }
                self.computeSequencing()
                self.messagesModels.forEach { $0.refreshDates() }
            })
            .disposed(by: self.disposeBag)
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

    func receiveReply(newMessage: MessageContainerModel, fromHistory: Bool, batch: [MessageModel]) {
        let replyId = newMessage.message.reply
        if let replyContentTarget = self.getReplyContentTarget(for: replyId) {
            newMessage.replyTarget.target = replyContentTarget
        } else if let message = batch.first(where: { $0.id == replyId }) {
            newMessage.setReplyTarget(message: message)
        } else {
            self.loadReplyTarget(newMessage: newMessage)
        }
    }

    private func getReplyContentTarget(for replyId: String) -> MessageContentVM? {
        if let replyContent = self.getMessage(messageId: replyId) {
            return replyContent.messageContent
        }
        return nil
    }

    func loadReplyTarget(newMessage: MessageContainerModel) {
        let replyId = newMessage.message.reply
        let result = self.conversationService.loadTargetReply(conversationId: self.conversation.id, accountId: self.conversation.accountId, target: replyId)
        if case .messageFound(let message) = result {
            newMessage.setReplyTarget(message: message)
        }
    }

    func getMessage(messageId: String) -> MessageContainerModel? {
        return self.messagesModels.filter({ messageModel in
            messageModel.message.id == messageId
        }).first
    }

    func targetReplyReceived(target: MessageModel) {
        self.messagesModels.forEach { messageModel in
            self.updateTargetReplyIfNeed(target: target, container: messageModel)
        }
    }

    private func updateTargetReplyIfNeed(target: MessageModel,
                                         container: MessageContainerModel) {
        guard container.replyTarget.target == nil,
              container.message.isReply(),
              container.message.reply == target.id else { return }
        container.setReplyTarget(message: target)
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
                self.accountProfileName = profile.alias ?? ""
                if let account = account {
                    let name = self.accountProfileName.isEmpty ? self.resolveAccountName(from: account) : self.accountProfileName
                    self.updateName(name: name.withYourselfSuffix(), jamiId: account.jamiId)
                }
                self.updateCoordinatesList()
            })
            .disposed(by: self.disposeBag)
    }

    func subscribeReplyTarget() {
        self.conversationService.replyTargets
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] targets in
                guard let self = self else { return }
                for target in targets {
                    self.targetReplyReceived(target: target)
                }
            })
            .disposed(by: self.disposeBag)
    }

    func subscribeReactions(conversation: ConversationModel) {
        conversation.reactionsUpdated
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] message in
                guard let self = self else { return }
                self.reactionsUpdated(message)
            })
            .disposed(by: self.conversationDisposeBag)
    }

    func configureContextMenu(content: MessageContentVM, container: MessageContainerModel, frame: CGRect, mode: ContextMenuMode) {
        self.contextMenuModel.messageFrame = frame
        self.contextMenuModel.configure(content: content, container: container, mode: mode, avatarFactory: makeAvatarFactory())
    }

    func configureFeedMenu(container: MessageContainerModel, subject: ContextMenuSubject, frame: CGRect, mode: ContextMenuMode) {
        self.contextMenuModel.messageFrame = frame
        self.contextMenuModel.configure(content: container.messageContent, container: container, mode: mode,
                                        avatarFactory: makeAvatarFactory(), subject: subject)
    }

    func subscribeMessageUpdates(conversation: ConversationModel) {
        conversation.messagesUpdated
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] messages in
                guard let self = self else { return }
                self.messagesUpdated(messages)
            })
            .disposed(by: self.conversationDisposeBag)
    }

    func subscribeForNewMessages(conversation: ConversationModel, snapshot: [MessageModel]) {
        let snapshotMessages = LoadedMessages(messages: snapshot, fromHistory: true, reset: snapshot.isEmpty)
        conversation.newMessages.share()
            .map { (messages: $0, isSnapshot: false) }
            .startWith((messages: snapshotMessages, isSnapshot: true))
            .observe(on: MainScheduler.instance)
            .subscribe { [weak self] batch in
                guard let self = self else { return }
                let messages = batch.messages
                if batch.isSnapshot {
                    self.loading = false
                }
                if messages.reset {
                    self.messagesModels = [MessageContainerModel]()
                    return
                }
                let insertionCount: Int = self.insert(messages: messages.messages,
                                                      fromHistory: messages.fromHistory)
                if insertionCount == 0 {
                    return
                }
                self.computeSequencing()
                self.updateNumberOfNewMessages()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                    guard let self = self else {return }
                    if !batch.isSnapshot {
                        self.loading = false
                    }
                    // check if we have reply target to scroll to.
                    if let tempTarget = self.temporaryReplyTarget,
                       self.getMessage(messageId: tempTarget) != nil {
                        self.temporaryReplyTarget = nil
                        self.revealReplyTarget(messageId: tempTarget)
                    }
                }
            } onError: { _ in

            }
            .disposed(by: self.conversationDisposeBag)
    }

    func messagesUpdated(_ messages: [MessageModel]) {
        assert(Thread.isMainThread)
        var groupingChanged = false
        for message in messages {
            guard let container = self.getMessage(messageId: message.id) else { continue }
            groupingChanged = groupingChanged || MessageGrouping.changesGrouping(from: container.message, to: message)
            container.messageUpdated(message)
            self.updateLastRead(message: container)
            self.updateLastDelivered(message: container)
        }
        if groupingChanged {
            self.computeSequencing()
        }
    }

    func reactionsUpdated(_ message: MessageModel) {
        reactionActions.reactionsUpdated(message)
        guard let container = self.getMessage(messageId: message.id) else { return }
        let groupingChanged = MessageGrouping.changesGrouping(from: container.message, to: message)
        container.reactionsUpdated(message)
        if groupingChanged {
            self.computeSequencing()
        }
    }

    func scrolledToTargetReply() {
        guard let messageId = self.scrollToReplyTarget else { return }
        let message = self.getMessage(messageId: messageId)
        self.scrollToReplyTarget = nil
        if let message = message {
            message.startTargetReplyAnimation()
        }
    }

    private func updateCoordinatesList() {
        var coordinates = [LocationSharingAnnotation]()
        if let myContactsLocation = self.myContactsLocation {
            coordinates.append(LocationSharingAnnotation(coordinate: myContactsLocation, avatar: self.contactAvatar))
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

    private func insert(messages: [MessageModel], fromHistory: Bool) -> Int {
        assert(Thread.isMainThread)
        guard let localJamiId = self.accountService.getAccount(fromAccountId: self.conversation.accountId)?.jamiId else {
            return 0
        }

        // Filter out messages that already exist in messagesModels to avoid duplicates
        let newMessages = messages.filter { newMessage in
            !self.messagesModels.contains(where: { messageModel in
                messageModel.message.id == newMessage.id
            })
        }

        let newContainers = newMessages.map { newMessage -> MessageContainerModel in

            let isHistory = newMessage.isReply() && newMessage.reply != self.threadRootId
            let container = MessageContainerModel(
                message: newMessage,
                contextMenuState: self.contextStateSubject,
                isHistory: isHistory,
                localJamiId: localJamiId,
                preferencesColor: self.conversation.preferences.getColor()
            )
            container.messageContent.actionHandler = self.actionHandler
            container.messageContent.permissions = self.permissions
            container.messageContent.isConversationEnded = self.isConversationEnded
            container.collabDocViewModel?.follow(accountId: self.conversation.accountId,
                                                 conversationId: self.conversation.id,
                                                 service: self.injectionBag.collaborationService)

            self.subscribeMessage(container: container)
            self.updateLastRead(message: container)
            self.updateLastDelivered(message: container)

            if newMessage.isReply() {
                self.receiveReply(newMessage: container, fromHistory: fromHistory, batch: messages)
            }

            return container
        }

        newMessages.forEach { self.targetReplyReceived(target: $0) }

        if fromHistory {
            self.messagesModels.append(contentsOf: newContainers)
        } else {
            self.messagesModels.insert(contentsOf: newContainers, at: 0)
        }

        updateLastMessageIfNeeded(fromHistory: fromHistory,
                                  newContainers: newContainers)

        return newContainers.count
    }

    private func updateLastMessageIfNeeded(fromHistory: Bool, newContainers: [MessageContainerModel]) {
        /*
         Update the last message details if necessary. We do not need to update
         the last message if we are loading older messages, unless it is the
         initial loading of the conversation.

         Since `newContainers` was just added, we should check if `messagesModels`
         contains messages other than those in `newContainers`.
         If so, simply return.
         */
        guard !(self.messagesModels.count > newContainers.count && fromHistory) else {
            return
        }

        /*
         Order is reversed when loading history.
         When we receive a new message, it only contains one message.
         */
        guard let lastMessageContainer = newContainers.first else { return }

        // Reset the subscription for the last message.
        lastMessageDisposeBag = DisposeBag()

        let lastMessage = lastMessageContainer.message
        self.lastMessageDate.accept(lastMessage.receivedDate.conversationTimestamp())

        if !lastMessage.type.isContact {
            if lastMessage.isMessageDeleted() {
                self.lastMessage.accept(L10n.Conversation.lastMessageDeleted)
            } else {
                self.lastMessage.accept(MessageMarkdown.displayText(from: lastMessage.content))
            }
        } else {
            // For contact messages, update when the display name is available.
            lastMessageContainer.contactViewModel.observableContent
                .startWith(lastMessageContainer.contactViewModel.observableContent.value)
                .subscribe { [weak self] content in
                    self?.lastMessage.accept(content)
                }
                .disposed(by: lastMessageDisposeBag)
        }
    }

    func getLastReadIndices() -> [Int]? {
        var lastReadIndices: [Int]?

        let lastReadMessages = self.lastReadMessageForParticipant.values.filter { !$0.isEmpty }
        lastReadIndices = lastReadMessages.compactMap { messageId in
            self.messagesModels.firstIndex { $0.id == messageId }
        }
        return lastReadIndices
    }

    private func areDeliveredIndexesSmallerThanRead(deliveredMessageIndex: Int, lastReadIndices: [Int]?) -> Bool {
        guard let lastReadIndices = lastReadIndices else { return true }
        return lastReadIndices.allSatisfy { deliveredMessageIndex < $0 }
    }

    func updateLastDelivered(message: MessageContainerModel) {
        guard message.message.isDelivered() else { return }
        /*
         Update 'lastDelivered' with this message if no previous 'lastDelivered' exists,
         or if this message precedes the current 'lastDelivered' in the messages list.
         */

        // get indices of last read messages
        let lastReadIndices = getLastReadIndices()

        guard let index = self.messagesModels.firstIndex(where: { $0.id == message.id }) else { return }

        guard let lastDelivered = self.lastDelivered,
              let lastDeliveredIndex = self.messagesModels.firstIndex(where: { $0.id == lastDelivered.id }) else {
            if areDeliveredIndexesSmallerThanRead(deliveredMessageIndex: index, lastReadIndices: lastReadIndices) {
                self.lastDelivered = message
            }
            return
        }

        let newDeliveredIndex = min(index, lastDeliveredIndex)

        // if read message is latest than delivered, remove indicator for read from previous delivered
        if !areDeliveredIndexesSmallerThanRead(deliveredMessageIndex: newDeliveredIndex, lastReadIndices: lastReadIndices) {
            self.lastDelivered = nil
        } else if index < lastDeliveredIndex {
            // otherwise update last delivered message
            self.lastDelivered = message
        }
    }

    func cleanMessages() {
        self.messagesModels = [MessageContainerModel]()
    }

    func updateBlockedStatus(blocked: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.isBlocked = blocked
        }
    }

    private func getMessageIndex(messageId: String) -> Int? {
        return self.messagesModels.firstIndex(where: { $0.id == messageId })
    }

    private func updateLastRead(message: MessageContainerModel, participantId: String) {
        guard !message.message.incoming, message.message.statusForParticipant[participantId] == .displayed,
              let newIndex = self.getMessageIndex(messageId: message.id) else { return }
        /*
         If there is no current last read message for the participant, set this
         message as the last read. Otherwise, check if the new message appears
         later in the messages list than the previous last displayed message
         and update it accordingly.
         */

        guard let currentLastReadMessageId = self.lastReadMessageForParticipant[participantId],
              let currentIndex = self.getMessageIndex(messageId: currentLastReadMessageId) else {
            self.lastReadMessageForParticipant[participantId] = message.id
            self.updateSubscriptionLastRead(messageId: message.id)
            self.removeDeliveredStatusIfNeed()
            return
        }

        if newIndex < currentIndex {
            self.lastReadMessageForParticipant[participantId] = message.id
            // remove last read indicator from previous last read message
            self.updateSubscriptionLastRead(messageId: currentLastReadMessageId)
            // add last read indicator to new last read message
            self.updateSubscriptionLastRead(messageId: message.id)
        }

        self.removeDeliveredStatusIfNeed()
    }

    private func removeDeliveredStatusIfNeed() {
        // check if delivered status should be removed
        guard let lastDelivered = self.lastDelivered,
              let lastDeliveredIndex = self.getMessageIndex(messageId: lastDelivered.id)  else { return }
        let lastReadIndices = getLastReadIndices()
        if !self.areDeliveredIndexesSmallerThanRead(deliveredMessageIndex: lastDeliveredIndex, lastReadIndices: lastReadIndices) {
            self.lastDelivered = nil
        }
    }

    private func updateLastRead(message: MessageContainerModel) {
        for status in message.message.statusForParticipant {
            updateLastRead(message: message, participantId: status.key)
        }
    }

    // swiftlint:disable cyclomatic_complexity
    private func subscribeMessage(container: MessageContainerModel) {
        container.messageInfoState.subscribe { [weak self, weak container] state in
            guard let self = self, let container = container, let state = state as? MessageInfo else { return }
            switch state {
            case .updateRead(let messageId, let message):
                self.getLastRead(message: message, messageId: messageId)
            case .updateDisplayname(let jamiId, let message):
                self.getName(jamiId: jamiId, message: message, messageId: container.id)
            case .openThread(let messageId):
                self.contextStateSubject.onNext(ContextMenu.openThread(rootId: messageId, focusMessageId: nil))
            }
        } onError: { _ in
        }
        .disposed(by: container.disposeBag)
        container.messageTransferState.subscribe { [weak self] state in
            guard let self = self, let state = state as? TransferState else { return }
            switch state {
            case .accept(let viewModel):
                _ = self.transferHelper.acceptTransfer(conversation: self.conversation, message: viewModel.message)
            case .cancel(let viewModel):
                _ = self.transferHelper.cancelTransfer(conversation: self.conversation, message: viewModel.message)
            case .getProgress(let viewModel):
                if let progress = self.transferHelper.getTransferProgress(conversation: self.conversation, message: viewModel.message) {
                    viewModel.updateProgress(progress: CGFloat(progress))
                }
            case .getSize(let viewModel):
                if let size = self.transferHelper.getTransferSize(conversation: self.conversation, message: viewModel.message) {
                    viewModel.updateFileSize(size: size)
                }
            case .getURL(let viewModel):
                if viewModel.url != nil { return }
                let url = self.transferHelper.getFileURL(conversation: self.conversation, message: viewModel.message)
                viewModel.updateFileURL(url: url)
            case .getPlayer(let viewModel):
                if viewModel.player != nil { return }
                viewModel.updatePlayer(player: self.transferHelper.getPlayer(conversation: self.conversation, message: viewModel.message))
            }
        } onError: { _ in
        }
        .disposed(by: container.disposeBag)
        container.listenerForInfoStateAdded()
    }
    // swiftlint:enable cyclomatic_complexity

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

    private func subscribeMessagesActions() {
        self.contextMenuState
            .subscribe(onNext: { [weak self] (state) in
                guard let self = self, let state = state as? ContextMenu else { return }
                switch state {
                case .reply(message: let message):
                    self.configureReply(message: message)
                case .delete(message: let message):
                    self.deleteMessage(message: message)
                case .edit(message: let message):
                    self.configureEdit(message: message)
                case .scrollToReplyTarget(messageId: let messageId):
                    self.scrollToTargetReply(messageId: messageId)
                default:
                    break
                }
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

                var typerName = status.from

                if let nameObservable = self.names[status.from] {
                    typerName = nameObservable.value
                }

                if status.status == 1 {
                    self.currentlyTypingUsers.insert(typerName)
                } else {
                    self.currentlyTypingUsers.remove(typerName)
                }

                self.updateTypingIndicatorText()
            })
            .disposed(by: disposeBag)
    }

    private func updateTypingIndicatorText() {
        let users = Array(currentlyTypingUsers)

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

    func configureReply(message: MessageContentVM) {
        self.messagePanel.configureReplyTo(message: message, quote: makeQuote(for: message))
        let name = self.messagePanel.inReplyTo
        UIAccessibility.post(notification: .announcement, argument: name.isEmpty ? L10n.Conversation.inReplyTo : L10n.Conversation.inReplyTo + " " + name)
    }

    func scrollToTargetReply(messageId: String) {
        /*
         If the required message is already loaded, simply scroll to it;
         otherwise, load conversation until the required message.
         */
        if self.getMessage(messageId: messageId) != nil {
            self.revealReplyTarget(messageId: messageId)
        } else if let from = self.messagesModels.last?.id {
            self.temporaryReplyTarget = messageId
            self.conversationService.loadMessagesUntil(messageId: messageId, conversationId: self.conversation.id, accountId: self.conversation.accountId, from: from)
            self.loading = true
        }
    }

    private func revealReplyTarget(messageId: String) {
        if self.threadRootId == nil, self.isThreadedView, let rootId = self.threads.rootId(of: messageId) {
            self.contextStateSubject.onNext(ContextMenu.openThread(rootId: rootId, focusMessageId: messageId))
        } else {
            self.scrollToReplyTarget = messageId
        }
    }

    func configureEdit(message: MessageContentVM) {
        self.messagePanel.configureEdit(message: message, quote: makeQuote(for: message))
    }

    private func makeQuote(for message: MessageContentVM) -> MessageReplyTargetVM {
        let localJamiId = self.accountService.getAccount(fromAccountId: self.conversation.accountId)?.jamiId ?? ""
        let quote = MessageReplyTargetVM(contextMenuState: self.contextStateSubject, localJamiId: localJamiId, isIncoming: message.isIncoming)
        quote.target = message
        return quote
    }

    func deleteMessage(message: MessageContentVM) {
        guard let container = self.getMessage(messageId: message.message.id),
              container.message.type == .text || container.message.type == .fileTransfer else { return }
        let messageId = container.message.id
        let conversationId = self.conversation.id
        let accountId = self.conversation.accountId
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.conversationService.editSwarmMessage(conversationId: conversationId, accountId: accountId,
                                                       message: "", parentId: messageId)
        }
    }

    // MARK: last read message

    private func updateLastDisplayed() {
        for participant in self.conversation.getParticipants() {
            self.lastReadMessageForParticipant[participant.jamiId] = participant.lastDisplayed
        }
    }

    private func allLoaded() -> Bool {
        guard let firstMessage = self.messagesModels.last else { return false }
        return firstMessage.message.parentId.isEmpty && firstMessage.message.parents.isEmpty
    }

    func loadMore() {
        if self.loading || allLoaded() {
            return
        }
        if let rootId = self.threadRootId {
            guard self.getMessage(messageId: rootId) == nil, let from = self.messagesModels.last?.id else { return }
            self.conversationService.loadMessagesUntil(messageId: rootId,
                                                       conversationId: self.conversation.id,
                                                       accountId: self.conversation.accountId,
                                                       from: from)
            self.loading = true
            return
        }
        if let messageId = self.messagesModels.last?.id {
            self.conversationService
                .loadConversationMessages(conversationId: self.conversation.id,
                                          accountId: self.conversation.accountId,
                                          from: messageId)
            self.loading = true
        }
    }

    func scrollToTheBottom() {
        self.scrollToId = self.listedMessages.first?.message.id
    }

    private func updateNumberOfNewMessages() {
        guard let lastSeenMessage = self.lastMessageBeforeScroll else { return }
        if let index = self.listedMessages.firstIndex(where: { messageModel in
            messageModel.id == lastSeenMessage
        }), index != self.numberOfNewMessages {
            withAnimation { [weak self] in
                guard let self = self else { return }
                self.numberOfNewMessages = index
            }
        }
    }

    // MARK: sequencing

    private func computeSequencing() {
        assert(Thread.isMainThread)
        let isGroupConversation = shouldDisplayContactInfoForConversation()
        let groupings = MessageGrouping.groupings(newestFirst: self.listedMessages.map { $0.message },
                                                  isGroupConversation: isGroupConversation)
        for (model, grouping) in zip(self.listedMessages, groupings) {
            model.startsNewDay = grouping.startsNewDay
            model.sequencing = grouping.sequencing
            model.bubbleSequencing = grouping.bubbleSequencing
            model.endsEmojiRun = grouping.endsEmojiRun
            model.shouldDisplayName = grouping.displaysName
            model.shouldDisplayAvatar = grouping.displaysAvatar
            model.shouldDisplayContactInfoForConversation = isGroupConversation
        }
    }

    private func shouldDisplayContactInfoForConversation() -> Bool {
        // do not show names for one to one conversation
        return self.conversation.getParticipants().count > 1
    }

    // MARK: participant information

    private func updateName(name: String, jamiId: String) {
        if let nameObservable = self.names[jamiId], nameObservable.value != name {
            nameObservable.accept(name)
        }
    }

    private func updateAvatar(imageData: Data?, jamiId: String) {
        if let avatarObservable = avatars[jamiId] {
            avatarObservable.accept(imageData)
        }
    }

    private func nameLookup(id: String) {
        self.nameService.usernameLookupStatus
            .filter({ lookupNameResponse in
                return lookupNameResponse.requestedName != nil &&
                    lookupNameResponse.requestedName == id
            })
            .asObservable()
            .take(1)
            .subscribe(onNext: { [weak self] lookupNameResponse in
                guard let self = self else { return }
                // Update name
                if let name = lookupNameResponse.name, !name.isEmpty {
                    self.updateName(name: name, jamiId: id)
                } else {
                    self.updateName(name: id, jamiId: id)
                }
            })
            .disposed(by: self.disposeBag)
        self.nameService.lookupAddress(withAccount: self.conversation.accountId, nameserver: "", address: id)
    }

    private func getInformationForContact(id: String) {
        DispatchQueue.global(qos: .background).async {[weak self] in
            guard let self = self else { return }
            guard let account = self.accountService.getAccount(fromAccountId: self.conversation.accountId) else { return }
            let schema: URIType = account.type == .sip ? .sip : .ring
            guard let contactURI = JamiURI(schema: schema, infoHash: id).uriString else { return }
            self.profileService
                .getProfile(uri: contactURI,
                            accountId: account.id)
                .observe(on: MainScheduler.instance)
                .subscribe(onNext: { [weak self] profile in
                    guard let self = self else { return }
                    self.updateAvatar(imageData: profile.photo?.toImageData(), jamiId: id)
                    let profileName = (profile.alias ?? "").simplified()
                    if !profileName.isEmpty {
                        self.updateName(name: profileName, jamiId: id)
                    } else if self.names[id]?.value.isEmpty ?? true {
                        self.updateName(name: id, jamiId: id)
                        self.nameLookup(id: id)
                    }
                })
                .disposed(by: self.disposeBag)
        }
    }

    private func getName(jamiId: String, message: NameObserver, messageId: String) {
        let account = accountService.getAccount(fromAccountId: conversation.accountId)
        // Legacy outgoing messages have no author ID; share the local account's relay.
        let jamiId = jamiId.isEmpty ? (account?.jamiId ?? jamiId) : jamiId
        let isOwnAccount = account?.jamiId == jamiId
        let (relay, inserted) = names.getOrInsert(key: jamiId) {
            if isOwnAccount, let account = account {
                let bestName = accountProfileName.isEmpty ? resolveAccountName(from: account) : accountProfileName
                return BehaviorRelay(value: bestName.withYourselfSuffix())
            }
            return BehaviorRelay(value: "")
        }
        message.subscribeToNameObservable(relay)
        if inserted && !isOwnAccount {
            getInformationForContact(id: jamiId)
        }
    }

    private func resolveAccountName(from account: AccountModel) -> String {
        if !account.registeredName.isEmpty {
            return account.registeredName
        }
        if let userNameData = UserDefaults.standard.dictionary(forKey: registeredNamesKey),
           let accountName = userNameData[account.id] as? String,
           !accountName.isEmpty {
            return accountName
        }
        return account.jamiId
    }

    private func getLastRead(message: MessageReadObserver, messageId: String) {
        let (relay, inserted) = lastRead.getOrInsert(key: messageId) {
            BehaviorRelay(value: [String]())
        }
        message.subscribeToReadObservable(relay)
        if inserted {
            updateSubscriptionLastRead(messageId: messageId)
        }
    }

    private func updateSubscriptionLastRead(messageId: String) {
        let participants = self.lastReadMessageForParticipant.filter { _, value in
            return value == messageId
        }

        let ids = participants.map { $0.key }

        let relay = self.lastRead[messageId, default: BehaviorRelay(value: [String]())]
        relay.accept(ids)
    }
}

// MARK: Location sharing
extension MessagesListVM {

    func updateContacLocationSharingImage() {
        if let jamiId = self.conversation.getParticipants().first?.jamiId {
            if let dataRelay = self.avatars[jamiId],
               let data = dataRelay.value,
               let image = data.convertToImage(size: 16) {
                DispatchQueue.main.async { [weak self] in
                    self?.contactAvatar = image
                    self?.updateCoordinatesList()
                }
            }
        }
    }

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

extension MessagesListVM: MediaPreviewConversationActions {
    var replyPanel: MessagePanelVM { messagePanel }
    var replyVoiceRecording: VoiceRecordingVM { voiceRecording }

    func beginReply(toMessage messageId: String) -> Bool {
        guard let message = getMessage(messageId: messageId)?.messageContent else { return false }
        configureReply(message: message)
        return true
    }

    func canReact(toMessage messageId: String) -> Bool {
        getMessage(messageId: messageId)?.messageContent.canReact == true
    }

    func reactions(ofMessage messageId: String) -> ReactionsContainerModel? {
        getMessage(messageId: messageId)?.reactionsModel
    }

    func reactionChoices(forMessage messageId: String) -> ReactionChoices? {
        guard let message = getMessage(messageId: messageId)?.message else { return nil }
        return reactionActions.choices(on: message)
    }

    func react(toMessage messageId: String, with emoji: String) {
        guard let message = getMessage(messageId: messageId)?.message else { return }
        reactionActions.toggle(emoji, on: message)
    }

    func showLatestMessage() {
        scrollToTheBottom()
    }
}
