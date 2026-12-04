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
import MCEmojiPicker

enum ContextMenuPresentingState {
    case none
    case shouldPresent
    case willDismissWithoutAction
    case willDismissWithTextEditingAction
    case willDismissWithAction
    case dismissed
}

struct ContextMenuView: View {
    @SwiftUI.StateObject var model: ContextMenuVM
    @Binding var presentingState: ContextMenuPresentingState
    // animations
    @SwiftUI.State private var actionsScale: CGFloat = 0.00
    @SwiftUI.State private var messageScale: CGFloat = 1.00
    @SwiftUI.State private var messageShadow: CGFloat = 0.00
    @SwiftUI.State private var actionsOpacity: CGFloat = 0
    @SwiftUI.State private var backgroundOpacity: CGFloat = 0
    @SwiftUI.State private var messageOffsetDiff: CGFloat = 0
    @SwiftUI.State private var scrollViewHeight: CGFloat = 0
    @SwiftUI.State private var emojiBarOpacity: CGFloat = 0
    @SwiftUI.State private var messageOpacity: CGFloat = 1
    @SwiftUI.State private var scrollEnabled: Bool = false

    var body: some View {
        ZStack {
            GeometryReader { geo in
                let topOffset = max(0, model.messageFrame.origin.y + messageOffsetDiff - (model.isShortMsg && model.showsEmojiBar ? model.emojiBarHeight : 0))
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        // top spacing to position message at its original Y
                        Spacer()
                            .frame(height: topOffset)
                        Spacer()
                            .frame(height: model.defaultVerticalPadding)

                        // emoji picker if short message, otherwise see below
                        if model.isShortMsg {
                            if model.showsEmojiBar {
                                makeWithSpacers(elementForAlignment: makeEmojiBar())
                                    .frame(width: model.screenWidth, alignment: model.isOurMsg ? .trailing : .leading)
                                    .opacity(emojiBarOpacity)
                            }
                            Spacer()
                                .frame(height: model.emojiVerticalPadding)
                        }
                        // message + tappable area
                        HStack {
                            if !model.isOurMsg {
                                Spacer()
                                    .frame(width: model.incomingMessageMarginSize)
                            }
                            tappableMessageBody()
                                .opacity(messageOpacity)
                            if model.isOurMsg {
                                Spacer()
                                    .frame(width: model.outgoingMessageTrailingMargin)
                            }
                        }
                        .frame(width: model.screenWidth, alignment: model.isOurMsg ? .trailing : .leading)
                        // emoji bar below message for long messages
                        if !model.isShortMsg && model.showsEmojiBar {
                            Spacer()
                                .frame(height: model.defaultVerticalPadding)
                            makeWithSpacers(elementForAlignment: makeEmojiBar())
                                .frame(width: model.screenWidth, alignment: model.isOurMsg ? .trailing : .leading)
                                .opacity(emojiBarOpacity)
                        }
                        Spacer()
                            .frame(height: model.defaultVerticalPadding)

                        ZStack {
                            // actions (reply, fwd, etc.)
                            makeWithSpacers(elementForAlignment: makeMenuPanel()
                                                .opacity(actionsOpacity)
                                                .scaleEffect(actionsScale, anchor: model.actionsAnchor)
                                                .frame(width: model.menuSize.width)
                                                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.menuSize)
                            )
                            .frame(width: model.screenWidth, alignment: model.isOurMsg ? .trailing : .leading)
                        }
                        .frame(width: model.screenWidth, alignment: model.isOurMsg ? .trailing : .leading)
                    }
                    .padding(.trailing, 4)
                }
                .applyScrollDisabled(!scrollEnabled)
                .onChange(of: messageOffsetDiff) { _ in
                    updateScrollEnabled(availableHeight: geo.size.height)
                }
                .onAppear {
                    updateScrollEnabled(availableHeight: geo.size.height)
                }
            }
        }
        .background(makeBackground())
        .onTapGesture {
            animateDismiss(state: .willDismissWithoutAction)
        }
        .onChange(of: model.menuSize) { _ in
            guard presentingState == .shouldPresent else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                scrollViewHeight = model.messageHeight
                messageOffsetDiff = model.bottomOffset
            }
        }
        .onChange(of: model.listEmptied) { emptied in
            if emptied {
                animateDismiss(state: .willDismissWithAction)
            }
        }
        .onAppear(perform: {
            scrollViewHeight = model.messageFrame.height
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()

            withAnimation(.spring(response: 0.18, dampingFraction: 0.6, blendDuration: 0)) {
                messageScale = model.scaleMessageUp ? model.maxScaleFactor : 1.02
                messageShadow = 10
                backgroundOpacity = 0.3
            }

            withAnimation(.spring(response: 0.35, dampingFraction: 0.8, blendDuration: 0).delay(0.05)) {
                scrollViewHeight = model.messageHeight
                messageOffsetDiff = model.bottomOffset
            }

            withAnimation(.easeOut(duration: 0.2).delay(0.18)) {
                emojiBarOpacity = 1
                actionsOpacity = 1
            }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7, blendDuration: 0).delay(0.18)) {
                actionsScale = 1
            }
        })
        .edgesIgnoringSafeArea(.all)
    }

    /// Enable scrolling only when content exceeds available space.
    private func updateScrollEnabled(availableHeight: CGFloat) {
        let topOffset = max(0, model.messageFrame.origin.y + messageOffsetDiff - (model.isShortMsg && model.showsEmojiBar ? model.emojiBarHeight : 0))
        var contentHeight: CGFloat = topOffset + model.defaultVerticalPadding
        if model.showsEmojiBar {
            contentHeight += model.emojiBarHeight
        }
        if model.isShortMsg {
            contentHeight += model.emojiVerticalPadding + model.defaultVerticalPadding
        }
        contentHeight += scrollViewHeight
        contentHeight += model.menuSize.height
        let needs = contentHeight > availableHeight
        if needs != scrollEnabled {
            scrollEnabled = needs
        }
    }

    @ViewBuilder
    private var presentedMessage: some View {
        if let container = model.containerModel, model.subject == .feedPost {
            FeedPostView(container: container, isInteractive: false)
                .environment(\.avatarProviderFactory, model.avatarFactory)
        } else if let container = model.containerModel, case .feedComment(let postId) = model.subject {
            FeedCommentView(container: container, postId: postId, isInteractive: false)
                .environment(\.avatarProviderFactory, model.avatarFactory)
        } else if let container = model.containerModel, let content = model.contentVM {
            MessageBubbleView(messageModel: container, model: content, menuRequest: .constant(nil), onLongPress: { _, _, _ in })
        }
    }

    func tappableMessageBody() -> some View {
        ZStack {
            ScrollView {
                presentedMessage
                    .frame(
                        width: model.messageFrame.width,
                        height: model.messageFrame.height
                    )
            }
            .cornerRadius(model.menuCornerRadius)
            .scaleEffect(messageScale, anchor: model.messsageAnchor)
            .shadow(color: Color(model.shadowColor), radius: messageShadow)
            .frame(
                width: model.messageFrame.width,
                height: scrollViewHeight
            )
            // invisible tap area for accessibility
            Rectangle()
                .cornerRadius(model.menuCornerRadius)
                .scaleEffect(messageScale, anchor: model.messsageAnchor)
                .frame(
                    width: model.messageFrame.width,
                    height: scrollViewHeight
                )
                .onTapGesture {
                    animateDismiss(state: .willDismissWithoutAction)
                }
                .foregroundColor(Color.clear)
                .contentShape(Rectangle())
        }
    }

    func makeBackground() -> some View {
        let progress = backgroundOpacity / 0.3  // 0→1
        return ZStack {
            VisualEffect(style: .systemUltraThinMaterial, withVibrancy: false)
                .opacity(progress)
            Color.jami.opacity(progress * 0.1)
        }
        .edgesIgnoringSafeArea(.all)
    }

    @ViewBuilder
    func makeMenuPanel() -> some View {
        switch model.mode {
        case .actions:
            makeActions()
        case .reactions:
            makeReactions()
        case .editHistory:
            makeEditHistory()
        }
    }

    func makeEditHistory() -> some View {
        MessageEditHistoryView(versions: model.editHistory, highlightColor: Color(model.preferencesColor))
            .frame(height: model.menuSize.height)
            .enableNestedScrolling()
            .modifier(GlassModifier(shape: RoundedRectangle(cornerRadius: model.menuCornerRadius, style: .continuous)))
    }

    @ViewBuilder
    func makeReactions() -> some View {
        if let reactions = model.containerModel?.reactionsModel {
            ReactionsView(model: reactions,
                          localJamiId: model.currentJamiAccountId,
                          pendingRemovals: model.pendingReactionRemovals) { reactionId in
                model.removeReaction(id: reactionId)
                playReactionHaptic()
            }
            .frame(height: model.menuSize.height)
            .enableNestedScrolling()
            .environment(\.avatarProviderFactory, model.avatarFactory)
            .modifier(GlassModifier(shape: RoundedRectangle(cornerRadius: ReactionsView.cornerRadius, style: .continuous)))
        }
    }

    func makeActions() -> some View {
        VStack(spacing: 0) {
            Text(model.messageDateText)
                .font(.footnote)
                .foregroundColor(Color(UIColor.secondaryLabel))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, model.menuPadding)
                .padding(.vertical, model.messageDateVerticalPadding)
            Divider()
            ForEach(model.menuItems) { item in
                VStack(spacing: 0) {
                    Button {
                        if item == .editHistory {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                model.showEditHistory()
                            }
                            return
                        }
                        let shouldShowKeyboard = item == .copy || item == .deleteMessage
                        let state: ContextMenuPresentingState = shouldShowKeyboard ? .willDismissWithAction : .willDismissWithTextEditingAction
                        model.contentVM?.contextMenuSelect(item: item)
                        animateDismiss(state: state, delay: 0.1)
                    } label: {
                        HStack {
                            Text(model.title(of: item))
                                .font(.body)
                                .foregroundColor(item.isDestructive ? .red : Color(UIColor.label))
                            Spacer()
                            Image(systemName: item.image())
                                .foregroundColor(item.isDestructive ? .red : Color(UIColor.secondaryLabel))
                                .font(.body)
                                .frame(width: model.menuImageSize, alignment: .center)
                        }
                        .padding(.horizontal, model.menuPadding)
                        .frame(minHeight: model.itemHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(ContextMenuButtonStyle())
                    if model.menuItems.last != item {
                        Divider()
                            .padding(.leading, model.menuPadding)
                    }
                }
            }
        }
        .modifier(GlassModifier(shape: RoundedRectangle(cornerRadius: model.menuCornerRadius, style: .continuous), interactive: true))
    }

    func makeWithSpacers(elementForAlignment: some View) -> some View {
        HStack {
            if !model.isOurMsg {
                Spacer()
                    .frame(width: model.incomingMessageMarginSize)
            }
            elementForAlignment
            if model.isOurMsg {
                Spacer()
                    .frame(width: model.outgoingMessageTrailingMargin)
            }
        }
    }

    func makeEmojiBar() -> some View {
        EmojiBarView(cxModel: model, presentingState: $presentingState)
    }

    private func animateDismiss(state: ContextMenuPresentingState, delay: Double = 0.25) {
        presentingState = state
        model.isEmojiPickerPresented = false
        model.stopObserving()
        scrollEnabled = false
        withAnimation(Animation.easeOut(duration: 0.2)) {
            scrollViewHeight = model.messageFrame.height
            messageScale = 1
            actionsScale = 0
            actionsOpacity = 0
            messageShadow = 0
            backgroundOpacity = 0
            messageOffsetDiff = 0
            emojiBarOpacity = 0
            messageOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            presentingState = .dismissed
        }
    }
}

