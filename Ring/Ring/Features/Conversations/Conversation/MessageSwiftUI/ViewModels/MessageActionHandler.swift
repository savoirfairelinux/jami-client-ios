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

final class MessageActionHandler {
    var presentMediaPreview: ((MediaPreviewModel, CGRect, (() -> CGRect)?) -> Void)?
    var mediaPreviewPresentationHost: (() -> UIViewController?)?
    let injectionBag: InjectionBag
    weak var conversationActions: MediaPreviewConversationActions?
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

    init(injectionBag: InjectionBag, conversation: BehaviorRelay<ConversationModel?>) {
        self.injectionBag = injectionBag
        self.conversationSource = conversation
        self.conversationsService = injectionBag.conversationsService
        self.dataTransferService = injectionBag.dataTransferService
        self.accountService = injectionBag.accountService
        self.callService = injectionBag.callService
    }

    /// Sends a copy of the message to each of the conversations, then opens
    /// the first one unless the current conversation is among them.
    func forward(_ message: MessageContentVM, to conversationIds: [String]) {
        guard let current = conversationSource.value,
              let account = accountService.getAccount(fromAccountId: current.accountId) else { return }
        let url = message.url
        var fileName = message.content
        if message.content.contains("\n") {
            guard let substring = message.content.split(separator: "\n").first else { return }
            fileName = String(substring)
        }
        let targets = conversationIds.compactMap {
            conversationsService.getConversationForId(conversationId: $0, accountId: current.accountId)
        }
        targets.forEach { forward(message, to: $0, fileURL: url, fileName: fileName, from: account) }
        guard !targets.contains(where: { $0.id == current.id }), let first = targets.first else { return }
        navigationSubject.onNext(ConversationState.openConversationForConversationId(conversationId: first.id,
                                                                                     accountId: current.accountId,
                                                                                     shouldOpenSmarList: true,
                                                                                     withAnimation: true))
    }

    private func forward(_ message: MessageContentVM, to conversation: ConversationModel, fileURL: URL?,
                         fileName: String, from account: AccountModel) {
        guard message.type == .fileTransfer else {
            sendText(message.content, to: conversation, from: account)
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

    private func sendText(_ text: String, to conversation: ConversationModel, from account: AccountModel) {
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
        if let conversationActions = conversationActions {
            model.enableReactions(messageId: message.message.id, actions: conversationActions)
        }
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
