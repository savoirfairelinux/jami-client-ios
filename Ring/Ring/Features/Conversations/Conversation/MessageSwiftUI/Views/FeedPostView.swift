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
    var isInteractive = true
    var onLongPress: (_ frame: CGRect, _ message: MessageContainerModel, _ mode: ContextMenuMode) -> Void = { _, _, _ in }

    @Environment(\.avatarProviderFactory)
    private var avatarFactory: AvatarProviderFactory?
    @Environment(\.messageListWidth)
    private var messageListWidth
    @SwiftUI.State private var menuRequest: ContextMenuMode?
    @ScaledMetric(relativeTo: .subheadline)
    private var reactionsHeight = MessageReactionsCapsule.defaultHeight

    init(container: MessageContainerModel,
         isInteractive: Bool = true,
         onLongPress: @escaping (_ frame: CGRect, _ message: MessageContainerModel, _ mode: ContextMenuMode) -> Void = { _, _, _ in }) {
        self.container = container
        self.post = container.feedPost
        self.content = container.messageContent
        self.stack = container.stackViewModel
        self.isInteractive = isInteractive
        self.onLongPress = onLongPress
    }

    var body: some View {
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
            }
        }
        .padding(.horizontal, Layout.cardPadding)
        .padding(.top, Layout.cardPadding)
        .padding(.bottom, showsActionBar ? 0 : Layout.cardPadding)
        .background(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                        .fill(content.receivedBubbleColor))
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onChange(of: menuRequest) { mode in
                        guard let mode = mode else { return }
                        menuRequest = nil
                        onLongPress(proxy.frame(in: .global), container, mode)
                    }
            }
        )
        .onAppear {
            post.onAppear()
            content.onAppear()
        }
    }

    private var header: some View {
        HStack(spacing: Layout.headerSpacing) {
            if let factory = avatarFactory {
                AvatarSwiftUIView(source: factory.provider(for: post.authorJamiId, size: Constants.AvatarSize.medium40))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Layout.headerTextSpacing) {
                Text(post.username)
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
            MessageBubbleTextRenderer(textBody: post.textBody(for: content.content, linkColor: linkColor),
                                      font: .body)
                .foregroundColor(Color(UIColor.label))
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // From the shared palette: the text cache needs the same color object on every redraw.
    private var linkColor: UIColor {
        UIColor.MessageBubblePalette.palette(for: content.preferencesColor).receivedLink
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

    private var showsActionBar: Bool {
        isInteractive && (content.offersReply || commentCount > 0 || content.offersReaction)
    }

    private var actionBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                if content.offersReply || commentCount > 0 {
                    actionButton(title: commentTitle(count: commentCount), symbol: "bubble.left") {
                        content.contextMenuSelect(item: .reply)
                    }
                    .disabled(!content.offersReply)
                }
                if content.offersReaction {
                    actionButton(title: L10n.Feed.react, symbol: "face.smiling") {
                        requestMenu(.actions)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Layout.cardPadding - Layout.actionHorizontalPadding)
        }
        .padding(.horizontal, -Layout.cardPadding)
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

    private func actionButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.conversationSecondaryText)
                .padding(.horizontal, Layout.actionHorizontalPadding)
                .frame(minHeight: Layout.actionHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var menuAccessibilityActions: MessageMenuAccessibilityActions {
        // Commenting has its own button.
        let items = isInteractive && !content.messageDeleted ? content.menuItems.filter { $0 != .reply } : []
        return MessageMenuAccessibilityActions(items: items) { item in
            if item == .editHistory {
                requestMenu(.editHistory)
            } else {
                content.contextMenuSelect(item: item)
            }
        }
    }

    private func requestMenu(_ mode: ContextMenuMode) {
        guard isInteractive, !content.menuItems.isEmpty else { return }
        if mode == .actions && content.messageDeleted { return }
        if mode == .editHistory && !content.menuItems.contains(.editHistory) { return }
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
    }
}
