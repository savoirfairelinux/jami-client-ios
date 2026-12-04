/*
 *  Copyright (C) 2022 Savoir-faire Linux Inc.
 *
 *  Author: Kateryna Kostiuk <kateryna.kostiuk@savoirfairelinux.com>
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

import SwiftUI

struct MessageStackView: View {
    let messageModel: MessageContainerModel
    @ObservedObject var model: MessageStackVM
    var onLongPress: (_ frame: CGRect, _ message: MessageContainerModel, _ mode: ContextMenuMode) -> Void

    private var replyAccent: Color {
        Color(UIColor.MessageBubblePalette.palette(for: messageModel.messageContent.preferencesColor).unbubbledReplyQuoteAccent)
    }

    var body: some View {
        VStack(alignment: model.horizontalAllignment, spacing: model.isEmojiOnly ? 0 : nil) {
            if model.shouldDisplayName {
                Text(model.username)
                    .font(.caption)
                    .foregroundColor(.conversationSecondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, model.isEmojiOnly ? -2 : 0)
                if !model.isEmojiOnly {
                    Spacer()
                        .frame(height: 4)
                }
            }
            VStack(alignment: model.horizontalAllignment, spacing: 0) {
                MessageContentView(messageModel: messageModel,
                                   model: messageModel.messageContent,
                                   reactionsModel: messageModel.reactionsModel,
                                   onLongPress: onLongPress)
                    .frame(maxWidth: .infinity, alignment: model.alignment)
                if let summary = model.threadSummary {
                    ThreadSummaryView(summary: summary, color: replyAccent) {
                        model.openThread()
                    }
                    .padding(.horizontal, messageModel.messageContent.textInset)
                    .frame(maxWidth: .infinity, alignment: model.alignment)
                }
            }
        }
    }
}
