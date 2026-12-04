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

import Foundation
import RxSwift
import RxRelay
import SwiftUI

enum MessageInfo: State {
    case updateDisplayname(jamiId: String, message: NameObserver)
    case openThread(messageId: String)
}

/// How a listed message is drawn: as a bubble, or as a post or a comment in a feed.
enum MessagePresentation: Equatable {
    case bubble
    case feedPost
    case feedComment(postId: String)

    /// A comment's readers are shown under its post, as in the feed.
    var showsReaders: Bool {
        if case .feedComment = self { return false }
        return true
    }
}

/// Which of the conversation's loaded messages a timeline lists.
enum TimelineFilter: Equatable {
    /// Every message.
    case conversation
    /// Every message except replies in a thread, which show as a summary under their root.
    case threadedView
    /// A feed's posts; comments show as a summary under their post.
    case feed
    /// One thread: its root and its replies.
    case thread(rootId: String)

    var summarizesThreads: Bool {
        return self == .threadedView || self == .feed
    }

    func lists(_ message: MessageModel, in threads: MessageThreads) -> Bool {
        switch self {
        case .conversation:
            return true
        case .threadedView:
            return !threads.isReplyInThread(message.id)
        case .feed:
            guard !message.isReply() else { return false }
            switch message.type {
            case .text, .fileTransfer, .call, .collabDocument:
                return true
            case .contact, .merge, .initial, .profile, .vote:
                return false
            }
        case .thread(let rootId):
            return message.id == rootId || threads.rootId(of: message.id) == rootId
        }
    }

    func presentation(for messageId: String, isFeed: Bool) -> MessagePresentation {
        switch self {
        case .feed:
            return .feedPost
        case .thread(let rootId) where isFeed:
            return messageId == rootId ? .feedPost : .feedComment(postId: rootId)
        case .conversation, .threadedView, .thread:
            return .bubble
        }
    }

    /// A conversation's main timeline: a feed always lists its posts only,
    /// whatever the Threaded view setting says.
    static func mainTimeline(types: Observable<ConversationType>, threadedView: Observable<Bool>) -> Observable<TimelineFilter> {
        return Observable.combineLatest(types, threadedView)
            .map { type, threaded -> TimelineFilter in
                if type == .feed { return .feed }
                return threaded ? .threadedView : .conversation
            }
            .distinctUntilChanged()
    }
}

