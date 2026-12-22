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

/// A comment under a feed post: its author's avatar, its bubble, and its reactions and actions.
struct FeedCommentView: View {
    let container: MessageContainerModel
    let postId: String
    let onLongPress: MessageMenuPresenter

    @ObservedObject private var comment: FeedPostVM
    @ObservedObject private var content: MessageContentVM
    @Environment(\.avatarProviderFactory)
    private var avatarFactory: AvatarProviderFactory?
    @Environment(\.messageListWidth)
    private var messageListWidth
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize
    @SwiftUI.State private var menuRequest: ContextMenuMode?
    @ScaledMetric(relativeTo: .subheadline)
    private var reactionsHeight = MessageReactionsCapsule.defaultHeight

    init(container: MessageContainerModel, postId: String, onLongPress: @escaping MessageMenuPresenter) {
        self.container = container
        self.postId = postId
        self.onLongPress = onLongPress
        self.comment = container.feedPost
        self.content = container.messageContent
    }

    var body: some View {
        HStack(alignment: .top, spacing: Layout.avatarSpacing) {
            if let factory = avatarFactory {
                AvatarSwiftUIView(source: factory.provider(for: comment.authorJamiId, size: Layout.avatarSize))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Layout.metaSpacing) {
                FeedCommentBubble(container: container, postId: postId, requestMenu: requestMenu)
                    .presentsMenu(for: container, on: $menuRequest, present: onLongPress)
                    .scaleEffect(content.scale)
                Group {
                    if content.hasReactions {
                        reactions
                    }
                    footer
                }
                .padding(.leading, FeedCommentBubble.Layout.horizontalPadding)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Layout.listInset)
        .onAppear {
            content.onAppear()
        }
    }

    private var reactions: some View {
        MessageReactionsCapsule(model: container.reactionsModel,
                                tint: content.receivedBubbleColor,
                                height: reactionsHeight,
                                insetsFromBubbleEdges: false,
                                cutsNotch: false) {
            requestMenu(.reactions)
        }
        .environment(\.messageReactionsMaxWidth, reactionsMaxWidth)
        .onAppear {
            container.reactionsModel.onAppear()
        }
    }

    private var reactionsMaxWidth: CGFloat {
        guard messageListWidth > 0 else { return 0 }
        let leading = Layout.avatarSize.rawValue + Layout.avatarSpacing + FeedCommentBubble.Layout.horizontalPadding
        return max(1, messageListWidth - 2 * Layout.listInset - leading)
    }

    @ViewBuilder private var footer: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Layout.metaSpacing) {
                footerItems
            }
        } else {
            HStack(spacing: Layout.footerSpacing) {
                footerItems
            }
        }
    }

    @ViewBuilder private var footerItems: some View {
        Text(comment.shortDateText)
            .font(.caption)
            .foregroundColor(.conversationSecondaryText)
        if content.messageEdited && !content.messageDeleted {
            footerButton(L10n.Conversation.edited, font: .caption) { requestMenu(.editHistory) }
        }
        if content.offersReply {
            footerButton(L10n.Global.reply, font: .caption.weight(.semibold)) { content.contextMenuSelect(item: .reply) }
        }
        if !container.message.incoming {
            SentStatusView(model: container.messageRow)
        }
    }

    private func footerButton(_ title: String, font: Font, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .foregroundColor(.conversationSecondaryText)
                .padding(Layout.footerTapInsets)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(Layout.footerTapInsets.negated)
    }

    private func requestMenu(_ mode: ContextMenuMode) {
        guard content.canPresentMenu(mode) else { return }
        menuRequest = mode
    }

    private enum Layout {
        static let avatarSize = Constants.AvatarSize.account28
        static let avatarSpacing: CGFloat = 8
        static let metaSpacing: CGFloat = 4
        static let footerSpacing: CGFloat = 12
        // Mostly below the text, so the taps meant for the reactions above still reach them.
        static let footerTapInsets = EdgeInsets(top: 8, leading: 6, bottom: 22, trailing: 6)
        static let listInset = FeedPostView.Layout.listInset + FeedPostView.Layout.cardPadding
    }
}

