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

struct FeedPostView: View {
    let container: MessageContainerModel
    @ObservedObject var post: FeedPostVM
    @ObservedObject var content: MessageContentVM
    @ObservedObject var stack: MessageStackVM
    let isInteractive: Bool
    let onLongPress: MessageMenuPresenter

    @Environment(\.avatarProviderFactory)
    private var avatarFactory: AvatarProviderFactory?
    @Environment(\.messageListWidth)
    private var messageListWidth
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize
    @SwiftUI.State private var menuRequest: ContextMenuMode?
    @ScaledMetric(relativeTo: .subheadline)
    private var reactionsHeight = MessageReactionsCapsule.defaultHeight

    init(container: MessageContainerModel,
         isInteractive: Bool = true,
         onLongPress: @escaping MessageMenuPresenter = { _, _, _ in }) {
        self.container = container
        self.post = container.feedPost
        self.content = container.messageContent
        self.stack = container.stackViewModel
        self.isInteractive = isInteractive
        self.onLongPress = onLongPress
    }

    var body: some View {
        VStack(spacing: 0) {
            card
            if isInteractive {
                ReadReceiptsView(model: container.messageRow, limit: Layout.shownReaders)
                ThreadDividerView(model: container.messageRow)
            }
        }
        .onAppear {
            content.onAppear()
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Layout.sectionSpacing) {
            header
                .contentShape(Rectangle())
                .messageGesture(onLongPress: { requestMenu(.actions) })
            postContent
                .frame(maxWidth: .infinity, alignment: .leading)
            if content.hasReactions {
                reactions
            }
            if showsActionBar {
                actionBar
                    // The menu lays the card out in its original frame, so the space stays.
                    .opacity(isInteractive ? 1 : 0)
                    .allowsHitTesting(isInteractive)
                    .accessibilityHidden(!isInteractive)
            }
        }
        .padding(.horizontal, Layout.cardPadding)
        .padding(.top, Layout.cardPadding)
        .padding(.bottom, showsActionBar ? 0 : Layout.cardPadding)
        .background(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                        .fill(content.receivedBubbleColor))
        .presentsMenu(for: container, on: $menuRequest, present: onLongPress)
    }

    private var header: some View {
        HStack(spacing: Layout.headerSpacing) {
            if let factory = avatarFactory {
                AvatarSwiftUIView(source: factory.provider(for: post.authorJamiId, size: Constants.AvatarSize.medium40))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Layout.headerTextSpacing) {
                Text(stack.username)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(Color(UIColor.label))
                    .lineLimit(1)
                HStack(spacing: Layout.headerTextSpacing) {
                    Text(post.dateText)
                    if content.messageEdited && !content.messageDeleted {
                        Text("·")
                        Text(L10n.Conversation.edited)
                            .onTapGesture { requestMenu(.editHistory) }
                    }
                }
                .font(.caption)
                .foregroundColor(.conversationSecondaryText)
            }
            .accessibilityElement(children: .combine)
            .modifier(menuAccessibilityActions)
            Spacer(minLength: 0)
            if !container.message.incoming {
                SentStatusView(model: container.messageRow)
            }
        }
    }

    @ViewBuilder private var postContent: some View {
        if let collabDoc = container.collabDocViewModel {
            // Before the deleted check: the document shows its own removed state.
            CollabDocMessageView(model: collabDoc, content: content)
        } else if content.messageDeleted {
            Text(content.messageDeletedText)
                .font(.body.italic())
                .foregroundColor(.conversationSecondaryText)
        } else {
            switch content.type {
            case .fileTransfer:
                MediaView(message: content,
                          onLongGesture: { requestMenu(.actions) },
                          minHeight: Layout.mediaMinHeight,
                          maxHeight: Layout.mediaMaxHeight,
                          withPlayerControls: true,
                          cornerRadius: Layout.mediaCornerRadius)
                    .modifier(menuAccessibilityActions)
            case .call:
                Text(content.content)
                    .font(.body)
                    .foregroundColor(Color(UIColor.label))
            default:
                textContent
                    .modifier(menuAccessibilityActions)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .messageGesture(onLongPress: { requestMenu(.actions) })
            }
        }
    }

