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

import UIKit
import Combine
import RxSwift
import RxRelay

enum ContextMenu: State {
    case forward(message: MessageContentVM)
    case share(items: [Any])
    case saveFile(url: URL)
    case openDocument(url: URL)
    case reply(message: MessageContentVM)
    case react(message: MessageContentVM, emoji: String)
    case delete(message: MessageContentVM)
    case edit(message: MessageContentVM)
    case scrollToReplyTarget(messageId: String)
    case openCollabDocument(documentId: String, name: String)
    case openThread(rootId: String, focusMessageId: String?)
}

/// Handles the actions of a screen's messages: it does the data ones itself,
/// hands reply, edit, delete and scrolling to the screen's composer and
/// timeline, presentation to the screen's presenter, and navigation to the
/// screen's coordinator through `navigation`.
final class MessageActionHandler {
    var presentMediaPreview: ((MediaPreviewModel, CGRect, (() -> CGRect)?) -> Void)?
    var mediaPreviewPresentationHost: (() -> UIViewController?)?
    let injectionBag: InjectionBag
    weak var presenter: MessageActionPresenter?
    private let composer: MessagePanelVM
    private let voiceRecording: VoiceRecordingVM
    // Weak: the timeline gives this handler to each of its messages.
    private weak var timeline: MessageTimelineVM?
    private let disposeBag = DisposeBag()
    private let conversationSource: BehaviorRelay<ConversationModel?>
    private let navigationSubject = PublishSubject<State>()
    /// Navigation asked for by message actions, for the screen's coordinator.
    var navigation: Observable<State> {
        return navigationSubject.asObservable()
    }
    private let conversationsService: ConversationsService
    private let dataTransferService: DataTransferService
    private let accountService: AccountsService
    private let callService: CallService

    init(injectionBag: InjectionBag, conversation: BehaviorRelay<ConversationModel?>,
         composer: MessagePanelVM, voiceRecording: VoiceRecordingVM) {
        self.injectionBag = injectionBag
        self.conversationSource = conversation
        self.composer = composer
        self.voiceRecording = voiceRecording
        self.conversationsService = injectionBag.conversationsService
        self.dataTransferService = injectionBag.dataTransferService
        self.accountService = injectionBag.accountService
        self.callService = injectionBag.callService
    }

    func attach(timeline: MessageTimelineVM) {
        self.timeline = timeline
        timeline.contextMenuState
            .subscribe(onNext: { [weak self] state in
                guard let action = state as? ContextMenu else { return }
                self?.handle(action)
            })
            .disposed(by: disposeBag)
    }

    private func handle(_ action: ContextMenu) {
        switch action {
        case .reply(let message):
            reply(to: message)
        case .react(let message, let emoji):
            timeline?.react(toMessage: message.message.id, with: emoji)
        case .edit(let message):
            guard let quote = quote(of: message) else { return }
            composer.configureEdit(message: message, quote: quote)
        case .delete(let message):
            timeline?.deleteMessage(message: message)
        case .scrollToReplyTarget(let messageId):
            timeline?.scrollToTargetReply(messageId: messageId)
        case .forward(let message):
            chooseConversations(toForward: message)
        case .share(let items):
            presenter?.share(items: items)
        case .saveFile(let url):
            presenter?.saveFile(url: url)
        case .openDocument(let url):
            presenter?.openDocument(url: url)
        case .openCollabDocument(let documentId, let name):
            openCollabDocument(documentId: documentId, name: name)
        case .openThread:
            navigationSubject.onNext(action)
        }
    }

    private func quote(of message: MessageContentVM) -> MessageReplyTargetVM? {
        return timeline?.makeQuote(for: message)
    }

    private func reply(to message: MessageContentVM) {
        guard let quote = quote(of: message) else { return }
        composer.configureReplyTo(message: message, quote: quote)
        let name = composer.inReplyTo
        UIAccessibility.post(notification: .announcement,
                             argument: name.isEmpty ? L10n.Conversation.inReplyTo : L10n.Conversation.inReplyTo + " " + name)
    }

    private func chooseConversations(toForward message: MessageContentVM) {
        guard message.message.type == .text || message.message.type == .fileTransfer else { return }
        navigationSubject.onNext(ConversationState.showContactPicker(callID: "", contactSelectedCB: nil,
                                                                     conversationSelectedCB: { [weak self] selected in
                                                                        guard let selected = selected else { return }
                                                                        self?.forward(message, to: selected)
                                                                     }))
    }

    private func openCollabDocument(documentId: String, name: String) {
        guard let conversation = conversationSource.value else { return }
        navigationSubject.onNext(ConversationState.openCollabDocument(accountId: conversation.accountId,
                                                                      conversationId: conversation.id,
                                                                      documentId: documentId,
                                                                      name: name))
    }

    /// Sends a copy of the message to each of the conversations, then opens
    /// the first one unless the current conversation is among them.
    func forward(_ message: MessageContentVM, to conversationIds: [String]) {
        guard let current = conversationSource.value else { return }
        let url = message.url
        var fileName = message.content
        if message.content.contains("\n") {
            guard let substring = message.content.split(separator: "\n").first else { return }
            fileName = String(substring)
        }
        let targets = conversationIds.compactMap {
            conversationsService.getConversationForId(conversationId: $0, accountId: current.accountId)
        }
        targets.forEach { forward(message, to: $0, fileURL: url, fileName: fileName) }
        guard !targets.contains(where: { $0.id == current.id }), let first = targets.first else { return }
        navigationSubject.onNext(ConversationState.openConversationForConversationId(conversationId: first.id,
                                                                                     accountId: current.accountId,
                                                                                     shouldOpenSmarList: true,
                                                                                     withAnimation: true))
    }

