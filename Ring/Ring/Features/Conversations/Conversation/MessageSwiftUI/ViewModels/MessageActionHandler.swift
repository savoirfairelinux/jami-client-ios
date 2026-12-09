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

final class MessageActionHandler {
    var presentMediaPreview: ((MediaPreviewModel, CGRect, (() -> CGRect)?) -> Void)?
    var mediaPreviewPresentationHost: (() -> UIViewController?)?
    let injectionBag: InjectionBag
    var forwardMessage: ((MessageContentVM, [String]) -> Void)?
    weak var conversationActions: MediaPreviewConversationActions?

    init(injectionBag: InjectionBag) {
        self.injectionBag = injectionBag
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
        if let forwardMessage = forwardMessage {
            model.forwardCallback = { [weak message] conversations in
                guard let message = message else { return }
                forwardMessage(message, conversations)
            }
        }
        return model
    }
}
