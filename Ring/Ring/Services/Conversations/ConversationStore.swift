/*
 * Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

import Foundation
import RxSwift
import RxRelay

struct TypingStatus {
    let from: String
    let status: Int
    let conversationId: String
}

private final class ConversationRecord {
    let conversation: ConversationModel
    let streams: ConversationStreams
    var messages = [MessageModel]() {
        didSet {
            self.updateAllMessagesLoaded()
        }
    }
    private var threads = MessageThreads.empty
    private var readPositions = [String: String]() {
        didSet {
            guard oldValue != readPositions else { return }
            self.updateReadReceipts()
        }
    }
    var lastMessage: MessageModel?
    private(set) var unreadGeneration = 0
    private(set) var lastReadMarkedAsRead: String?

    init(id: String, accountId: String, info: ConversationInfo) {
        let streams = ConversationStreams(info: info)
        self.streams = streams
        self.conversation = ConversationModel(id: id, accountId: accountId, streams: streams)
        self.readMembers(of: info)
    }

    func addToThreads(_ newMessages: [MessageModel]) {
        var changed = false
        for message in newMessages {
            changed = self.threads.add(message) || changed
        }
        if changed {
            self.streams.threads.accept(self.threads)
        }
    }

    func setInfo(_ info: ConversationInfo) {
        self.streams.info.accept(info)
        self.readMembers(of: info)
    }

    // MARK: read receipts

    private func readMembers(of info: ConversationInfo) {
        for participant in info.participants where !participant.isLocal {
            self.setReadPosition(participant.lastDisplayed, for: participant.jamiId)
        }
    }

    /// The daemon reports every loaded message up to a new read position, in no
    /// order, so a position only moves to a newer message. A position whose
    /// message is not loaded gives way to any loaded one.
    private func setReadPosition(_ messageId: String, for jamiId: String) {
        guard !messageId.isEmpty, !jamiId.isEmpty else { return }
        if let current = self.readPositions[jamiId] {
            if current == messageId { return }
            if let currentAge = self.age(of: current),
               self.age(of: messageId).map({ currentAge < $0 }) ?? true {
                return
            }
        }
        self.readPositions[jamiId] = messageId
    }

    /// The daemon reports a read position for messages it had not loaded only
    /// in their statuses, when they are loaded.
    func readStatuses(of newMessages: [MessageModel]) {
        var newest = [String: (messageId: String, age: Int)]()
        for message in newMessages {
            guard let age = self.age(of: message.id) else { continue }
            for (jamiId, status) in message.statusForParticipant where status == .displayed {
                if newest[jamiId].map({ age < $0.age }) ?? true {
                    newest[jamiId] = (message.id, age)
                }
            }
        }
        newest.forEach { self.setReadPosition($0.value.messageId, for: $0.key) }
    }

    /// How many loaded messages are newer than this one.
    private func age(of messageId: String) -> Int? {
        guard let index = self.messages.firstIndex(where: { $0.id == messageId }) else { return nil }
        // Swarm messages are kept newest first, others oldest first.
        return self.conversation.isSwarm() ? index : self.messages.count - 1 - index
    }

    func updateReadReceipts() {
        let receipts = ReadReceipts(readPositions: self.readPositions, lastDelivered: self.lastDeliveredMessage())
        if self.streams.readReceipts.value != receipts {
            self.streams.readReceipts.accept(receipts)
        }
    }

    private func lastDeliveredMessage() -> String? {
        let newestFirst = self.conversation.isSwarm() ? AnySequence(self.messages) : AnySequence(self.messages.reversed())
        guard let delivered = newestFirst.first(where: { $0.isDelivered() }),
              let deliveredAge = self.age(of: delivered.id) else { return nil }
        let readAges = self.readPositions.values.compactMap { self.age(of: $0) }
        return readAges.allSatisfy { deliveredAge < $0 } ? delivered.id : nil
    }

    func appendNonSwarm(messages newMessages: [MessageModel]) {
        self.messages.append(contentsOf: newMessages)
        self.readStatuses(of: newMessages)
        self.updateReadReceipts()
        let newestFirst = Array(newMessages.reversed())
        self.streams.newMessages.accept(LoadedMessages(messages: newestFirst, fromHistory: false))
        self.updateNonSwarmUnreadCount()
    }

    func reconcile(with stored: StoredSipConversation) {
        let knownIds = Set(self.messages.map { $0.id })
        let missing = stored.messages
            .filter { !knownIds.contains($0.id) }
            .sorted { $0.receivedDate < $1.receivedDate }
        if let oldestMissing = missing.first {
            let newestKnown = self.messages.map { $0.receivedDate }.max()
            if newestKnown.map({ $0 <= oldestMissing.receivedDate }) ?? true {
                self.appendNonSwarm(messages: missing)
            } else {
                self.messages = (self.messages + missing).sorted { $0.receivedDate < $1.receivedDate }
                self.readStatuses(of: missing)
                self.updateReadReceipts()
                self.streams.newMessages.accept(LoadedMessages(messages: [MessageModel](), fromHistory: false,
                                                               reset: true))
                self.streams.newMessages.accept(LoadedMessages(messages: Array(self.messages.reversed()),
                                                               fromHistory: true))
                self.updateNonSwarmUnreadCount()
            }
        }
        if let storedLast = stored.lastMessage,
           self.lastMessage.map({ $0.receivedDate < storedLast.receivedDate }) ?? true {
            self.lastMessage = storedLast
        }
    }

    private func updateNonSwarmUnreadCount() {
        guard !self.conversation.isSwarm() else { return }
        let unread = self.messages.filter({ $0.status != .displayed && $0.type == .text && $0.incoming }).count
        self.streams.unreadMessages.accept(unread)
    }

    /// History requests not answered yet, by the daemon's request id.
    private var pendingHistoryRequests = Set<Int>() {
        didSet {
            guard oldValue.isEmpty != pendingHistoryRequests.isEmpty else { return }
            self.streams.loadingOlderMessages.accept(isLoadingOlderMessages)
        }
    }

    var isLoadingOlderMessages: Bool {
        return !pendingHistoryRequests.isEmpty
    }

    /// The daemon answers with request id 0 when it does not send the request.
    func historyRequested(_ requestId: Int) {
        guard requestId != 0 else { return }
        self.pendingHistoryRequests.insert(requestId)
    }

    func historyAnswered(_ requestId: Int) -> Bool {
        return self.pendingHistoryRequests.remove(requestId) != nil
    }

    func clearMessages() {
        self.messages = [MessageModel]()
        self.pendingHistoryRequests.removeAll()
        self.updateReadReceipts()
        self.threads = .empty
        self.streams.threads.accept(.empty)
        self.streams.newMessages.accept(LoadedMessages(messages: [MessageModel](), fromHistory: false,
                                                       reset: true))
        self.lastMessage = nil
        self.streams.unreadMessages.accept(0)
    }

    func setAllMessagesAsRead() {
        var updated = [MessageModel]()
        for index in self.messages.indices where self.messages[index].status != .displayed &&
            self.messages[index].incoming && self.messages[index].type == .text {
            updated.append(self.updateMessage(at: index, { $0.status = .displayed }))
        }
        if !updated.isEmpty {
            self.streams.messagesUpdated.onNext(updated)
        }
        self.unreadGeneration += 1
        self.lastReadMarkedAsRead = self.conversation.getLastReadMessage()
        self.streams.unreadMessages.accept(0)
    }

    func reactionAdded(messageId: String, reaction: [String: String]) {
        guard let message = self.updateMessage(messageId: messageId, {
            $0.reactionAdded(reaction: reaction)
        }) else { return }
        self.streams.reactionsUpdated.onNext(message)
    }

    func reactionRemoved(messageId: String, reactionId: String) {
        guard let message = self.updateMessage(messageId: messageId, {
            $0.reactionRemoved(reactionId: reactionId)
        }) else { return }
        self.streams.reactionsUpdated.onNext(message)
    }

    func messageUpdated(swarmMessage: SwarmMessageWrap, localJamiId: String) {
        guard let message = self.updateMessage(messageId: swarmMessage.id, {
            $0.messageUpdated(message: swarmMessage, localJamiId: localJamiId)
        }) else { return }
        self.readStatuses(of: [message])
        self.updateReadReceipts()
        self.streams.messagesUpdated.onNext([message])
    }

    func messageStatusUpdated(status: MessageStatus, messageId: String, jamiId: String) {
        if status == .displayed {
            self.setReadPosition(messageId, for: jamiId)
        }
        guard let message = self.updateMessage(messageId: messageId, {
            $0.messageStatusUpdated(status: status, jamiId: jamiId)
        }) else { return }
        self.updateReadReceipts()
        self.streams.messagesUpdated.onNext([message])
    }

    func transferStatusUpdated(status: DataTransferStatus, messageId: String, transferId: String) {
        guard let index = self.messages.firstIndex(where: { message in
            (!messageId.isEmpty && message.id == messageId) ||
                (message.type == .fileTransfer && message.daemonId == transferId)
        }) else { return }
        let message = self.updateMessage(at: index, { $0.transferStatus = status })
        self.updateReadReceipts()
        self.streams.messagesUpdated.onNext([message])
    }

    private func updateAllMessagesLoaded() {
        let loaded = self.messages.last.map { $0.parentId.isEmpty && $0.parents.isEmpty } ?? false
        if self.streams.allMessagesLoaded.value != loaded {
            self.streams.allMessagesLoaded.accept(loaded)
        }
    }

    func updateUnreadMessages(count: Int) {
        self.unreadGeneration += 1
        self.streams.unreadMessages.accept(self.streams.unreadMessages.value + count)
    }

    private func updateMessage(messageId: String, _ change: (inout MessageData) -> Void) -> MessageModel? {
        guard let index = self.messages.firstIndex(where: { $0.id == messageId }) else { return nil }
        return self.updateMessage(at: index, change)
    }

    private func updateMessage(at index: Int, _ change: (inout MessageData) -> Void) -> MessageModel {
        let message = self.messages[index].updating(change)
        self.messages[index] = message
        if self.lastMessage?.id == message.id {
            self.lastMessage = message
        }
        return message
    }
}

// swiftlint:disable type_body_length
final class ConversationStore {

    private let records = BehaviorRelay(value: [ConversationRecord]())
    private let loadedAccountId = BehaviorRelay<String?>(value: nil)
    private var loadGeneration = 0
    private let conversationReady = BehaviorRelay(value: "")
    let typingStatus = ReplaySubject<TypingStatus>.create(bufferSize: 1)

    private let adapter: ConversationsAdapter
    private let dbManager: DBManager
    private let queue: DispatchQueue
    private let replyTargets: ReplyTargetRegistry
    private let responseStream: PublishSubject<ServiceEvent>
    private let disposeBag = DisposeBag()
    private let unreadCountQueue = DispatchQueue(label: "com.jami.ConversationStore.unreadCount", qos: .utility)

    init(adapter: ConversationsAdapter,
         dbManager: DBManager,
         queue: DispatchQueue,
         replyTargets: ReplyTargetRegistry,
         responseStream: PublishSubject<ServiceEvent>) {
        self.adapter = adapter
        self.dbManager = dbManager
        self.queue = queue
        self.replyTargets = replyTargets
        self.responseStream = responseStream
    }

    // MARK: lookup

    var conversationsStream: Observable<[ConversationModel]> {
        return records.map { $0.map { $0.conversation } }
    }

    var currentConversations: [ConversationModel] {
        return records.value.map { $0.conversation }
    }

    var loadedAccountIdStream: Observable<String?> {
        return loadedAccountId.asObservable()
    }

    var conversationReadyStream: Observable<String> {
        return conversationReady.asObservable()
    }

    func getConversationForParticipant(jamiId: String, accountId: String) -> ConversationModel? {
        return self.recordForParticipant(jamiId: jamiId, accountId: accountId)?.conversation
    }

    func getConversationForId(conversationId: String, accountId: String) -> ConversationModel? {
        return self.record(id: conversationId, accountId: accountId)?.conversation
    }

    // MARK: loading

    func loadConversations(accountId: String, accountURI: String, isSip: Bool) {
        dispatchPrecondition(condition: .onQueue(queue))
        var currentRecords = [ConversationRecord]()
        let previousRecords = self.records.value
        self.loadGeneration += 1
        let generation = self.loadGeneration
        self.loadedAccountId.accept(nil)
        self.records.accept(currentRecords)
        var conversationToLoad = [String]() // list of swarm conversation we need to load first message
        // get swarms conversations
        if let swarmIds = self.adapter.getSwarmConversations(forAccount: accountId) as? [String] {
            conversationToLoad = swarmIds
            for swarmId in swarmIds {
                self.addSwarm(conversationId: swarmId, accountId: accountId, accountURI: accountURI,
                              to: &currentRecords, reusing: previousRecords)
            }
        }
        guard isSip else {
            self.sortAndUpdate(records: &currentRecords)
            self.loadedAccountId.accept(accountId)
            self.loadLatestMessages(swarmIds: conversationToLoad, accountId: accountId)
            self.scheduleUnreadCounts(for: currentRecords.map { $0.conversation }, accountId: accountId)
            return
        }
        // get conversations from db
        self.dbManager.getSipConversationsObservable(for: accountId)
            .subscribe(on: ConcurrentDispatchQueueScheduler(qos: .background))
            .subscribe(onNext: { [weak self] storedConversations in
                self?.queue.async {
                    guard let self = self, generation == self.loadGeneration else { return }
                    currentRecords.append(contentsOf: storedConversations.map { self.makeSipRecord(from: $0, reusing: previousRecords) })
                    self.sortAndUpdate(records: &currentRecords)
                    self.loadedAccountId.accept(accountId)
                    self.loadLatestMessages(swarmIds: conversationToLoad, accountId: accountId)
                    self.scheduleUnreadCounts(for: currentRecords.map { $0.conversation }, accountId: accountId)
                }
            }, onError: { [weak self] _ in
                self?.queue.async {
                    guard let self = self, generation == self.loadGeneration else { return }
                    self.records.accept(currentRecords)
                    self.loadedAccountId.accept(accountId)
                    self.loadLatestMessages(swarmIds: conversationToLoad, accountId: accountId)
                    self.scheduleUnreadCounts(for: currentRecords.map { $0.conversation }, accountId: accountId)
                }
            })
            .disposed(by: self.disposeBag)
    }

    func clearConversationsData(accountId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.currentConversations.forEach { conversation in
            self.adapter.clearCashe(forConversationId: conversation.id, accountId: accountId)
        }
    }

    func addConversationFromAcceptedRequest(conversationId: String, accountId: String, accountURI: String, type: ConversationType) {
        dispatchPrecondition(condition: .onQueue(queue))
        if self.record(id: conversationId, accountId: accountId) != nil {
            return
        }

        guard let info = self.adapter.getConversationInfo(forAccount: accountId, conversationId: conversationId) as? [String: String],
              let participantsInfo = self.adapter.getConversationMembers(accountId, conversationId: conversationId) else {
            // Adapter data not ready yet; daemon's conversationReady will handle it later
            return
        }

        var conversationInfo = ConversationInfo(type: type)
        conversationInfo.updateInfo(info: info)
        conversationInfo.updateProfile(profile: info)
        self.configure(&conversationInfo, accountId: accountId, conversationId: conversationId,
                       participantsInfo: participantsInfo, accountURI: accountURI)

        var currentRecords = self.records.value
        currentRecords.append(ConversationRecord(id: conversationId, accountId: accountId, info: conversationInfo))
        self.publishNewConversation(conversationId: conversationId, accountId: accountId, records: &currentRecords)
    }

    func reloadSipConversations(accountId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        let generation = self.loadGeneration
        self.dbManager.getSipConversationsObservable(for: accountId)
            .subscribe(on: ConcurrentDispatchQueueScheduler(qos: .background))
            .subscribe(onNext: { [weak self] storedConversations in
                self?.queue.async {
                    guard let self = self, generation == self.loadGeneration else { return }
                    let currentRecords = self.records.value
                    self.records.accept(storedConversations.map { self.makeSipRecord(from: $0, reusing: currentRecords) })
                    self.sortIfNeeded()
                }
            })
            .disposed(by: self.disposeBag)
    }

    func removeConversation(_ conversation: ConversationModel) {
        dispatchPrecondition(condition: .onQueue(queue))
        var values = self.records.value
        if let index = values.firstIndex(where: { $0.conversation == conversation }) {
            values.remove(at: index)
            self.records.accept(values)
        }
    }

    func addSwarmConversationId(conversationId: String, accountId: String, jamiId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        if self.record(id: conversationId, accountId: accountId) != nil { return }
        var currentRecords = self.records.value
        var conversationInfo = ConversationInfo(type: .oneToOne)
        conversationInfo.addParticipant(jamiId: jamiId)
        currentRecords.append(ConversationRecord(id: conversationId, accountId: accountId, info: conversationInfo))
        self.records.accept(currentRecords)
    }

    // MARK: libjami conversation signals

    /**
     Insert swarm messages to conversation.
     @param messages.  New messages to insert
     @param accountId.
     @param conversationId.
     @param fromLoaded. Indicates where it is a new received interactions or existiong interactions from loaded conversatio
     @return inserted. Returns true if at least one message was inserted.
     */
    func insertMessages(messages: [MessageModel], accountId: String, localJamiId: String, conversationId: String,
                        fromLoaded: Bool, requestId: Int = 0) -> Bool {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(id: conversationId, accountId: accountId) else { return false }
        let answersHistoryRequest = fromLoaded && record.historyAnswered(requestId)

        if self.isTargetReply(messages: messages) {
            self.processReplyTargetMessage(with: messages.first)
            return true
        }

        // If all the loaded messages are of type .merge, .profile or .vote, group call starts or have already been added, we need to load the next set of messages.
        let filtered = messages.filter { newMessage in
            newMessage.type != .merge && newMessage.type != .profile && newMessage.type != .vote
                && !self.isGroupCallStart(newMessage)
                && !record.messages.contains(where: { $0.id == newMessage.id })
        }

        if filtered.isEmpty {
            if fromLoaded, let lastMessage = messages.last?.id {
                let nextRequest = self.requestHistory(conversationId: conversationId, accountId: accountId,
                                                      from: lastMessage)
                if answersHistoryRequest {
                    record.historyRequested(nextRequest)
                }
            }
            return false
        }

        var newMessages = [MessageModel]()
        filtered.forEach { newMessage in
            newMessages.append(newMessage)
            guard let lastMessage = record.lastMessage,
                  lastMessage.receivedDate > newMessage.receivedDate else {
                record.lastMessage = newMessage
                return
            }
        }

        if fromLoaded {
            record.messages.append(contentsOf: newMessages)
        } else {
            record.messages.insert(contentsOf: newMessages, at: 0)
        }
        record.readStatuses(of: newMessages)
        record.updateReadReceipts()
        record.addToThreads(newMessages)

        self.scheduleSort()

        if !fromLoaded {
            let incomingMessages = newMessages.filter({ $0.authorId != localJamiId && !$0.authorId.isEmpty })
            record.updateUnreadMessages(count: incomingMessages.count)
        }

        record.streams.newMessages.accept(LoadedMessages(messages: newMessages, fromHistory: fromLoaded))
        return true
    }

    private func isGroupCallStart(_ message: MessageModel) -> Bool {
        message.type == .call && !message.confId.isEmpty && message.duration == nil
    }

    func conversationReady(conversationId: String, accountId: String, accountURI: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(id: conversationId, accountId: accountId) else {
            var currentRecords = self.records.value
            self.addSwarm(conversationId: conversationId, accountId: accountId, accountURI: accountURI,
                          to: &currentRecords, reusing: [])
            self.publishNewConversation(conversationId: conversationId, accountId: accountId, records: &currentRecords)
            return
        }

        if let info = self.adapter.getConversationInfo(forAccount: accountId, conversationId: conversationId) as? [String: String],
           let participantsInfo = self.adapter.getConversationMembers(accountId, conversationId: conversationId) {
            let prefsInfo = self.getConversationPreferences(accountId: accountId, conversationId: conversationId)
            let permissions = self.getConversationPermissions(accountId: accountId, conversationId: conversationId)
            self.update(record) { conversationInfo in
                conversationInfo.updateInfo(info: info)
                if let prefsInfo = prefsInfo {
                    conversationInfo.updatePreferences(preferences: prefsInfo)
                }
                conversationInfo.setParticipants(from: participantsInfo, accountURI: accountURI)
                conversationInfo.permissions = permissions
            }
            self.scheduleUnreadCount(for: record.conversation, accountId: accountId)
            self.loadMessages(conversationId: conversationId, accountId: accountId, from: "", size: 2)
            self.scheduleSort()
        }

        self.conversationReady.accept(conversationId)
    }

    func conversationRemoved(conversationId: String, accountId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        var currentRecords = self.records.value
        guard let index = currentRecords.firstIndex(where: { record in
            record.conversation.id == conversationId && record.conversation.accountId == accountId
        }) else { return }
        currentRecords.remove(at: index)
        self.records.accept(currentRecords)
        let serviceEventType: ServiceEventType = .conversationRemoved
        var serviceEvent = ServiceEvent(withEventType: serviceEventType)
        serviceEvent.addEventInput(.conversationId, value: conversationId)
        serviceEvent.addEventInput(.accountId, value: accountId)
        self.responseStream.onNext(serviceEvent)
    }

    func conversationMemberEvent(conversationId: String, accountId: String, accountURI: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(id: conversationId, accountId: accountId),
              let members = adapter.getConversationMembers(accountId, conversationId: conversationId) else { return }
        let permissions = getConversationPermissions(accountId: accountId, conversationId: conversationId)
        self.update(record) {
            $0.setParticipants(from: members, accountURI: accountURI)
            $0.permissions = permissions
        }
        var serviceEvent = ServiceEvent(withEventType: .conversationMemberEvent)
        serviceEvent.addEventInput(.conversationId, value: conversationId)
        serviceEvent.addEventInput(.accountId, value: accountId)
        self.responseStream.onNext(serviceEvent)
    }

    func reactionAdded(conversationId: String, accountId: String, messageId: String, reaction: [String: String]) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.record(id: conversationId, accountId: accountId)?.reactionAdded(messageId: messageId, reaction: reaction)
    }

    func reactionRemoved(conversationId: String, accountId: String, messageId: String, reactionId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.record(id: conversationId, accountId: accountId)?
            .reactionRemoved(messageId: messageId, reactionId: reactionId)
    }

    func composingStatusChanged(accountId: String, conversationId: String, from: String, status: Int) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard self.record(id: conversationId, accountId: accountId) != nil else {
            return
        }

        let typingStatus = TypingStatus(from: from, status: status, conversationId: conversationId)

        self.typingStatus.onNext(typingStatus)
    }

    func messageUpdated(conversationId: String, accountId: String, message: SwarmMessageWrap, localJamiId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.record(id: conversationId, accountId: accountId)?
            .messageUpdated(swarmMessage: message, localJamiId: localJamiId)
    }

    func messageStatusChanged(_ status: MessageStatus, for messageId: String, from accountId: String,
                              to jamiId: String, in conversationId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        let record = self.records.value.first { record in
            let conversation = record.conversation
            if !conversationId.isEmpty {
                return conversation.id == conversationId && conversation.accountId == accountId
            }
            return conversation.getParticipants().first?.jamiId == jamiId && conversation.accountId == accountId
        }
        record?.messageStatusUpdated(status: status, messageId: messageId, jamiId: jamiId)
    }

    func conversationProfileUpdated(conversationId: String, accountId: String, profile: [String: String]) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(id: conversationId, accountId: accountId) else { return }
        self.update(record) { $0.updateProfile(profile: profile) }
        let serviceEventType: ServiceEventType = .conversationProfileUpdated
        var serviceEvent = ServiceEvent(withEventType: serviceEventType)
        serviceEvent.addEventInput(.conversationId, value: conversationId)
        serviceEvent.addEventInput(.accountId, value: accountId)
        self.responseStream.onNext(serviceEvent)
    }

    func conversationPreferencesUpdated(conversationId: String, accountId: String, preferences: [String: String]) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(id: conversationId, accountId: accountId) else { return }
        self.update(record) { $0.updatePreferences(preferences: preferences) }
        let serviceEventType: ServiceEventType = .conversationPreferencesUpdated
        var serviceEvent = ServiceEvent(withEventType: serviceEventType)
        serviceEvent.addEventInput(.conversationId, value: conversationId)
        serviceEvent.addEventInput(.accountId, value: accountId)
        self.responseStream.onNext(serviceEvent)
    }

    // MARK: messages

    func messages(of conversation: ConversationModel) -> [MessageModel] {
        dispatchPrecondition(condition: .onQueue(queue))
        return self.record(for: conversation)?.messages ?? []
    }

    func appendNonSwarm(message: MessageModel, to conversation: ConversationModel) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.record(for: conversation)?.appendNonSwarm(messages: [message])
    }

    func updateLastMessageIfNewer(_ message: MessageModel, in conversation: ConversationModel) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(for: conversation) else { return }
        if let lastMessage = record.lastMessage, lastMessage.receivedDate >= message.receivedDate {
            return
        }
        record.lastMessage = message
    }

    func clearMessages(of conversation: ConversationModel) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.record(for: conversation)?.clearMessages()
    }

    func setAllMessagesAsRead(in conversation: ConversationModel) {
        dispatchPrecondition(condition: .onQueue(queue))
        self.record(for: conversation)?.setAllMessagesAsRead()
    }

    // MARK: file transfer

    func transferStatusChanged(_ transferStatus: DataTransferStatus,
                               for transferId: String,
                               conversationId: String,
                               interactionId: String,
                               accountId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(id: conversationId, accountId: accountId) else { return }
        record.transferStatusUpdated(status: transferStatus, messageId: interactionId, transferId: transferId)
    }

    // MARK: ordering

    /**
     after adding new interactions for conversation we check if conversation order need to be changed
     */
    func sortIfNeeded() {
        dispatchPrecondition(condition: .onQueue(queue))
        let receivedDates = self.records.value.map({ record in
            return record.lastMessage?.receivedDate ?? Date()
        })
        if !receivedDates.isDescending() {
            var currentRecords = self.records.value
            self.sortAndUpdate(records: &currentRecords)
        }
    }

    private func scheduleSort() {
        queue.async { [weak self] in
            self?.sortIfNeeded()
        }
    }

    /**
     Sort conversations and emit updates for conversations
     */
    private func sortAndUpdate(records: inout [ConversationRecord]) {
        /// sort conversaton by last message date
        let sorted = records.sorted(by: { record1, record2 in
            guard let lastMessage1 = record1.lastMessage,
                  let lastMessage2 = record2.lastMessage else {
                return record1.messages.count > record2.messages.count
            }
            return lastMessage1.receivedDate > lastMessage2.receivedDate
        })
        self.records.accept(sorted)
    }

    // MARK: helpers

    private func addSwarm(conversationId: String, accountId: String, accountURI: String,
                          to records: inout [ConversationRecord], reusing candidates: [ConversationRecord]) {
        if let info = adapter.getConversationInfo(forAccount: accountId, conversationId: conversationId) as? [String: String],
           let participantsInfo = adapter.getConversationMembers(accountId, conversationId: conversationId) {
            var conversationInfo = ConversationInfo(daemonInfo: info)
            self.configure(&conversationInfo, accountId: accountId, conversationId: conversationId,
                           participantsInfo: participantsInfo, accountURI: accountURI)
            records.append(self.makeRecord(id: conversationId, accountId: accountId, info: conversationInfo,
                                           reusing: candidates))
        }
    }

    private func configure(_ conversationInfo: inout ConversationInfo, accountId: String, conversationId: String,
                           participantsInfo: [[String: String]], accountURI: String) {
        if let prefsInfo = getConversationPreferences(accountId: accountId, conversationId: conversationId) {
            conversationInfo.updatePreferences(preferences: prefsInfo)
        }
        conversationInfo.setParticipants(from: participantsInfo, accountURI: accountURI)
        conversationInfo.permissions = getConversationPermissions(accountId: accountId, conversationId: conversationId)
    }

    private func getConversationPermissions(accountId: String, conversationId: String) -> ConversationPermissions {
        let names = adapter.getConversationPermissions(accountId, conversationId: conversationId) ?? []
        return ConversationPermissions(names: names)
    }

    private func makeRecord(id: String, accountId: String, info: ConversationInfo,
                            reusing candidates: [ConversationRecord]) -> ConversationRecord {
        if let existing = Self.record(id: id, accountId: accountId, in: candidates) {
            existing.setInfo(info)
            return existing
        }
        return ConversationRecord(id: id, accountId: accountId, info: info)
    }

    private func makeSipRecord(from stored: StoredSipConversation, reusing candidates: [ConversationRecord]) -> ConversationRecord {
        if let existing = Self.record(id: stored.id, accountId: stored.accountId, in: candidates) {
            existing.reconcile(with: stored)
            return existing
        }
        var conversationInfo = ConversationInfo(type: .sip)
        conversationInfo.participants = [ConversationParticipant(jamiId: stored.participantUri.hash ?? "", isLocal: false)]
        conversationInfo.hash = stored.participantUri.hash ?? ""
        let record = ConversationRecord(id: stored.id, accountId: stored.accountId, info: conversationInfo)
        record.messages = stored.messages
        record.lastMessage = stored.lastMessage
        return record
    }

    private static func record(id: String, accountId: String, in records: [ConversationRecord]) -> ConversationRecord? {
        return records.first { $0.conversation.id == id && $0.conversation.accountId == accountId }
    }

    private func record(for conversation: ConversationModel) -> ConversationRecord? {
        return self.records.value.first { $0.conversation === conversation }
    }

    private func record(id: String, accountId: String) -> ConversationRecord? {
        return Self.record(id: id, accountId: accountId, in: self.records.value)
    }

    private func recordForParticipant(jamiId: String, accountId: String) -> ConversationRecord? {
        return self.records.value.first { record in
            let conversation = record.conversation
            return conversation.getParticipants().first?.jamiId == jamiId && conversation.isCoredialog() &&
                conversation.accountId == accountId
        }
    }

    private func update(_ record: ConversationRecord, _ change: (inout ConversationInfo) -> Void) {
        var conversationInfo = record.streams.info.value
        change(&conversationInfo)
        record.setInfo(conversationInfo)
    }

    private func publishNewConversation(conversationId: String, accountId: String, records: inout [ConversationRecord]) {
        self.sortAndUpdate(records: &records)

        if let conversation = records.first(where: { $0.conversation.id == conversationId })?.conversation {
            self.scheduleUnreadCount(for: conversation, accountId: accountId)
        }

        DispatchQueue.main.async {
            var data = [String: Any]()
            data[ConversationNotificationsKeys.conversationId.rawValue] = conversationId
            data[ConversationNotificationsKeys.accountId.rawValue] = accountId
            NotificationCenter.default.post(name: NSNotification.Name(ConversationNotifications.conversationReady.rawValue), object: nil, userInfo: data)
        }

        self.loadMessages(conversationId: conversationId, accountId: accountId, from: "", size: 2)
        self.scheduleSort()
        self.conversationReady.accept(conversationId)
    }

    private func loadLatestMessages(swarmIds: [String], accountId: String) {
        for swarmId in swarmIds {
            self.loadMessages(conversationId: swarmId, accountId: accountId, from: "", size: 1)
        }
    }

    private func scheduleUnreadCounts(for conversations: [ConversationModel], accountId: String) {
        for conversation in conversations where conversation.isSwarm() {
            self.scheduleUnreadCount(for: conversation, accountId: accountId)
        }
    }

    private func scheduleUnreadCount(for conversation: ConversationModel, accountId: String) {
        queue.async { [weak self] in
            self?.countUnreadMessages(conversation: conversation, accountId: accountId)
        }
    }

    private func countUnreadMessages(conversation: ConversationModel, accountId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard conversation.isSwarm(),
              let record = self.record(for: conversation),
              let lastRead = conversation.getLastReadMessage(),
              let jamiId = conversation.getLocalParticipants()?.jamiId,
              lastRead != record.lastReadMarkedAsRead else { return }
        let generation = record.unreadGeneration
        unreadCountQueue.async { [weak self] in
            guard let self = self else { return }
            let unread = self.adapter.countInteractions(accountId, conversationId: conversation.id,
                                                        from: lastRead, to: "", authorUri: jamiId)
            self.queue.async {
                guard self.record(for: conversation) === record else { return }
                guard record.unreadGeneration == generation,
                      conversation.getLastReadMessage() == lastRead else {
                    self.countUnreadMessages(conversation: conversation, accountId: accountId)
                    return
                }
                record.streams.unreadMessages.accept(Int(unread))
            }
        }
    }

    func loadMessages(conversationId: String, accountId: String, from: String, size: Int = 40) {
        DispatchQueue.global(qos: .background).async {
            self.adapter.loadConversationMessages(accountId, conversationId: conversationId, from: from, size: size)
        }
    }

    // Requested on the store's queue, so the request id is recorded before
    // its answer, which arrives on the same queue, can be inserted.
    private func requestHistory(conversationId: String, accountId: String, from: String) -> Int {
        return Int(self.adapter.loadConversationMessages(accountId, conversationId: conversationId, from: from, size: 40))
    }

    func loadOlderMessages(of conversation: ConversationModel) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(for: conversation), !record.isLoadingOlderMessages,
              let oldest = record.messages.last else { return }
        record.historyRequested(self.requestHistory(conversationId: conversation.id,
                                                    accountId: conversation.accountId, from: oldest.id))
    }

    /// Always sent, even while older messages load, so a reply target asked for is always requested.
    func loadMessages(of conversation: ConversationModel, until messageId: String) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let record = self.record(for: conversation), let oldest = record.messages.last else { return }
        let requestId = self.adapter.loadConversation(forAccountId: conversation.accountId,
                                                      conversationId: conversation.id,
                                                      from: oldest.id, until: messageId)
        record.historyRequested(Int(requestId))
    }

    func getConversationPreferences(accountId: String, conversationId: String) -> [String: String]? {
        return self.adapter.getConversationPreferences(forAccount: accountId, conversationId: conversationId) as? [String: String]
    }

    private func isTargetReply(messages: [MessageModel]) -> Bool {
        if let targetMessage = messages.first,
           messages.count == 1,
           self.replyTargets.isRequested(targetMessage.id) {
            return true
        }
        return false
    }

    private func processReplyTargetMessage(with message: MessageModel?) {
        guard let target = message else { return }
        self.replyTargets.resolve(target)
    }
}
// swiftlint:enable type_body_length