    private func forward(_ message: MessageContentVM, to conversation: ConversationModel, fileURL: URL?,
                         fileName: String) {
        guard message.type == .fileTransfer else {
            sendText(message.content, to: conversation)
            return
        }
        guard let url = fileURL else { return }
        let content = message.content
        let dataTransferService = self.dataTransferService
        conversationsService.readMessages(of: conversation) { messages in
            let alreadyShared = messages.contains(where: { $0.content == content })
            if alreadyShared {
                DispatchQueue.main.async {
                    dataTransferService.sendFile(conversation: conversation, filePath: url.path, displayName: fileName)
                }
                return
            }
            DispatchQueue.global(qos: .userInitiated).async {
                guard let data = FileManager.default.contents(atPath: url.path) else { return }
                dataTransferService.sendAndSaveFile(displayName: fileName, conversation: conversation, imageData: data)
            }
        }
    }

    private func sendText(_ text: String, to conversation: ConversationModel) {
        guard let account = accountService.getAccount(fromAccountId: conversation.accountId) else { return }
        // During a call with a SIP contact, text goes through the call.
        if !conversation.isSwarm(),
           let participantJamiId = conversation.getParticipants().first?.jamiId,
           let call = callService.call(participantId: participantJamiId, accountId: conversation.accountId) {
            callService.sendInCallMessage(callId: call, message: text, accountId: account)
            conversationsService.saveOutgoingNonSwarmMessage(withId: "", content: text, status: .unknown,
                                                             from: account, jamiId: participantJamiId)
            return
        }
        conversationsService.sendText(text, to: conversation, parentId: "", from: account)
    }

    /// Builds a MediaPreviewModel from the message's state and presents it.
    /// Handles async image loading for image files; video files are presented synchronously.
    func handleMediaPreview(for message: MessageContentVM, sourceFrame: CGRect, sourceFrameProvider: (() -> CGRect)?) {
        guard let url = message.url else { return }
        let allowDelete = !message.isIncoming
        if let player = message.player, player.hasVideo.value {
            let content = MediaPreviewContent.player(player)
            let model = makePreviewModel(content: content, fileURL: url, canDelete: allowDelete, message: message)
            presentMediaPreview?(model, sourceFrame, sourceFrameProvider)
        } else if url.pathExtension.isImageExtension() {
            let isGif = message.isGifImage()
            DispatchQueue.global(qos: .userInitiated).async { [weak self, weak message] in
                let image = isGif
                    ? UIImage.gifImageWithUrl(url, maxSize: 0)
                    : UIImage.getImagefromURL(fileURL: url, maxSize: 0)
                guard let self = self, let message = message, let image = image else { return }
                DispatchQueue.main.async { [weak self, weak message] in
                    guard let self = self, let message = message else { return }
                    let currentFrame = sourceFrameProvider?() ?? sourceFrame
                    let content = MediaPreviewContent.image(image)
                    let model = self.makePreviewModel(content: content, fileURL: url, canDelete: allowDelete, message: message)
                    self.presentMediaPreview?(model, currentFrame, sourceFrameProvider)
                }
            }
        }
    }

    private func makePreviewModel(content: MediaPreviewContent, fileURL: URL, canDelete: Bool, message: MessageContentVM) -> MediaPreviewModel {
        let model = MediaPreviewModel(content: content, delegate: message, fileURL: fileURL, canDelete: canDelete)
        model.injectionBag = injectionBag
        model.enableReactions(messageId: message.message.id, actions: self)
        let isIncoming = message.isIncoming
        message.$username
            .map { isIncoming ? $0 : $0.withYourselfSuffix() }
            .receive(on: DispatchQueue.main)
            .assign(to: &model.$title)
        message.updateUserName()
        let date = message.message.receivedDate
        model.subtitle = L10n.MediaPreview.dateTime(date.conversationDayLabel(), date.messageTimeString())
        model.forwardCallback = { [weak self, weak message] conversations in
            guard let self = self, let message = message else { return }
            self.forward(message, to: conversations)
        }
        return model
    }
}

extension MessageActionHandler: MediaPreviewConversationActions {
    var replyPanel: MessagePanelVM { composer }
    var replyVoiceRecording: VoiceRecordingVM { voiceRecording }

    func beginReply(toMessage messageId: String) -> Bool {
        guard let message = timeline?.getMessage(messageId: messageId)?.messageContent else { return false }
        reply(to: message)
        return true
    }

    func canReact(toMessage messageId: String) -> Bool {
        timeline?.getMessage(messageId: messageId)?.messageContent.canReact == true
    }

    func reactions(ofMessage messageId: String) -> ReactionsContainerModel? {
        timeline?.getMessage(messageId: messageId)?.reactionsModel
    }

    func reactionChoices(forMessage messageId: String) -> ReactionChoices? {
        timeline?.reactionChoices(forMessage: messageId)
    }

    func react(toMessage messageId: String, with emoji: String) {
        timeline?.react(toMessage: messageId, with: emoji)
    }

    func showLatestMessage() {
        timeline?.scrollToTheBottom()
    }
}