/// The part of a comment that the message menu redraws.
struct FeedCommentBubble: View {
    let container: MessageContainerModel
    let postId: String
    let requestMenu: ((ContextMenuMode) -> Void)?

    @ObservedObject private var comment: FeedPostVM
    @ObservedObject private var content: MessageContentVM
    @ObservedObject private var stack: MessageStackVM

    init(container: MessageContainerModel, postId: String, requestMenu: ((ContextMenuMode) -> Void)? = nil) {
        self.container = container
        self.postId = postId
        self.requestMenu = requestMenu
        self.comment = container.feedPost
        self.content = container.messageContent
        self.stack = container.stackViewModel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.lineSpacing) {
            Text(stack.username)
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color(UIColor.label))
                .lineLimit(1)
                .contentShape(Rectangle())
                .messageGesture(onLongPress: { requestMenu?(.actions) })
            if container.message.reply != postId {
                ReplyingToLabel(target: container.replyTarget) { requestMenu?(.actions) }
            }
            commentContent
                .modifier(MessageMenuAccessibilityActions(besidesReplyOn: content, requestMenu: requestMenu))
        }
        .padding(.horizontal, Layout.horizontalPadding)
        .padding(.vertical, Layout.verticalPadding)
        .background(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                        .fill(Color(UIColor.systemBackground).opacity(Layout.opacity)))
    }

    @ViewBuilder private var commentContent: some View {
        if content.messageDeleted {
            Text(content.messageDeletedText)
                .font(.subheadline.italic())
                .foregroundColor(.conversationSecondaryText)
        } else if content.type == .fileTransfer {
            MediaView(message: content,
                      onLongGesture: { requestMenu?(.actions) },
                      minHeight: Layout.mediaMinHeight,
                      maxHeight: Layout.mediaMaxHeight,
                      withPlayerControls: true,
                      cornerRadius: Layout.mediaCornerRadius)
        } else {
            MessageBubbleTextRenderer(textBody: comment.textBody(for: content.content, font: .subheadline, linkColor: .systemBlue),
                                      font: .subheadline)
                .foregroundColor(Color(UIColor.label))
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
                .messageGesture(onLongPress: { requestMenu?(.actions) })
        }
    }

    enum Layout {
        static let lineSpacing: CGFloat = 2
        static let horizontalPadding: CGFloat = 11
        static let verticalPadding: CGFloat = 7
        static let cornerRadius: CGFloat = 16
        static let opacity: CGFloat = 0.6
        static let mediaMinHeight: CGFloat = 40
        static let mediaMaxHeight: CGFloat = 200
        static let mediaCornerRadius: CGFloat = 10
    }
}

private extension EdgeInsets {
    var negated: EdgeInsets {
        EdgeInsets(top: -top, leading: -leading, bottom: -bottom, trailing: -trailing)
    }
}

/// Tapping it shows the comment that was answered.
private struct ReplyingToLabel: View {
    @ObservedObject var target: MessageReplyTargetVM
    let onLongPress: () -> Void

    // Mostly above the text, over the name: the comment below has its own gestures.
    private let tapInsets = EdgeInsets(top: 24, leading: 11, bottom: 6, trailing: 11)

    var body: some View {
        if !target.authorName.isEmpty {
            Text(L10n.Feed.replyingTo(target.authorName))
                .font(.caption)
                .foregroundColor(.conversationSecondaryText)
                .lineLimit(1)
                .padding(tapInsets)
                .contentShape(Rectangle())
                .messageGesture(onLongPress: onLongPress, onTap: target.canShowTarget ? { _, _ in target.scrollToReplyTarget() } : nil)
                .padding(tapInsets.negated)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.Feed.replyingTo(target.authorName))
                .conditionalModifier(AccessibilityActionModifier(actionName: L10n.Accessibility.showReplyTarget,
                                                                 action: target.scrollToReplyTarget),
                                     apply: target.canShowTarget)
        }
    }
}