struct EmojiBarView: View {
    @ObservedObject var cxModel: ContextMenuVM
    @SwiftUI.State private var messageShadow: CGFloat = 0.00
    @SwiftUI.State private var emojiPaletteButtonOpacity: Double = 0
    @SwiftUI.State private var emojiPaletteButtonOffset: Double = -12
    @Binding var presentingState: ContextMenuPresentingState

    var emojipalette: some View {
        ZStack {
            Button(action: {
                cxModel.isEmojiPickerPresented.toggle()
            }) {
                Image(systemName: "plus.circle.fill")
                    .font(.largeTitle)
                    .foregroundColor(Color(cxModel.preferencesColor))
            }.emojiPicker(
                isPresented: $cxModel.isEmojiPickerPresented,
                selectedEmoji: $cxModel.selectedEmoji
            )
        }
        .padding(.trailing, 5)
        .opacity(emojiPaletteButtonOpacity)
        .offset(x: emojiPaletteButtonOffset)
        .onAppear(perform: {
            cxModel.selectedEmoji = ""
            withAnimation(.easeOut(duration: 0.3).delay(0.1), {
                emojiPaletteButtonOffset = 8
                emojiPaletteButtonOpacity = 1
            })
        })
        .onChange(of: cxModel.selectedEmoji) { newValue in
            if !newValue.isEmpty {
                cxModel.handleUpdatedReaction()
                playReactionHaptic()
                cxModel.isEmojiPickerPresented = false
                presentingState = .willDismissWithAction
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    presentingState = .dismissed
                }
            }
        }
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                // add the emojipalette button with a plus sign
                emojipalette
                // then add defaults/favorites
                ForEach(Array(cxModel.preferredUserReactions.enumerated()), id: \.element) { index, emoji in
                    EmojiBarItemView(
                        cxModel: cxModel,
                        emoji: emoji,
                        isActive: cxModel.localUserAuthoredReaction(emoji: emoji),
                        presentingState: $presentingState,
                        initialOpacity: 1.0,
                        delayIn: min(2.0, 0.03 * Double(index)),
                        initialRotation: Angle(degrees: 45)
                    )
                }
                // then add scrollable revokes not in the defaults
                ForEach(Array(cxModel.uniqueAuthoredReactions.enumerated()), id: \.element) { index, emoji in
                    EmojiBarItemView(
                        cxModel: cxModel,
                        emoji: emoji,
                        isActive: cxModel.localUserAuthoredReaction(emoji: emoji),
                        presentingState: $presentingState,
                        initialOpacity: 1.0,
                        delayIn: min(2.0, 0.03 * Double(index)),
                        initialRotation: Angle(degrees: 45)
                    )
                }
                Spacer().frame(width: 2)
            }
            .frame(height: cxModel.emojiBarHeight)
        }
        .frame(width: cxModel.emojiBarMaxWidth, height: cxModel.emojiBarHeight)
        .padding(.vertical, 1)
        .padding(.horizontal, cxModel.emojiBarHorizontalInset)
        .modifier(GlassModifier(shape: Capsule(), interactive: true))
        .shadow(color: Color(cxModel.shadowColor), radius: messageShadow)
        .onAppear(perform: {
            withAnimation(.easeOut(duration: 0.3)) {
                messageShadow = 2
            }
        })
    }
}