// swiftlint:disable type_body_length
// swiftlint:disable file_length
final class MessageTimelineVM: ObservableObject {
    let contextMenuModel: ContextMenuVM
    private let reactionActions: ReactionActions
    @Published private(set) var messagesModels = [MessageContainerModel]() {
        didSet {
            self.refreshListedMessages()
        }
    }
    @Published private(set) var listedMessages = [MessageContainerModel]()
    @Published private(set) var showsEmptyFeed = false
    private var threads = MessageThreads.empty
    private var filter: TimelineFilter
    private var threadedViewDisposeBag = DisposeBag()
    @Published var scrollToId: String?
    @Published private(set) var scrollToReplyTarget: String? // message id of a reply target that we should scroll
    // A reply target to scroll to once it is loaded; scrollToReplyTarget is set then.
    private var temporaryReplyTarget: String?
    var swarmColor = UIColor.defaultSwarmColor {
        didSet {
            guard oldValue != swarmColor else { return }
            self.messagesModels.forEach { message in
                message.swarmColorUpdated(color: swarmColor)
            }
        }
    }
    var permissions = ConversationPermissions.unrestricted {
        didSet {
            guard oldValue != permissions else { return }
            self.messagesModels.forEach { message in
                message.messageContent.permissions = permissions
            }
        }
    }
    var isConversationEnded = false {
        didSet {
            guard oldValue != isConversationEnded else { return }
            self.messagesModels.forEach { message in
                message.messageContent.isConversationEnded = isConversationEnded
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
    @Published private(set) var numberOfNewMessages: Int = 0
    private var lastMessageBeforeScroll: String?

    private let accountService: AccountsService
    private let profileService: ProfilesService
    private let nameService: NameService
    private let conversationService: ConversationsService
    private let injectionBag: InjectionBag
    private let transferHelper: TransferHelper
    private let actionHandler: MessageActionHandler
    private var avatarFactory: AvatarProviderFactory?

    private let contextStateSubject = PublishSubject<State>()
    lazy var contextMenuState: Observable<State> = {
        return self.contextStateSubject.share()
    }()

    private var conversationDisposeBag = DisposeBag()
    private let disposeBag = DisposeBag()

    private var readReceipts = ReadReceipts.none
    private let conversationSource: BehaviorRelay<ConversationModel?>
    private var conversation: ConversationModel! {
        return conversationSource.value
    }

    func load(_ conversation: ConversationModel) {
        self.reset()
        // Reading the loaded messages and subscribing to new ones on the store's
        // queue leaves no gap in which a batch could be missed.
        let threadRootId = self.threadRootId
        conversationService.readMessages(of: conversation) { [weak self] snapshot in
            self?.invalidateAndSetupConversationSubscriptions(conversation: conversation, snapshot: snapshot)
            // A thread lists messages from its root on, so loading up to the root loads all of it.
            if let rootId = threadRootId, !snapshot.contains(where: { $0.id == rootId }) {
                self?.conversationService.loadMessages(of: conversation, until: rootId)
            }
        }
        let localJamiId = self.accountService.getAccount(fromAccountId: conversation.accountId)?.jamiId
        self.reactionActions.configure(conversation: conversation, localJamiId: localJamiId)
        self.subscribeThreadedView(conversation: conversation)
    }

    init(injectionBag: InjectionBag, transferHelper: TransferHelper, actionHandler: MessageActionHandler,
         conversation: BehaviorRelay<ConversationModel?>, filter: TimelineFilter = .conversation) {
        self.filter = filter
        self.injectionBag = injectionBag
        self.transferHelper = transferHelper
        self.actionHandler = actionHandler
        self.conversationSource = conversation
        self.accountService = injectionBag.accountService
        self.profileService = injectionBag.profileService
        self.nameService = injectionBag.nameService
        self.conversationService = injectionBag.conversationsService
        self.reactionActions = ReactionActions(conversationService: injectionBag.conversationsService)
        self.contextMenuModel = ContextMenuVM(reactionActions: self.reactionActions)
        self.subscribeReplyTarget()
        self.subscribeTimeChanges()
    }

    /// Clears what the previous conversation left, as when a temporary
    /// conversation becomes a real one.
    private func reset() {
        if !self.messagesModels.isEmpty {
            self.messagesModels = [MessageContainerModel]()
        }
        self.readReceipts = .none
        self.threads = .empty
        self.temporaryReplyTarget = nil
        self.scrollToReplyTarget = nil
        self.lastMessageBeforeScroll = nil
        self.numberOfNewMessages = 0
    }

    func presentation(for messageId: String) -> MessagePresentation {
        return self.filter.presentation(for: messageId, isFeed: self.conversation?.type == .feed)
    }

    private var threadRootId: String? {
        if case .thread(let rootId) = self.filter { return rootId }
        return nil
    }

    private func subscribeThreadedView(conversation: ConversationModel) {
        self.threadedViewDisposeBag = DisposeBag()
        if case .thread = self.filter { return }
        guard conversation.isSwarm() else {
            self.apply(.conversation)
            return
        }
        let threadedView = UserDefaults.standard.rx
            .observe(Bool.self, DefaultsKeys.threadedView(accountId: conversation.accountId))
            .map { $0 ?? false }
        TimelineFilter.mainTimeline(types: conversation.infoChanges.map(\.type), threadedView: threadedView)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] filter in
                self?.apply(filter)
            })
            .disposed(by: self.threadedViewDisposeBag)
    }

    private func apply(_ filter: TimelineFilter) {
        guard self.filter != filter else { return }
        self.filter = filter
        self.refreshListedMessages()
        self.computeSequencing()
        // With no listed row, nothing appears to load older messages.
        if self.listedMessages.isEmpty, !self.messagesModels.isEmpty {
            self.loadMore()
        }
    }