    @ViewBuilder private var textContent: some View {
        if let metadata = content.metadata {
            URLPreview(metadata: metadata, maxDimension: content.maxDimension)
                .clipShape(RoundedRectangle(cornerRadius: Layout.mediaCornerRadius, style: .continuous))
        } else {
            MessageBubbleTextRenderer(textBody: post.textBody(for: content.content, font: .body, linkColor: content.receivedLinkColor),
                                      font: .body)
                .foregroundColor(Color(UIColor.label))
                .fixedSize(horizontal: false, vertical: true)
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
        return max(1, messageListWidth - 2 * (Layout.listInset + Layout.cardPadding))
    }

    private var commentCount: Int {
        stack.threadSummary?.replyCount ?? 0
    }

    private var showsCommentButton: Bool {
        content.offersReply || commentCount > 0
    }

    private var showsActionBar: Bool {
        showsCommentButton || content.offersReaction
    }

    private var actionBar: some View {
        VStack(spacing: 0) {
            Divider()
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 0) {
                        actions
                    }
                } else {
                    HStack(spacing: 0) {
                        actions
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Layout.cardPadding - Layout.actionHorizontalPadding)
        }
        .padding(.horizontal, -Layout.cardPadding)
    }

    @ViewBuilder private var actions: some View {
        if showsCommentButton {
            Button {
                if commentCount > 0 {
                    stack.openThread()
                } else {
                    content.contextMenuSelect(item: .reply)
                }
            } label: {
                FeedActionLabel(title: commentTitle(count: commentCount), symbol: "bubble.left")
            }
            .buttonStyle(.plain)
        }
        if content.offersReaction {
            LikeButton(reactions: container.reactionsModel, action: content.toggleLike)
            Button {
                requestMenu(.actions)
            } label: {
                FeedActionLabel(title: L10n.Feed.react, symbol: "face.smiling")
            }
            .buttonStyle(.plain)
        }
    }

    private func commentTitle(count: Int) -> String {
        switch count {
        case 0:
            return L10n.Feed.comment
        case 1:
            return L10n.Feed.oneComment
        default:
            return L10n.Feed.comments(count)
        }
    }

    private var menuAccessibilityActions: MessageMenuAccessibilityActions {
        MessageMenuAccessibilityActions(besidesReplyOn: content, requestMenu: isInteractive ? requestMenu : nil)
    }

    private func requestMenu(_ mode: ContextMenuMode) {
        guard isInteractive, content.canPresentMenu(mode) else { return }
        menuRequest = mode
    }

    enum Layout {
        static let listInset: CGFloat = 10
        static let cardPadding: CGFloat = 14
        static let cornerRadius: CGFloat = 18
        static let sectionSpacing: CGFloat = 10
        static let headerSpacing: CGFloat = 10
        static let headerTextSpacing: CGFloat = 2
        static let mediaMinHeight: CGFloat = 50
        static let mediaMaxHeight: CGFloat = 300
        static let mediaCornerRadius: CGFloat = 12
        static let actionHorizontalPadding: CGFloat = 8
        static let actionHeight: CGFloat = 44
        static let cardSpacing: CGFloat = 10
        static let shownReaders = 8
    }
}

private struct FeedActionLabel: View {
    let title: String
    let symbol: String
    var color = Color.conversationSecondaryText

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.medium))
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, FeedPostView.Layout.actionHorizontalPadding)
            .frame(minHeight: FeedPostView.Layout.actionHeight)
            .contentShape(Rectangle())
    }
}

private struct LikeButton: View {
    @ObservedObject var reactions: ReactionsContainerModel
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            FeedActionLabel(title: L10n.Feed.like,
                            symbol: reactions.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup",
                            color: reactions.isLiked ? .jami : .conversationSecondaryText)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(reactions.isLiked ? .isSelected : [])
    }
}
