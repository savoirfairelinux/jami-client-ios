/*
 *  Copyright (C) 2022 - 2026 Savoir-faire Linux Inc.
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
import UIKit
import Combine

private struct ComposerDepthPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat?

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = value ?? nextValue()
    }
}

// Kept out of the view's own state so keyboard and composer changes only
// update the views that read them, not the whole screen.
private final class ComposerLayout: ObservableObject {
    @Published var depth: CGFloat = 0
    var keyboardHeight: CGFloat = 0
}

private struct TimelineReader<Content: View>: View {
    @ObservedObject var timeline: MessageTimelineVM
    @ViewBuilder let content: (MessageTimelineVM) -> Content

    var body: some View {
        content(timeline)
    }
}

private struct ComposerDepthReader<Content: View>: View {
    @ObservedObject var layout: ComposerLayout
    let content: (CGFloat) -> Content

    var body: some View {
        content(layout.depth)
    }
}

/// A screen's messages with the composer under them, and the long-press menu
/// and media previews over them. With the contact blocked, a way to unblock
/// replaces the composer and stays on top; with the conversation ended, a way
/// to remove it. `listFooter` is drawn below the newest message and `overlay`
/// over the messages, below the unblock bar, with the width the screen spans.
struct MessagePaneView<ListFooter: View, Overlay: View>: View {
    @ObservedObject var model: MessagePaneVM
    // Not observed here: only the parts that show the timeline redraw when it changes.
    let timeline: MessageTimelineVM
    private let listFooter: () -> ListFooter
    private let overlay: (_ fullBleedWidth: CGFloat) -> Overlay
    private let messagesUnderPanelOverlap: CGFloat = -30
    private let scrollButtonGap: CGFloat = 8

    // context menu
    @SwiftUI.State private var contextMenuPresentingState: ContextMenuPresentingState = .none
    @SwiftUI.State private var currentSnapshot: UIImage?
    @SwiftUI.State private var screenHeight: CGFloat = 0
    @SwiftUI.State private var messageListWidth: CGFloat = 0
    @SwiftUI.State private var fullBleedWidth: CGFloat = 0
    @SwiftUI.State private var composerLayout = ComposerLayout()
    @SwiftUI.State private var isMessageBarFocused: Bool = false
    @SwiftUI.State private var keyboardWasActiveBeforeMenu: Bool = false

    @ObservedObject private var dimensionsManager = ScreenDimensionsManager.shared
    @StateObject private var mediaPreviewPresenter = MediaPreviewPresenter()

    init(model: MessagePaneVM,
         @ViewBuilder listFooter: @escaping () -> ListFooter,
         @ViewBuilder overlay: @escaping (_ fullBleedWidth: CGFloat) -> Overlay) {
        self.model = model
        self.timeline = model.timeline
        self.listFooter = listFooter
        self.overlay = overlay
    }

    private func listDepthBelowPanelOverlap(_ composerDepth: CGFloat) -> CGFloat {
        model.isBlocked ? 0 : max(0, composerDepth + messagesUnderPanelOverlap)
    }

    // The fade runs from just inside the composer's top edge to the bottom of the list,
    // which is the keyboard's top when it is shown.
    private func bottomFadeMask(composerDepth: CGFloat) -> some View {
        VStack(spacing: 0) {
            Color.clear
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: max(0, composerDepth - MessagePanelView.verticalInset))
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    var body: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .bottom) {
                messagesLayerView()
                if model.isBlocked {
                    EmptyView()
                } else if model.isConversationEnded {
                    EndedConversationView(model: model)
                        .reportsPanelTop()
                        .reportsComposerDepth(composerLayout)
                } else {
                    MessagePanelView(model: model.composer, voiceRecording: model.voiceRecording,
                                     isFocused: $isMessageBarFocused)
                        .reportsPanelTop()
                        .reportsComposerDepth(composerLayout)
                }
            }
            .background(
                ContextMenuSnapshotWindowCoordinator(
                    snapshot: currentSnapshot,
                    presentingState: contextMenuPresentingState,
                    model: timeline.contextMenuModel,
                    presentingStateBinding: $contextMenuPresentingState
                )
            )
            .onChange(of: dimensionsManager.adaptiveHeight) { newHeight in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    if screenHeight != newHeight && screenHeight != 0 {
                        screenHeight = newHeight
                        contextMenuPresentingState = .dismissed
                    }
                }
            }
            .onAppear(perform: {
                screenHeight = dimensionsManager.adaptiveHeight
            })
            .onChange(of: contextMenuPresentingState, perform: { state in
                contextMenuPresentingStateChanged(state)
            })
            .onReceive(Publishers.keyboardHeight) { height in
                composerLayout.keyboardHeight = height
            }
            overlay(fullBleedWidth)
            if model.isBlocked {
                BlockView(model: model)
            }
        }
        .background(ConversationColorBackground(color: model.color))
        .environment(\.avatarProviderFactory, timeline.makeAvatarFactory() as AvatarProviderFactory?)
        .onPreferenceChange(MessagePanelTopPreferenceKey.self) { value in
            if let top = value {
                mediaPreviewPresenter.messagePanelTopY = top
                model.composerTopY = top
            }
        }
        .onAppear {
            let presenter = mediaPreviewPresenter
            model.actionHandler.presentMediaPreview = { [weak presenter] model, frame, provider in
                presenter?.present(model: model, sourceFrame: frame, sourceFrameProvider: provider)
            }
            model.actionHandler.mediaPreviewPresentationHost = { [weak presenter] in
                presenter?.presentationHost
            }
        }
        .onChange(of: model.screenTapped, perform: { _ in
            /* We cannot use SwiftUI's onTapGesture here because it would
             interfere with the interactions of the buttons in the player view.
             Instead, we are using UITapGestureRecognizer from UIView.
             */
            if model.screenTapped {
                hideKeyboard()
                // reset to inital state
                model.screenTapped = false
            }
        })
    }

    private static func fullBleedWidth(of proxy: GeometryProxy) -> CGFloat {
        let windowInsets = UIWindow.currentSafeAreaInsets
        return proxy.size.width + windowInsets.left + windowInsets.right
    }

    private func messagesLayerView() -> some View {
        ZStack(alignment: .bottomTrailing) {
            MessageTimelineView(timeline: timeline, onLongPress: presentContextMenu) {
                ComposerDepthReader(layout: composerLayout) { depth in
                    Text("")
                        .padding(.top, listDepthBelowPanelOverlap(depth))
                }
                listFooter()
            }
            .overlay {
                TimelineReader(timeline: timeline) { timeline in
                    if timeline.showsEmptyFeed {
                        EmptyFeedView(composer: model.composer)
                    }
                }
            }
            .contextMenuActive(contextMenuPresentingState != .none)
            .environment(\.messageListWidth, messageListWidth)
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear {
                            messageListWidth = proxy.size.width
                            fullBleedWidth = Self.fullBleedWidth(of: proxy)
                        }
                        .onChange(of: proxy.size.width) { messageListWidth = $0 }
                        .onChange(of: Self.fullBleedWidth(of: proxy)) { fullBleedWidth = $0 }
                }
            )
            if !model.isBlocked {
                ComposerDepthReader(layout: composerLayout) { depth in
                    ConversationColorBackground(color: model.color)
                        .mask(bottomFadeMask(composerDepth: depth))
                        .allowsHitTesting(false)
                }
            }
            TimelineReader(timeline: timeline) { timeline in
                if !timeline.atTheBottom {
                    scrollToLatestView(timeline: timeline)
                }
            }
        }
        .ignoresSafeArea(.container, edges: model.isBlocked ? [] : .bottom)
    }

    private func presentContextMenu(frame: CGRect, message: MessageContainerModel, mode: ContextMenuMode) {
        if contextMenuPresentingState != .dismissed && contextMenuPresentingState != .none {
            return
        }
        guard let snapshot = captureKeyWindowSnapshot(erasingRect: frame) else { return }
        timeline.configureContextMenu(container: message, frame: frame, mode: mode)
        currentSnapshot = snapshot
        contextMenuPresentingState = .shouldPresent

        if composerLayout.keyboardHeight > 0 {
            keyboardWasActiveBeforeMenu = true
            isMessageBarFocused = false
            DispatchQueue.main.async {
                UIView.performWithoutAnimation {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
    }

    private func scrollToLatestView(timeline: MessageTimelineVM) -> some View {
        ComposerDepthReader(layout: composerLayout) { depth in
            TimelineReader(timeline: timeline) { timeline in
                ScrollToLatestButton(newMessagesCount: timeline.numberOfNewMessages, conversationColor: model.color) {
                    timeline.scrollToTheBottom()
                }
            }
            .padding(.trailing, MessagePanelView.horizontalInset - ScrollToLatestButton.visualInset)
            .padding(.bottom, listDepthBelowPanelOverlap(depth) - messagesUnderPanelOverlap - MessagePanelView.verticalInset + scrollButtonGap - ScrollToLatestButton.visualInset)
        }
        .transition(.asymmetric(insertion: .opacity, removal: .identity))
    }

    private func contextMenuPresentingStateChanged(_ state: ContextMenuPresentingState) {
        /*
         When the context menu is removed, we need to reopen
         the keyboard and reactivate the message bar if it was
         active before, except in cases where a selected action
         will trigger the keyboard itself. For example, actions
         like editing or replying to a message.
         */
        switch state {
        case .willDismissWithoutAction, .willDismissWithAction:
            if keyboardWasActiveBeforeMenu {
                isMessageBarFocused = true
                keyboardWasActiveBeforeMenu = false
            }
        case .willDismissWithTextEditingAction:
            keyboardWasActiveBeforeMenu = false
        case .dismissed:
            keyboardWasActiveBeforeMenu = false
            currentSnapshot = nil
            DispatchQueue.main.async {
                contextMenuPresentingState = .none
            }
        case .none, .shouldPresent:
            break
        }
    }
}

extension MessagePaneView where ListFooter == EmptyView, Overlay == EmptyView {
    init(model: MessagePaneVM) {
        self.init(model: model, listFooter: { EmptyView() }, overlay: { _ in EmptyView() })
    }
}

private struct EmptyFeedView: View {
    @ObservedObject var composer: MessagePanelVM

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: ConversationCategory.feeds.emptyStateSymbol)
                .font(.system(size: 40))
                .foregroundColor(.jami)
                .accessibilityHidden(true)
            Text(composer.isComposerAvailable ? L10n.Feed.noPostsWriteFirst : L10n.Feed.noPosts)
                .font(.subheadline)
                .foregroundColor(.conversationSecondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 48)
        .allowsHitTesting(false)
    }
}