    private func subscribeThreads(conversation: ConversationModel) {
        conversation.threads
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] threads in
                guard let self = self else { return }
                self.threads = threads
                guard self.filter != .conversation else { return }
                self.refreshListedMessages()
                self.computeSequencing()
                self.addLateThreadMessages(of: conversation)
            })
            .disposed(by: self.conversationDisposeBag)
    }

    /// A thread only builds rows for its own messages.
    private func isInThread(_ messageId: String) -> Bool {
        guard let rootId = self.threadRootId else { return true }
        return messageId == rootId || self.threads.rootId(of: messageId) == rootId
    }

    /// Replies loaded before their root join the thread when it loads: their
    /// rows are built then, from the store's messages.
    private func addLateThreadMessages(of conversation: ConversationModel) {
        guard let rootId = self.threadRootId else { return }
        let shown = Set(self.messagesModels.map(\.id))
        let expected = self.threads.replies(of: rootId) + [rootId]
        guard expected.contains(where: { !shown.contains($0) }) else { return }
        conversationService.readMessages(of: conversation) { [weak self] loaded in
            DispatchQueue.main.async {
                guard let self = self, self.conversation === conversation,
                      let localJamiId = self.accountService.getAccount(fromAccountId: conversation.accountId)?.jamiId else {
                    return
                }
                let thread = loaded.filter { self.isInThread($0.id) }
                var containers = Dictionary(self.messagesModels.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                for message in thread where containers[message.id] == nil {
                    containers[message.id] = self.makeContainer(for: message, localJamiId: localJamiId,
                                                                fromHistory: true, batch: thread)
                }
                self.messagesModels = thread.compactMap { containers[$0.id] }
                self.computeSequencing()
            }
        }
    }

    private func refreshListedMessages() {
        let threads = self.threads
        let filter = self.filter
        self.listedMessages = filter == .conversation
            ? self.messagesModels
            : self.messagesModels.filter { filter.lists($0.message, in: threads) }
        self.updateEmptyFeed()
        self.updateThreadSummaries()
        self.placeReadReceipts()
    }

    private func updateEmptyFeed() {
        // A loaded feed always has its creation event, so no messages at all means it is still loading.
        let showsEmptyFeed = self.filter == .feed && self.listedMessages.isEmpty
            && !self.messagesModels.isEmpty && self.conversation.allMessagesLoaded
        if self.showsEmptyFeed != showsEmptyFeed {
            self.showsEmptyFeed = showsEmptyFeed
        }
    }

    private func updateThreadSummaries() {
        if let rootId = self.threadRootId, let root = self.getMessage(messageId: rootId) {
            let dividerText = self.threads.summary(of: rootId).map { self.dividerText(replyCount: $0.replyCount) }
            if root.messageRow.threadDividerText != dividerText {
                root.messageRow.threadDividerText = dividerText
            }
        }
        for container in self.messagesModels {
            let summary = self.filter.summarizesThreads ? self.threads.summary(of: container.id) : nil
            if container.stackViewModel.threadSummary != summary {
                container.stackViewModel.threadSummary = summary
            }
        }
    }

    private func dividerText(replyCount: Int) -> String {
        if self.conversation?.type == .feed {
            return replyCount == 1 ? L10n.Feed.oneComment : L10n.Feed.comments(replyCount)
        }
        return replyCount == 1 ? L10n.Conversation.threadOneReply : L10n.Conversation.threadReplies(replyCount)
    }

    func makeAvatarFactory() -> AvatarProviderFactory {
        if let factory = avatarFactory, factory.accountId == conversation.accountId { return factory }
        let factory = AvatarProviderFactory(accountId: conversation.accountId, accountService: accountService,
                                            profileService: profileService, nameService: nameService)
        avatarFactory = factory
        return factory
    }

    private func invalidateAndSetupConversationSubscriptions(conversation: ConversationModel, snapshot: [MessageModel]) {
        self.conversationDisposeBag = DisposeBag()
        // Threads and receipts first, so the first messages are shown with them.
        self.subscribeThreads(conversation: conversation)
        self.subscribeReadReceipts(conversation: conversation)
        self.subscribeForNewMessages(conversation: conversation, snapshot: snapshot)
        self.subscribeMessageUpdates(conversation: conversation)
        self.subscribeReactions(conversation: conversation)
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

    private func receiveReply(newMessage: MessageContainerModel, fromHistory: Bool, batch: [MessageModel]) {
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

    private func loadReplyTarget(newMessage: MessageContainerModel) {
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

    private func targetReplyReceived(target: MessageModel) {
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

    private func subscribeReplyTarget() {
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

    private func subscribeReactions(conversation: ConversationModel) {
        conversation.reactionsUpdated
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] message in
                guard let self = self else { return }
                self.reactionsUpdated(message)
            })
            .disposed(by: self.conversationDisposeBag)
    }

    func configureContextMenu(container: MessageContainerModel, frame: CGRect, mode: ContextMenuMode) {
        self.contextMenuModel.messageFrame = frame
        self.contextMenuModel.configure(container: container, mode: mode,
                                        avatarFactory: makeAvatarFactory(), presentation: presentation(for: container.id))
    }

    private func subscribeMessageUpdates(conversation: ConversationModel) {
        conversation.messagesUpdated
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] messages in
                guard let self = self else { return }
                self.messagesUpdated(messages)
            })
            .disposed(by: self.conversationDisposeBag)
    }

    private func subscribeForNewMessages(conversation: ConversationModel, snapshot: [MessageModel]) {
        let snapshotMessages = LoadedMessages(messages: snapshot, fromHistory: true, reset: snapshot.isEmpty)
        conversation.newMessages.share()
            .map { (messages: $0, isSnapshot: false) }
            .startWith((messages: snapshotMessages, isSnapshot: true))
            .observe(on: MainScheduler.instance)
            .subscribe { [weak self] batch in
                guard let self = self else { return }
                let messages = batch.messages
                if messages.reset {
                    self.messagesModels = [MessageContainerModel]()
                    return
                }
                let listedCount = self.listedMessages.count
                let insertionCount: Int = self.insert(messages: messages.messages,
                                                      fromHistory: messages.fromHistory)
                if insertionCount == 0 {
                    return
                }
                // Older messages load when the oldest listed row appears, so a page
                // that lists nothing has to ask for the next one itself.
                if messages.fromHistory, self.listedMessages.count == listedCount {
                    self.loadMore()
                }
                self.computeSequencing()
                self.updateNumberOfNewMessages()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                    guard let self = self else {return }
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

    private func messagesUpdated(_ messages: [MessageModel]) {
        assert(Thread.isMainThread)
        var groupingChanged = false
        for message in messages {
            guard let container = self.getMessage(messageId: message.id) else { continue }
            groupingChanged = groupingChanged || MessageGrouping.changesGrouping(from: container.message, to: message)
            container.messageUpdated(message)
        }
        if groupingChanged {
            self.computeSequencing()
        }
    }

    private func reactionsUpdated(_ message: MessageModel) {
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

    private func insert(messages: [MessageModel], fromHistory: Bool) -> Int {
        assert(Thread.isMainThread)
        guard let localJamiId = self.accountService.getAccount(fromAccountId: self.conversation.accountId)?.jamiId else {
            return 0
        }

        // Filter out messages that already exist in messagesModels to avoid duplicates
        let newMessages = messages.filter { newMessage in
            self.isInThread(newMessage.id) &&
                !self.messagesModels.contains(where: { messageModel in
                    messageModel.message.id == newMessage.id
                })
        }

        let newContainers = newMessages.map { newMessage in
            self.makeContainer(for: newMessage, localJamiId: localJamiId, fromHistory: fromHistory, batch: messages)
        }

        newMessages.forEach { self.targetReplyReceived(target: $0) }

        if fromHistory {
            self.messagesModels.append(contentsOf: newContainers)
        } else {
            self.messagesModels.insert(contentsOf: newContainers, at: 0)
        }

        return newContainers.count
    }

    // swiftlint:disable cyclomatic_complexity
    private func subscribeMessage(container: MessageContainerModel) {
        container.messageInfoState.subscribe { [weak self, weak container] state in
            guard let self = self, let container = container, let state = state as? MessageInfo else { return }
            switch state {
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

    private func makeContainer(for message: MessageModel, localJamiId: String, fromHistory: Bool,
                               batch: [MessageModel]) -> MessageContainerModel {
        // In a thread, a direct reply to the root does not quote it: the root is shown above.
        let isHistory = message.isReply() && message.reply != self.threadRootId
        let container = MessageContainerModel(
            message: message,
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
        if message.isReply() {
            self.receiveReply(newMessage: container, fromHistory: fromHistory, batch: batch)
        }
        return container
    }

    func scrollToTargetReply(messageId: String) {
        /*
         If the required message is already loaded, simply scroll to it;
         otherwise, load conversation until the required message.
         */
        if self.getMessage(messageId: messageId) != nil {
            self.revealReplyTarget(messageId: messageId)
        } else if !self.messagesModels.isEmpty {
            self.temporaryReplyTarget = messageId
            self.conversationService.loadMessages(of: self.conversation, until: messageId)
        }
    }

    /// Scrolls to the message once it is listed, as when a thread opens on one of its replies.
    func focus(on messageId: String) {
        self.temporaryReplyTarget = messageId
    }

    /// In the threaded view, a reply in a thread is shown in its thread instead.
    private func revealReplyTarget(messageId: String) {
        if self.filter.summarizesThreads, let rootId = self.threads.rootId(of: messageId) {
            self.contextStateSubject.onNext(ContextMenu.openThread(rootId: rootId, focusMessageId: messageId))
        } else {
            self.scrollToReplyTarget = messageId
        }
    }

    func makeQuote(for message: MessageContentVM) -> MessageReplyTargetVM {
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

    func loadMore() {
        guard self.threadRootId == nil, !self.conversation.isLoadingOlderMessages, !self.conversation.allMessagesLoaded else { return }
        self.conversationService.loadOlderMessages(of: self.conversation)
    }

    func reactionChoices(forMessage messageId: String) -> ReactionChoices? {
        guard let message = getMessage(messageId: messageId)?.message else { return nil }
        return reactionActions.choices(on: message)
    }

    func react(toMessage messageId: String, with emoji: String) {
        guard let message = getMessage(messageId: messageId)?.message else { return }
        reactionActions.toggle(emoji, on: message)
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
        // In a thread, the replies divider under the root ends its group.
        let dividedRoot = self.threadRootId.flatMap { self.threads.summary(of: $0) == nil ? nil : $0 }
        // In the threaded view, a root's replies summary sits under its bubble.
        let summarizedRoots = self.filter.summarizesThreads
            ? Set(self.listedMessages.map(\.id).filter { self.threads.summary(of: $0) != nil })
            : []
        let groupings = MessageGrouping.groupings(newestFirst: self.listedMessages.map { $0.message },
                                                  isGroupConversation: isGroupConversation,
                                                  endingGroups: Set(dividedRoot.map { [$0] } ?? []),
                                                  endingBubbleGroups: summarizedRoots)
        for (model, grouping) in zip(self.listedMessages, groupings) {
            model.startsNewDay = grouping.startsNewDay
            model.sequencing = grouping.sequencing
            model.bubbleSequencing = grouping.bubbleSequencing
            model.endsEmojiRun = grouping.endsEmojiRun
            model.shouldDisplayName = presentation(for: model.id) != .bubble || grouping.displaysName
            model.shouldDisplayAvatar = grouping.displaysAvatar
            model.shouldDisplayContactInfoForConversation = isGroupConversation
        }
    }

    private func shouldDisplayContactInfoForConversation() -> Bool {
        // do not show names for one to one conversation
        return self.conversation.getParticipants().count > 1
    }

    // MARK: participant information

    private func getName(jamiId: String, message: NameObserver, messageId: String) {
        guard let account = accountService.getAccount(fromAccountId: conversation.accountId) else { return }
        // Legacy outgoing messages have no author ID.
        let jamiId = jamiId.isEmpty ? account.jamiId : jamiId
        let isOwnAccount = jamiId == account.jamiId
        message.subscribeToNameObservable(
            ContactsUtils.bestName(of: jamiId, account: account, profileService: profileService, nameService: nameService)
                .map { isOwnAccount ? $0.withYourselfSuffix() : $0 })
    }

    // MARK: read receipts

    private func subscribeReadReceipts(conversation: ConversationModel) {
        conversation.readReceipts
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] receipts in
                self?.show(receipts)
            })
            .disposed(by: self.conversationDisposeBag)
    }

    private func show(_ receipts: ReadReceipts) {
        self.readReceipts = receipts
        self.placeReadReceipts()
    }

    /// Shows each member under the newest listed message at or before the one
    /// they have read, and the delivered mark when its message is listed.
    private func placeReadReceipts() {
        let listedIds = Set(self.listedMessages.map(\.id))
        let readers = Self.readers(of: self.readReceipts.readPositions,
                                   loadedNewestFirst: self.messagesModels.map(\.id),
                                   listed: listedIds.filter { self.presentation(for: $0).showsReaders })
        let delivered = self.readReceipts.lastDelivered.flatMap { listedIds.contains($0) ? $0 : nil }
        for container in self.messagesModels {
            let readIds = readers[container.id]
            if container.messageRow.readIds != readIds {
                container.messageRow.readIds = readIds
            }
            let isDelivered = container.id == delivered
            if container.messageRow.showReciveIndicator != isDelivered {
                container.displayLastSent(state: isDelivered)
            }
        }
    }

    /// Places each member under the newest listed message at or before their
    /// read position. A position whose message is not loaded is not shown.
    static func readers(of positions: [String: String], loadedNewestFirst: [String],
                        listed: Set<String>) -> [String: [String]] {
        let indices = Dictionary(loadedNewestFirst.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        var readers = [String: [String]]()
        for jamiId in positions.keys.sorted() {
            guard let position = positions[jamiId], let start = indices[position],
                  let shown = loadedNewestFirst[start...].first(where: { listed.contains($0) }) else { continue }
            readers[shown, default: []].append(jamiId)
        }
        return readers
    }
}
// swiftlint:enable type_body_length
