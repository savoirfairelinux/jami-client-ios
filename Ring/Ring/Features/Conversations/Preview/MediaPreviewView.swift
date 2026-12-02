/*
 *  Copyright (C) 2020-2026 Savoir-faire Linux Inc.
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

struct MediaPreviewView: View {
    @ObservedObject var overlayState: MediaPreviewPresenter

    var body: some View {
        GeometryReader { geometry in
            if let model = overlayState.model {
                switch model.content {
                case .image(let image):
                    ImagePreviewScreen(image: image, model: model, overlayState: overlayState, size: geometry.size)
                case .player(let player):
                    VideoPreviewScreen(player: player, model: model, overlayState: overlayState, size: geometry.size)
                }
            }
        }
        .ignoresSafeArea()
    }
}

struct MediaPreviewShell<Media: View, Controls: View>: View {
    @ObservedObject var model: MediaPreviewModel
    @ObservedObject var overlayState: MediaPreviewPresenter
    let size: CGSize
    @Binding var chromeVisible: Bool
    let allowsDismissDrag: Bool
    let menuActions: [MediaPreviewMenuAction]
    @ViewBuilder let media: (_ onTap: @escaping () -> Void) -> Media
    @ViewBuilder let controls: () -> Controls

    @StateObject private var keyboard = KeyboardFrameObserver()
    @SwiftUI.State private var bottomChromeHeight: CGFloat = 0
    @SwiftUI.State private var topChromeHeight: CGFloat = 0

    private let thumbnailCornerRadius: CGFloat = 15
    private let dismissThreshold: CGFloat = 120

    private var safeArea: UIEdgeInsets { UIWindow.currentSafeAreaInsets }

    private var isSettled: Bool {
        overlayState.isExpanded && !overlayState.isDismissing
    }

    private var showsReply: Bool { model.isReplying && isSettled }
    private var showsHeader: Bool { isSettled && (chromeVisible || model.isReplying) }
    private var showsBottomChrome: Bool { isSettled && chromeVisible && !model.isReplying }

    private var replyPanelBottom: CGFloat {
        max(overlayState.keyboardOverlap(for: keyboard.frame), safeArea.bottom) + 6
    }

    var body: some View {
        let usesFade = !overlayState.hasSourceFrame
        let screenRect = CGRect(origin: .zero, size: size)
        let targetRect = overlayState.isExpanded ? screenRect : (usesFade ? screenRect : overlayState.sourceFrame)
        let cornerRadius: CGFloat = (overlayState.isExpanded || usesFade) ? 0 : thumbnailCornerRadius
        let contentOpacity = usesFade ? (overlayState.isExpanded ? 1.0 : 0.0) : 1.0
        let bottomClip = max(0, size.height - overlayState.messagePanelTopY)

        ZStack {
            Color.black.opacity(overlayState.backgroundAlpha)
                .contentShape(Rectangle())
                .onTapGesture(perform: handleTap)
                .gesture(allowsDismissDrag && !model.isReplying ? dismissDrag : nil)

            media(handleTap)
                .frame(width: targetRect.width, height: targetRect.height)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .opacity(contentOpacity)
                .position(x: targetRect.midX, y: targetRect.midY)
                .gesture(allowsDismissDrag && !model.isReplying ? dismissDrag : nil)
                .if(!usesFade) { view in
                    view.mask(
                        VStack(spacing: 0) {
                            Color.clear.frame(height: overlayState.isExpanded ? 0 : overlayState.navBarBottomY)
                            Color.black
                            Color.clear.frame(height: overlayState.isExpanded ? 0 : bottomClip)
                        }
                    )
                }

            if showsReply {
                Color.black.opacity(0.35)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: handleTap)
                    .transition(.opacity)
            }

            chrome
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            if showsReply, let actions = model.conversationActions {
                replyPanel(actions: actions)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .animation(MediaPreviewLayout.chromeAnimation, value: showsHeader)
        .animation(MediaPreviewLayout.chromeAnimation, value: showsBottomChrome)
        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: model.isReplying)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: model.isReacting)
        .overlay(toast)
        .onChange(of: model.saveSuccess, perform: savedStateChanged)
        .onChange(of: model.noTextFound, perform: noTextStateChanged)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.saveSuccess)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.noTextFound)
        .alert(isPresented: Binding<Bool>(
            get: { model.saveError != nil },
            set: { if !$0 { model.saveError = nil } }
        )) {
            Alert(
                title: Text(L10n.Conversation.errorSavingImage),
                message: Text(L10n.Conversation.errorSavingImageMessage),
                dismissButton: .default(Text(L10n.Global.ok))
            )
        }
        .alert(isPresented: $model.needsPhotoPermission) {
            Alert(
                title: Text(L10n.Alerts.noLibraryPermissionsTitle),
                message: Text(L10n.Conversation.photoAccessRequiredMessage),
                primaryButton: .default(Text(L10n.Actions.goToSettings)) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                },
                secondaryButton: .cancel(Text(L10n.Global.cancel))
            )
        }
        .sheet(item: $model.activeSheet) { sheet in
            MediaPreviewSheetContent(sheet: sheet)
        }
        .onChange(of: overlayState.isExpanded) { expanded in
            guard expanded else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard overlayState.isExpanded && !overlayState.isDismissing else { return }
                chromeVisible = true
            }
        }
        .onChange(of: model.isReplying || model.isShowingText) { acceptsKeyboard in
            overlayState.setAcceptsKeyboard(acceptsKeyboard)
        }
        .onChange(of: model.activeSheet?.id) { sheetID in
            if sheetID != nil {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    chromeVisible = false
                }
            } else {
                chromeVisible = true
            }
        }
    }

    // MARK: - Chrome

    @ViewBuilder private var chrome: some View {
        ZStack {
            VStack(spacing: 0) {
                if showsHeader {
                    MediaPreviewScrim(edge: .top, chromeHeight: topChromeHeight)
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if showsBottomChrome {
                    MediaPreviewScrim(edge: .bottom, chromeHeight: bottomChromeHeight)
                        .transition(.opacity)
                }
            }
            VStack(spacing: 0) {
                if showsHeader {
                    topChrome
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if showsBottomChrome {
                    bottomChrome
                        .transition(.opacity)
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private var reactionsSummaryMaxWidth: CGFloat {
        size.width - 2 * (MediaPreviewLayout.sideInset + MediaPreviewLayout.control + MediaPreviewLayout.headerSpacing)
    }

    private var topChrome: some View {
        VStack(spacing: MediaPreviewLayout.reactionsTopSpacing) {
            MediaPreviewHeader(title: model.title,
                               subtitle: model.subtitle,
                               menuActions: menuActions,
                               onClose: close)
            if showsBottomChrome, let reactions = model.reactions {
                MediaPreviewReactionsSummary(reactions: reactions, maxWidth: reactionsSummaryMaxWidth)
                    .transition(.opacity)
            }
        }
        .padding(.top, safeArea.top)
        .background(GeometryReader { proxy in
            Color.clear.preference(key: MediaPreviewTopChromeHeightKey.self,
                                   value: proxy.frame(in: .global).maxY)
        })
        .onPreferenceChange(MediaPreviewTopChromeHeightKey.self) { topChromeHeight = $0 }
    }

    private var bottomChrome: some View {
        VStack(spacing: MediaPreviewLayout.bottomStackSpacing) {
            controls()
            reactionsArea
            MediaPreviewActionCapsule(model: model)
        }
        .padding(.horizontal, MediaPreviewLayout.sideInset)
        .padding(.bottom, max(safeArea.bottom + MediaPreviewLayout.capsuleBottomOffset, 12))
        .background(GeometryReader { proxy in
            Color.clear.preference(key: MediaPreviewBottomChromeHeightKey.self,
                                   value: size.height - proxy.frame(in: .global).minY)
        })
        .onPreferenceChange(MediaPreviewBottomChromeHeightKey.self) { bottomChromeHeight = $0 }
    }

    @ViewBuilder private var reactionsArea: some View {
        if model.isReacting, let choices = model.reactionChoices {
            MediaPreviewReactionPicker(choices: choices,
                                       maxWidth: size.width - 2 * MediaPreviewLayout.sideInset,
                                       onPick: { emoji in
                                           playReactionHaptic()
                                           model.react(emoji)
                                       })
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }

    // MARK: - Reply

    private func replyPanel(actions: MediaPreviewConversationActions) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            MediaReplyPanel(model: model,
                            panel: actions.replyPanel,
                            voiceRecording: actions.replyVoiceRecording,
                            onSent: replySent)
                .padding(.horizontal, 6)
                .padding(.bottom, replyPanelBottom)
        }
        .frame(maxWidth: 600)
        .frame(width: size.width, height: size.height)
        .animation(.easeOut(duration: keyboard.animationDuration), value: keyboard.frame)
        .transition(.move(edge: .bottom))
    }

    private func replySent() {
        let model = self.model
        model.finishReply()
        overlayState.closeImmediately(then: model.showLatestMessage)
    }

    // MARK: - Interaction

    private var dismissDrag: some Gesture {
        DragGesture()
            .onEnded { value in
                let translation = value.translation.height
                let predicted = value.predictedEndTranslation.height
                if abs(translation) > dismissThreshold || abs(predicted) > 800 {
                    close()
                }
            }
    }

    func handleTap() {
        if model.isReplying {
            hideKeyboard()
            model.cancelReply()
            return
        }
        if model.isReacting {
            model.isReacting = false
            return
        }
        if model.isShowingText {
            model.isShowingText = false
            return
        }
        chromeVisible.toggle()
    }

    private func close() {
        chromeVisible = false
        overlayState.dismiss()
    }

    // MARK: - Toast

    @ViewBuilder private var toast: some View {
        if model.saveSuccess {
            MediaPreviewToast(systemName: "checkmark", text: L10n.Conversation.imageSaved)
                .transition(.scale.combined(with: .opacity))
        } else if model.noTextFound {
            MediaPreviewToast(systemName: "text.viewfinder", text: L10n.MediaPreview.noTextFound)
                .transition(.scale.combined(with: .opacity))
        }
    }

    private func savedStateChanged(_ success: Bool) {
        guard success else { return }
        showToast(L10n.Conversation.imageSaved) { model.saveSuccess = false }
    }

    private func noTextStateChanged(_ noText: Bool) {
        guard noText else { return }
        showToast(L10n.MediaPreview.noTextFound) { model.noTextFound = false }
    }

    private func showToast(_ announcement: String, hide: @escaping @MainActor () -> Void) {
        UIAccessibility.post(notification: .announcement, argument: announcement)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            hide()
        }
    }
}

// MARK: - Menu actions

extension MediaPreviewModel {
    func menuActions(includesLiveText: Bool = false, onDelete: @escaping () -> Void) -> [MediaPreviewMenuAction] {
        var actions = [MediaPreviewMenuAction]()
        if canSave {
            actions.append(MediaPreviewMenuAction(title: L10n.Global.save, systemName: "square.and.arrow.down", handler: save))
        }
        if isImagePreview {
            actions.append(MediaPreviewMenuAction(title: L10n.Global.copy, systemName: "doc.on.doc", handler: copy))
        }
        if includesLiveText && isImagePreview && !isLiveTextRequested {
            actions.append(MediaPreviewMenuAction(title: L10n.MediaPreview.liveText, systemName: "text.viewfinder", handler: requestLiveText))
        }
        if canDelete {
            actions.append(MediaPreviewMenuAction(title: L10n.Actions.deleteAction, systemName: "trash", isDestructive: true, handler: onDelete))
        }
        return actions
    }
}

enum MediaPreviewDeleteConfirmation {
    static func present(onConfirm: @escaping () -> Void) {
        guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first else { return }
        let overlayWindow = scene.windows
            .filter { !$0.isHidden }
            .sorted { $0.windowLevel.rawValue > $1.windowLevel.rawValue }
            .first
        guard var topVC = overlayWindow?.rootViewController else { return }
        while let presented = topVC.presentedViewController {
            topVC = presented
        }
        let alert = UIAlertController(title: L10n.Global.deleteMessage, message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L10n.Actions.deleteAction, style: .destructive) { _ in onConfirm() })
        alert.addAction(UIAlertAction(title: L10n.Global.cancel, style: .cancel))
        topVC.present(alert, animated: true)
    }
}

extension MediaPreviewPresenter {
    func deleteAndDismiss(_ model: MediaPreviewModel) {
        MediaPreviewDeleteConfirmation.present { [weak self] in
            model.delete()
            self?.hasSourceFrame = false
            self?.dismiss()
        }
    }
}

// MARK: - Layout keys

private struct MediaPreviewBottomChromeHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct MediaPreviewTopChromeHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Keyboard

final class KeyboardFrameObserver: ObservableObject {
    @Published private(set) var frame: CGRect = .zero
    private(set) var animationDuration: Double = 0.25
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification,
                                                          object: nil, queue: .main) { [weak self] notification in
            self?.update(with: notification)
        }
    }

    deinit {
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func update(with notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.frame != frame else { return }
            if let duration = duration, duration > 0 {
                self.animationDuration = duration
            }
            self.frame = frame
        }
    }
}

// MARK: - Toast

private struct MediaPreviewToast: View {
    let systemName: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemName)
                .font(.subheadline.weight(.semibold))
            Text(text)
                .font(.subheadline.weight(.medium))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .frame(height: 40)
        .mediaPreviewGlass(in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sheet Content

private struct MediaPreviewSheetContent: View {
    let sheet: MediaPreviewSheet

    var body: some View {
        switch sheet {
        case .share(let url):
            ShareSheet(activityItems: [url])
        case .forward(let injectionBag, let callback):
            ForwardContactPicker(injectionBag: injectionBag, callback: callback)
        }
    }
}

// MARK: - Forward Contact Picker (wraps existing ContactPickerView)

private struct ForwardContactPicker: View {
    @StateObject private var viewModel: ContactPickerViewModel
    @Environment(\.presentationMode)
    private var presentationMode
    private let callback: ([String]) -> Void

    init(injectionBag: InjectionBag, callback: @escaping ([String]) -> Void) {
        self.callback = callback
        _viewModel = StateObject(wrappedValue: ContactPickerViewModel(with: injectionBag))
    }

    var body: some View {
        ContactPickerView(
            viewModel: viewModel,
            onDismissed: nil
        )
        .onAppear {
            viewModel.type = .forConversation
            viewModel.conversationSelectedCB = { selected in
                callback(selected)
            }
            viewModel.bind()
        }
    }
}