private struct EndedConversationView: View {
    @ObservedObject var model: MessagePaneVM
    @SwiftUI.State private var isConfirmingRemoval = false

    var body: some View {
        VStack(spacing: 4) {
            VStack(spacing: 4) {
                Text(L10n.Swarm.conversationEnded)
                    .font(.subheadline.weight(.semibold))
                Text(L10n.Swarm.conversationEndedMessage)
                    .font(.footnote)
                    .foregroundColor(Color(UIColor.secondaryLabel))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Button(action: {
                isConfirmingRemoval = true
            }, label: {
                Text(model.removeConversationTitle)
                    .font(.callout)
                    .foregroundColor(Color(UIColor.label))
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                    .frame(minHeight: 44)
                    .background(Color.jamiTertiaryControl)
                    .cornerRadius(12)
            })
            .padding(.top, 12)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding()
        .messagePanelGlass(in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, MessagePanelView.horizontalInset)
        .padding(.vertical, MessagePanelView.verticalInset)
        .alert(isPresented: $isConfirmingRemoval) {
            Alert(title: Text(model.removeConversationTitle),
                  message: Text(model.removeConversationConfirmation),
                  primaryButton: .destructive(Text(model.removeConversationButtonTitle)) {
                    model.removeConversation()
                  },
                  secondaryButton: .cancel())
        }
    }
}

private struct BlockView: View {
    @ObservedObject var model: MessagePaneVM

    var body: some View {
        VStack {
            Text(L10n.Conversation.contactBlocked)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Button(action: {
                model.unblock()
            }, label: {
                HStack {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 18, height: 18)
                        .foregroundColor(.jami)
                    Text(L10n.AccountPage.unblockContact)
                        .foregroundColor(Color(UIColor.label))
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(Color.jamiTertiaryControl)
                .cornerRadius(12)
            })
        }
        .padding()
        .background(VisualEffect(style: .systemChromeMaterial, withVibrancy: false).allowsHitTesting(false))
        .background(VisualEffect(style: .systemThickMaterial, withVibrancy: true).allowsHitTesting(false))
    }
}

private extension View {
    func reportsPanelTop() -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: MessagePanelTopPreferenceKey.self,
                    value: proxy.frame(in: .global).minY
                )
            }
        )
    }

    func reportsComposerDepth(_ layout: ComposerLayout) -> some View {
        background(
            // Spans from the panel's top to the list's bottom.
            GeometryReader { proxy in
                Color.clear
                    .contentShape(Rectangle())
                    .preference(key: ComposerDepthPreferenceKey.self, value: proxy.size.height)
            }
            .ignoresSafeArea(.container, edges: .bottom)
        )
        .onPreferenceChange(ComposerDepthPreferenceKey.self) { depth in
            if let depth = depth, depth != layout.depth {
                layout.depth = depth
            }
        }
    }
}