struct EmojiBarItemView: View {
    let cxModel: ContextMenuVM
    let emoji: String
    let isActive: Bool
    @Binding var presentingState: ContextMenuPresentingState
    let initialOpacity: CGFloat
    let delayIn: Double
    let initialRotation: Angle
    @SwiftUI.State private var elementOpacity: CGFloat = 0
    @SwiftUI.State private var elementRotation: Angle = Angle(degrees: 45)
    @SwiftUI.State private var enabledNotifierLength: CGFloat = 0
    @SwiftUI.State private var enabledNotifierHeight: CGFloat = 0
    @SwiftUI.State private var fontSize: CGFloat = 0.0

    var body: some View {
        VStack(alignment: .center) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: enabledNotifierLength, height: enabledNotifierHeight, alignment: .center)
            Text(verbatim: emoji)
                .font(.largeTitle)
                .opacity(elementOpacity)
                .rotationEffect(elementRotation)
                .padding(.horizontal, 8)
                .padding(.vertical, 1)
                .background(
                    // for adjusting the size of reactions in accordance with system font
                    GeometryReader { geometry in
                        Color.clear.onAppear {
                            self.fontSize = geometry.size.width
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.3, blendDuration: 0.9).delay(delayIn + 0.5)) {
                                self.enabledNotifierLength = round(12 + (fontSize / 6))
                                self.enabledNotifierHeight = round(0.5 + (fontSize / 24))
                            }
                        }
                    }
                )
            Rectangle()
                .fill(Color(cxModel.preferencesColor))
                .opacity(isActive ? elementOpacity : 0)
                .frame(width: enabledNotifierLength, height: enabledNotifierHeight, alignment: .center)
                .cornerRadius(8)
        }
        .simultaneousGesture(
            // handles adding or removing the reaction from the ReactionRow for the displayed message
            TapGesture().onEnded({ _ in
                cxModel.selectedEmoji = emoji
            }))
        .onAppear {
            elementOpacity = initialOpacity
            elementRotation = initialRotation
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6, blendDuration: 0.2).delay(delayIn)) {
                elementOpacity = 1
            }
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6, blendDuration: 0.3).delay(delayIn)) {
                elementRotation = Angle(degrees: initialRotation.degrees / -2)
            }
            withAnimation(.spring(response: 0.2, dampingFraction: 0.3, blendDuration: 0.5).delay(delayIn + 0.3)) {
                elementRotation = Angle(degrees: 0)
            }
        }
    }

}

func playReactionHaptic() {
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
}

// MARK: - scroll disable compatibility

private extension View {
    @ViewBuilder
    func applyScrollDisabled(_ disabled: Bool) -> some View {
        if #available(iOS 16.0, *) {
            self.scrollDisabled(disabled)
        } else {
            self
        }
    }

    @ViewBuilder
    func enableNestedScrolling() -> some View {
        if #available(iOS 16.0, *) {
            self.environment(\.isScrollEnabled, true)
        } else {
            self
        }
    }
}

// MARK: - view modifiers

private struct GlassModifier<S: Shape>: ViewModifier {
    let shape: S
    var interactive: Bool = false

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    interactive ? .regular.interactive() : .regular,
                    in: shape
                )
        } else {
            content
                .background(
                    ZStack {
                        VisualEffect(style: .systemUltraThinMaterial, withVibrancy: false)
                        Color.white.opacity(0.08)
                    }
                    .clipShape(shape)
                )
                .overlay(
                    shape
                        .stroke(Color.white.opacity(0.25), lineWidth: 0.5)
                )
                .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 6)
        }
    }
}

private struct ContextMenuButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color(UIColor.systemGray4).opacity(0.5) : Color.clear)
    }
}
