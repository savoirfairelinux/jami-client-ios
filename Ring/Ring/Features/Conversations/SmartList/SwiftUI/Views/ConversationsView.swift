/*
 *  Copyright (C) 2024 Savoir-faire Linux Inc.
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

struct SwipeActionsModifier: ViewModifier {
    let conversation: ConversationRowVM
    let model: ConversationsViewModel
    @SwiftUI.State private var activeAction: ConversationDestructiveAction?

    func body(content: Content) -> some View {
        let actions = ConversationDestructiveAction.availableActions(for: conversation.conversation)

        return content
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                ForEach(actions) { action in
                    Button {
                        activeAction = action
                    } label: {
                        Label(action.swipeActionTitle(for: conversation.conversation),
                              systemImage: action.icon(for: conversation.conversation))
                    }
                    .tint(tint(for: action))
                }
            }
            .alert(item: $activeAction, content: alertForAction)
    }

    private func tint(for action: ConversationDestructiveAction) -> Color {
        switch action {
        case .blockContact:
            return .jamiFailure
        case .removeContact:
            return .jamiWarning
        case .removeConversation:
            return Color(.systemGray)
        }
    }

    private func alertForAction(_ action: ConversationDestructiveAction) -> Alert {
        Alert(
            title: Text(action.title(for: conversation.conversation)),
            message: Text(action.confirmationMessage(for: conversation.conversation)),
            primaryButton: .destructive(Text(action.confirmationButtonTitle(for: conversation.conversation))) {
                model.performDestructiveAction(action, row: conversation)
            },
            secondaryButton: .cancel()
        )
    }
}

extension View {
    func conditionalSmartListSwipeActions(conversation: ConversationRowVM, model: ConversationsViewModel) -> some View {
        self.modifier(SwipeActionsModifier(conversation: conversation, model: model))
    }
}

struct ConversationsView: View {
    @ObservedObject var model: ConversationsViewModel
    let stateEmitter: ConversationStatePublisher
    var body: some View {
        ForEach(model.filteredConversations) { [weak model] conversation in
            if let model = model {
                Button(action: { [weak conversation, weak model] in
                    guard let conversation = conversation, let model = model else { return }
                    model.showConversation(withRow: conversation,
                                           publisher: stateEmitter)
                }, label: {
                    // withSeparator: false — the in-content Divider() slides with the
                    // row during a swipe (native separators stay pinned), which makes
                    // the swipe reveal jumpy. Separator is handled by the List instead.
                    ConversationRowView(model: conversation, withSeparator: false,
                                        marksFeeds: model.listsEveryCategory)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                })
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.isSelected(conversation) ? .isSelected : [])
                .conditionalSmartListSwipeActions(conversation: conversation, model: model)
                .listRowInsets(ContactRowLayout.insets)
                .listRowBackground(rowBackground(isSelected: model.isSelected(conversation)))
                .conversationRowSeparator(isFirstRow: conversation.id == model.filteredConversations.first?.id)
            }
        }
        .navigationBarBackButtonHidden(true)
    }

    @ViewBuilder
    private func rowBackground(isSelected: Bool) -> some View {
        if isSelected {
            SelectedRowPlate()
        } else {
            Color.clear
        }
    }
}

struct TempConversationsView: View {
    @ObservedObject var model: ConversationsViewModel
    let state: ConversationStatePublisher
    var body: some View {
        if let conversation = model.temporaryConversation {
            ConversationRowView(model: conversation, withSeparator: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { [weak conversation, weak model] in
                    guard let conversation = conversation, let model = model else { return }
                    model.showConversation(withRow: conversation,
                                           publisher: state)
                }
                .transition(.opacity)
                .accessibilityIdentifier(SmartListAccessibilityIdentifiers.temporaryConversationRow)
        }
    }
}

struct JamsSearchResultView: View {
    @ObservedObject var model: ConversationsViewModel
    let state: ConversationStatePublisher
    var body: some View {
        ForEach(model.jamsSearchResult) { conversation in
            ConversationRowView(model: conversation, withSeparator: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { [weak conversation, weak model] in
                    guard let conversation = conversation, let model = model else { return }
                    model.showConversation(withRow: conversation,
                                           publisher: state)
                }
                .transition(.opacity)
        }
    }
}

struct ActiveCallIndicator: View {
    @SwiftUI.State private var isAnimating = false

    var body: some View {
        Image(systemName: "phone")
            .font(.system(size: 18, weight: .semibold))
            .foregroundColor(.jami)
            .padding(.horizontal)
            .opacity(isAnimating ? 0.4 : 1.0)
            .onAppear {
                withAnimation(Animation.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                    isAnimating = true
                }
            }
    }
}

struct ConversationRowView: View {
    @ObservedObject var model: ConversationRowVM
    var withSeparator: Bool = true
    var marksFeeds: Bool = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ZStack(alignment: .bottomTrailing) {
                    AvatarSwiftUIView(source: model.avatarProvider)
                    presenceIndicator
                }
                Spacer()
                    .frame(width: ContactRowLayout.avatarSpacing)
                nameAndStatus
                Spacer()
                if model.hasIncomingCall {
                    ActiveCallIndicator()
                }
                if model.unreadMessages > 0 {
                    Text("\(model.unreadMessages)")
                        .fontWeight(.semibold)
                        .font(.footnote)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                        .foregroundColor(Color.unreadMessageText)
                        .background(Color.unreadMessageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .padding(.vertical, ContactRowLayout.verticalPadding)
            if withSeparator {
                Divider()
                    .padding(.leading, Constants.defaultAvatarSize)
            }
        }
        .accessibilityElement(children: /*@START_MENU_TOKEN@*/.ignore/*@END_MENU_TOKEN@*/)
        .accessibilityLabel(constreuctChatRowAccessibilityLabel())

    }

    private var nameAndStatus: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 4) {
                if marksFeeds && model.isFeed {
                    Image(systemName: ConversationProfileKind.feed.symbol)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Text(model.nameWithSuffix)
                    .fontWeight(model.unreadMessages > 0 ? .bold : .regular)
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }
            if model.isBlocked {
                Spacer()
                    .frame(height: 5)
                Text(L10n.Swarm.blocked)
                    .italic()
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            } else if !model.lastMessage.isEmpty {
                Spacer()
                    .frame(height: 5)
                HStack(alignment: .bottom, spacing: 4) {
                    // Comments move a feed up the list, so its post's date would look out of order.
                    if !model.isFeed {
                        Text(model.lastMessageDate + " -")
                            .fontWeight(.regular)
                            .font(.footnote)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                    }
                    Text( model.lastMessage)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            } else if model.isSyncing {
                Spacer()
                    .frame(height: 5)
                Text(L10n.Smartlist.inSynchronization)
                    .italic()
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            } else if !model.feedDescription.isEmpty {
                Spacer()
                    .frame(height: 5)
                Text(model.feedDescription)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var presenceIndicator: some View {
        Group {
            switch model.presence {
            case .connected:
                presenceCircle(color: Color.onlinePresence)
            case .available:
                presenceCircle(color: Color.availablePresence)
            default:
                EmptyView()
            }
        }
    }

    private func presenceCircle(color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 14, height: 14)
            .overlay(
                Circle().stroke(Color(UIColor.systemBackground), lineWidth: 2)
            )
            .offset(x: -1, y: -1)
    }

    private func constreuctChatRowAccessibilityLabel() -> String {
        var label = "\(model.name)"

        if marksFeeds && model.isFeed {
            label += ". " + L10n.Swarm.feed
        }

        if model.unreadMessages > 0 {
            label += ". " + L10n.Accessibility.conversationRowUnreadCount(model.unreadMessages)
        }

        if model.isBlocked {
            label += ". " + L10n.Accessibility.conversationRowBlocked
        } else if model.isSyncing {
            label += ". " + L10n.Accessibility.conversationRowSyncing
        } else if model.isFeed, !model.lastMessage.isEmpty {
            label += ". " + model.lastMessage
        } else if !model.lastMessage.isEmpty {
            label += ". " + L10n.Accessibility.conversationRowLastMessage(model.lastMessageDate) + ": \(model.lastMessage)"
        } else if !model.feedDescription.isEmpty {
            label += ". " + model.feedDescription
        }

        switch model.presence {
        case .connected:
            label += ". " + L10n.Accessibility.userPresenceOnline
        case .available:
            label += ". " + L10n.Accessibility.userPresenceAvailable
        default:
            break
        }

        return label
    }

}
