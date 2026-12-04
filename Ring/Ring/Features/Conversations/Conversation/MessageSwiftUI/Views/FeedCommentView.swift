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

import SwiftUI

struct FeedCommentView: View {
    let container: MessageContainerModel
    let postId: String
    var replyTarget: FeedPostVM?
    var isInteractive = true
    var onLongPress: (_ frame: CGRect, _ mode: ContextMenuMode) -> Void = { _, _ in }

    @ObservedObject private var comment: FeedPostVM
    @ObservedObject private var content: MessageContentVM
    @Environment(\.avatarProviderFactory)
    private var avatarFactory: AvatarProviderFactory?
    @SwiftUI.State private var menuRequest: ContextMenuMode?
    @ScaledMetric(relativeTo: .subheadline)
    private var reactionsHeight = MessageReactionsCapsule.defaultHeight

    init(container: MessageContainerModel,
         postId: String,
         replyTarget: FeedPostVM? = nil,
         isInteractive: Bool = true,
         onLongPress: @escaping (_ frame: CGRect, _ mode: ContextMenuMode) -> Void = { _, _ in }) {
        self.container = container
        self.postId = postId
        self.replyTarget = replyTarget
        self.isInteractive = isInteractive
        self.onLongPress = onLongPress
        self.comment = container.feedPost
        self.content = container.messageContent
    }

    var body: some View {
        HStack(alignment: .top, spacing: Layout.avatarSpacing) {
            if let factory = avatarFactory {
                AvatarSwiftUIView(source: factory.provider(for: comment.authorJamiId, size: Constants.AvatarSize.account28))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Layout.metaSpacing) {
                bubble
                    .background(
                        GeometryReader { proxy in
                            Color.clear
                                .onChange(of: menuRequest) { mode in
                                    guard let mode = mode else { return }
                                    menuRequest = nil
                                    onLongPress(proxy.frame(in: .global), mode)
                                }
                        }
                    )
                    .if(isInteractive) { view in
                        view.messageGesture(onLongPress: { requestMenu(.actions) })
                    }
                if isInteractive {
                    footer
                }
            }
            Spacer(minLength: 0)
        }
        .onAppear {
            comment.onAppear()
            content.onAppear()
        }
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: Layout.bubbleLineSpacing) {
            Text(comment.username)
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color(UIColor.label))
                .lineLimit(1)
            if let target = replyTarget {
                ReplyingToLabel(target: target)
            }
            commentContent
        }
        .padding(.horizontal, Layout.bubbleHorizontalPadding)
        .padding(.vertical, Layout.bubbleVerticalPadding)
        .background(RoundedRectangle(cornerRadius: Layout.bubbleCornerRadius, style: .continuous)
                        .fill(Color(UIColor.systemBackground).opacity(Layout.bubbleOpacity)))
    }

    @ViewBuilder private var commentContent: some View {
        if content.messageDeleted {
            Text(content.messageDeletedText)
                .font(.subheadline.italic())
                .foregroundColor(.conversationSecondaryText)
        } else if content.type == .fileTransfer {
            MediaView(message: content,
                      onLongGesture: { requestMenu(.actions) },
                      minHeight: Layout.mediaMinHeight,
                      maxHeight: Layout.mediaMaxHeight,
                      withPlayerControls: isInteractive,
                      cornerRadius: Layout.mediaCornerRadius)
        } else {
            MessageBubbleTextRenderer(textBody: comment.textBody(for: content.content, linkColor: .systemBlue),
                                      font: .subheadline)
                .foregroundColor(Color(UIColor.label))
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footer: some View {
        HStack(spacing: Layout.footerSpacing) {
            Text(content.timeText)
            if content.messageEdited && !content.messageDeleted {
                Text(L10n.Conversation.edited)
                    .onTapGesture { requestMenu(.editHistory) }
            }
            if content.permissions.allowsReplies {
                Button(L10n.Global.reply) {
                    content.contextMenuSelect(item: .reply)
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.plain)
            }
            if content.hasReactions {
                MessageReactionsCapsule(model: container.reactionsModel,
                                        tint: content.receivedBubbleColor,
                                        height: reactionsHeight,
                                        insetsFromBubbleEdges: false,
                                        cutsNotch: false) {
                    requestMenu(.reactions)
                }
                .onAppear {
                    container.reactionsModel.onAppear()
                }
            }
        }
        .font(.caption)
        .foregroundColor(.conversationSecondaryText)
        .padding(.leading, Layout.bubbleHorizontalPadding)
    }

    private func requestMenu(_ mode: ContextMenuMode) {
        guard isInteractive, !content.menuItems.isEmpty else { return }
        if mode == .editHistory && !content.menuItems.contains(.editHistory) { return }
        menuRequest = mode
    }

    private enum Layout {
        static let avatarSpacing: CGFloat = 8
        static let metaSpacing: CGFloat = 4
        static let bubbleLineSpacing: CGFloat = 2
        static let bubbleHorizontalPadding: CGFloat = 11
        static let bubbleVerticalPadding: CGFloat = 7
        static let bubbleCornerRadius: CGFloat = 16
        static let bubbleOpacity: CGFloat = 0.6
        static let footerSpacing: CGFloat = 12
        static let mediaMinHeight: CGFloat = 40
        static let mediaMaxHeight: CGFloat = 200
        static let mediaCornerRadius: CGFloat = 10
    }
}

private struct ReplyingToLabel: View {
    @ObservedObject var target: FeedPostVM

    var body: some View {
        Text(L10n.Feed.replyingTo(target.username))
            .font(.caption)
            .foregroundColor(.conversationSecondaryText)
            .lineLimit(1)
    }
}
