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

// swiftlint:disable type_body_length
// swiftlint:disable file_length
final class MessageTimelineVM: ObservableObject {
    let contextMenuModel: ContextMenuVM
    let reactionActions: ReactionActions
    @Published private(set) var messagesModels = [MessageContainerModel]() {
        didSet {
            self.refreshListedMessages()
        }
    }
    @Published private(set) var listedMessages = [MessageContainerModel]()
    private(set) var threads = MessageThreads.empty
    private var isThreadedView = false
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
    private var loading = true // to avoid a new loading while previous one still executing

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

    private let cacheLock = NSLock()
    // last read
    // dictionary of participant id and last read message Id
    private var lastReadMessageForParticipant: ThreadSafeDictionary<String, String>
    // dictionary of message id and array of participants for whom the message is last read
    // Track last-read participant IDs per message; view will render providers for these IDs
    private var lastRead: ThreadSafeDictionary<String, BehaviorRelay<[String]>>
    private var lastDelivered: MessageContainerModel? {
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
    private let conversationSource: BehaviorRelay<ConversationModel?>
    private var conversation: ConversationModel! {
        return conversationSource.value
    }

    func load(_ conversation: ConversationModel) {
        self.reset()
        // Reading the loaded messages and subscribing to new ones on the store's
        // queue leaves no gap in which a batch could be missed.
        conversationService.readMessages(of: conversation) { [weak self] snapshot in
            self?.invalidateAndSetupConversationSubscriptions(conversation: conversation, snapshot: snapshot)
        }
        self.updateLastDisplayed()
        let localJamiId = self.accountService.getAccount(fromAccountId: conversation.accountId)?.jamiId
        self.reactionActions.configure(conversation: conversation, localJamiId: localJamiId)
        self.subscribeThreadedView(conversation: conversation)
    }

    init(injectionBag: InjectionBag, transferHelper: TransferHelper, actionHandler: MessageActionHandler,
         conversation: BehaviorRelay<ConversationModel?>) {
        self.injectionBag = injectionBag
        self.transferHelper = transferHelper
        self.actionHandler = actionHandler
        self.conversationSource = conversation
        self.accountService = injectionBag.accountService
        self.profileService = injectionBag.profileService
        self.nameService = injectionBag.nameService
        self.conversationService = injectionBag.conversationsService
        self.lastReadMessageForParticipant = ThreadSafeDictionary(lock: cacheLock)
        self.lastRead = ThreadSafeDictionary(lock: cacheLock)
        self.reactionActions = ReactionActions(conversationService: injectionBag.conversationsService)
        self.contextMenuModel = ContextMenuVM(reactionActions: self.reactionActions)
        self.subscribeReplyTarget()
        self.subscribeMessagesActions()
        self.subscribeTimeChanges()
    }

    /// Clears what the previous conversation left, as when a temporary
    /// conversation becomes a real one.
    private func reset() {
        if !self.messagesModels.isEmpty {
            self.messagesModels = [MessageContainerModel]()
        }
        self.lastReadMessageForParticipant.removeAll()
        self.lastRead.removeAll()
        self.lastDelivered = nil
        self.temporaryReplyTarget = nil
        self.scrollToReplyTarget = nil
        self.lastMessageBeforeScroll = nil
        self.numberOfNewMessages = 0
    }

    private func subscribeThreadedView(conversation: ConversationModel) {
        self.threadedViewDisposeBag = DisposeBag()
        guard conversation.isSwarm() else {
            self.applyThreadedView(false)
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
        guard self.isThreadedView else {
            self.threads = .empty
            self.listedMessages = self.messagesModels
            self.updateThreadSummaries()
            return
        }
        let threads = MessageThreads(newestFirst: self.messagesModels.map { $0.message })
        self.threads = threads
        self.listedMessages = self.messagesModels.filter { !threads.isReplyInThread($0.id) }
        self.updateThreadSummaries()
    }

    private func updateThreadSummaries() {
        for container in self.messagesModels {
            let summary = self.threads.summary(of: container.id)
            if container.stackViewModel.threadSummary != summary {
                container.stackViewModel.threadSummary = summary
            }
        }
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

    func configureContextMenu(content: MessageContentVM, container: MessageContainerModel, frame: CGRect, mode: ContextMenuMode) {
        self.contextMenuModel.messageFrame = frame
        self.contextMenuModel.configure(content: content, container: container, mode: mode, avatarFactory: makeAvatarFactory())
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
                        self.scrollToReplyTarget = tempTarget
                        self.temporaryReplyTarget = nil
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
            self.updateLastRead(message: container)
            self.updateLastDelivered(message: container)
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
            !self.messagesModels.contains(where: { messageModel in
                messageModel.message.id == newMessage.id
            })
        }

        let newContainers = newMessages.map { newMessage -> MessageContainerModel in

            let isHistory = newMessage.isReply()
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

        return newContainers.count
    }

    private func getLastReadIndices() -> [Int]? {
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

    private func updateLastDelivered(message: MessageContainerModel) {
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
                self.contextStateSubject.onNext(ContextMenu.openThread(messageId: messageId))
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

    private func subscribeMessagesActions() {
        self.contextMenuState
            .subscribe(onNext: { [weak self] (state) in
                guard let self = self, let state = state as? ContextMenu else { return }
                switch state {
                case .delete(message: let message):
                    self.deleteMessage(message: message)
                case .scrollToReplyTarget(messageId: let messageId):
                    self.scrollToTargetReply(messageId: messageId)
                default:
                    break
                }
            })
            .disposed(by: self.disposeBag)
    }

    private func scrollToTargetReply(messageId: String) {
        /*
         If the required message is already loaded, simply scroll to it;
         otherwise, load conversation until the required message.
         */
        if self.getMessage(messageId: messageId) != nil {
            self.scrollToReplyTarget = messageId
        } else if let from = self.messagesModels.last?.id {
            self.temporaryReplyTarget = messageId
            self.conversationService.loadMessagesUntil(messageId: messageId, conversationId: self.conversation.id, accountId: self.conversation.accountId, from: from)
            self.loading = true
        }
    }

    func makeQuote(for message: MessageContentVM) -> MessageReplyTargetVM {
        let localJamiId = self.accountService.getAccount(fromAccountId: self.conversation.accountId)?.jamiId ?? ""
        let quote = MessageReplyTargetVM(contextMenuState: self.contextStateSubject, localJamiId: localJamiId, isIncoming: message.isIncoming)
        quote.target = message
        return quote
    }

    private func deleteMessage(message: MessageContentVM) {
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

    private func getName(jamiId: String, message: NameObserver, messageId: String) {
        guard let account = accountService.getAccount(fromAccountId: conversation.accountId) else { return }
        // Legacy outgoing messages have no author ID.
        let jamiId = jamiId.isEmpty ? account.jamiId : jamiId
        let isOwnAccount = jamiId == account.jamiId
        message.subscribeToNameObservable(
            ContactsUtils.bestName(of: jamiId, account: account, profileService: profileService, nameService: nameService)
                .map { isOwnAccount ? $0.withYourselfSuffix() : $0 })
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
// swiftlint:enable type_body_length
