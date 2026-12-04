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

struct ComposerQuoteView: View {
    @ObservedObject var quote: MessageReplyTargetVM
    let title: String?
    let accent: Color
    let textColor: Color
    let containerCornerRadius: CGFloat
    let cancel: () -> Void

    private let containerInset: CGFloat = 6
    private let cardInset = EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
    private let closeIconSize: CGFloat = 26
    private let closeTargetSize: CGFloat = 44

    var body: some View {
        if let line = quote.line {
            HStack(spacing: 0) {
                ReplyQuoteFrame(accent: accent, isHighlighted: false, isTinted: false) {
                    ReplyQuoteLabel(title: title ?? quote.authorName, line: line, thumbnail: quote.thumbnail, accent: accent, textColor: textColor)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(cardInset)
                .background(RoundedRectangle(cornerRadius: containerCornerRadius - containerInset, style: .continuous)
                                .fill(Color(UIColor.tertiarySystemFill)))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel(line: line))
                closeButton
            }
            .padding(.top, containerInset)
            .padding(.leading, containerInset)
            .onAppear {
                quote.onQuoteAppear()
            }
        }
    }

    private var closeButton: some View {
        Button(action: cancel, label: {
            Image(systemName: "xmark")
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color(UIColor.secondaryLabel))
                .frame(width: closeIconSize, height: closeIconSize)
                .background(Circle().fill(Color(UIColor.tertiarySystemFill)))
                .frame(width: closeTargetSize, height: closeTargetSize)
                .contentShape(Rectangle())
        })
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.Global.cancel)
    }

    private func accessibilityLabel(line: ReplyQuoteLine) -> String {
        let heading = title ?? L10n.Conversation.inReplyTo + " " + quote.authorName
        return heading + ": " + line.text
    }
}

struct DraftAttachmentTile: View {
    let attachment: DraftAttachment
    static let cornerRadius: CGFloat = 10

    var body: some View {
        Color(UIColor.secondarySystemBackground)
            .aspectRatio(1, contentMode: .fit)
            .overlay(content)
            .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius))
            .contentShape(RoundedRectangle(cornerRadius: Self.cornerRadius))
    }

    @ViewBuilder private var content: some View {
        if let thumbnail = attachment.thumbnail {
            Image(uiImage: thumbnail)
                .resizable()
                .scaledToFill()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .clipped()
        } else {
            VStack(spacing: 4) {
                Image(systemName: attachment.kind == .video ? "film" : "doc")
                    .font(.title3)
                Text(attachment.displayName)
                    .font(.caption2)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .foregroundColor(Color(UIColor.secondaryLabel))
            .padding(4)
        }
    }
}

struct DraftAttachmentView: View {
    static let removeIconSize: CGFloat = 20
    static let compactRemoveTargetSize: CGFloat = 40
    static let removeTargetSize: CGFloat = 44
    static let removeOutset: CGFloat = 16

    let attachment: DraftAttachment
    var removeTargetSize = Self.removeTargetSize
    let remove: () -> Void

    private var removeInset: CGFloat {
        removeTargetSize - Self.removeIconSize - Self.removeOutset
    }

    var body: some View {
        DraftAttachmentTile(attachment: attachment)
            .overlay(statusOverlay)
            .overlay(removeButton, alignment: .topTrailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAction(named: L10n.Global.remove, remove)
    }

    @ViewBuilder private var statusOverlay: some View {
        switch attachment.status {
        case .loading:
            ProgressView()
        case .failed:
            DraftAttachmentFailureIcon()
        case .ready:
            EmptyView()
        }
    }

    private var removeButton: some View {
        Button(action: remove, label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: Self.removeIconSize))
                .foregroundStyle(Color(UIColor.systemBackground), Color(UIColor.label))
                .frame(width: Self.removeIconSize, height: Self.removeIconSize)
                .padding(EdgeInsets(top: Self.removeOutset, leading: removeInset,
                                    bottom: removeInset, trailing: Self.removeOutset))
                .contentShape(Rectangle())
        })
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.Global.remove)
        .padding(.top, -Self.removeOutset)
        .padding(.trailing, -Self.removeOutset)
    }

    private var accessibilityLabel: String {
        switch attachment.status {
        case .loading:
            return L10n.Accessibility.draftAttachmentLoading(attachment.displayName)
        case .failed:
            return L10n.Accessibility.draftAttachmentFailed(attachment.displayName)
        case .ready:
            return attachment.displayName
        }
    }
}

struct DraftAttachmentFailureIcon: View {
    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .font(.title3)
            .foregroundColor(Color(UIColor.systemRed))
    }
}

struct DraftAttachmentOverflowView: View {
    let overflow: DraftAttachmentOverflow
    @Environment(\.colorSchemeContrast)
    private var contrast

    var body: some View {
        DraftAttachmentTile(attachment: overflow.cover)
            .overlay(
                RoundedRectangle(cornerRadius: DraftAttachmentTile.cornerRadius)
                    .fill(Color(UIColor.black).opacity(contrast == .increased ? 0.7 : 0.5))
            )
            .overlay(label)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
    }

    private var label: some View {
        VStack(spacing: 2) {
            Text(L10n.Conversation.draftAttachmentsMore(overflow.count))
                .font(.title3.weight(.semibold))
                .foregroundColor(Color(UIColor.white))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if overflow.isLoading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: Color(UIColor.white)))
            } else if overflow.hasFailure {
                DraftAttachmentFailureIcon()
            }
        }
        .padding(4)
    }

    private var accessibilityLabel: String {
        let count = L10n.Accessibility.draftAttachmentsMore(overflow.count)
        if overflow.isLoading {
            return L10n.Accessibility.draftAttachmentLoading(count)
        }
        if overflow.hasFailure {
            return L10n.Accessibility.draftAttachmentFailed(count)
        }
        return count
    }
}

struct DraftAttachmentsView: View {
    @ObservedObject var model: MessagePanelVM
    let tileSize = DraftAttachment.thumbnailSize
    let spacing = DraftAttachmentView.removeOutset

    var body: some View {
        GeometryReader { proxy in
            strip(DraftAttachmentStrip(attachments: model.attachments,
                                       availableWidth: proxy.size.width - spacing,
                                       tileSize: tileSize,
                                       spacing: spacing))
                .padding(.top, spacing)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: tileSize + spacing)
    }

    private func strip(_ strip: DraftAttachmentStrip) -> some View {
        HStack(spacing: spacing) {
            ForEach(strip.visible) { attachment in
                DraftAttachmentView(attachment: attachment,
                                    removeTargetSize: DraftAttachmentView.compactRemoveTargetSize) {
                    model.removeAttachment(attachment)
                }
                .frame(width: tileSize, height: tileSize)
                .modifier(OpensAttachmentsReview { model.reviewAttachments(from: attachment) })
            }
            if let overflow = strip.overflow {
                DraftAttachmentOverflowView(overflow: overflow)
                    .frame(width: tileSize, height: tileSize)
                    .modifier(OpensAttachmentsReview { model.reviewAttachments(from: overflow.cover) })
            }
        }
    }
}

private struct OpensAttachmentsReview: ViewModifier {
    let open: () -> Void

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, open)
    }
}

struct DraftAttachmentsReviewView: View {
    @ObservedObject var model: MessagePanelVM
    let minimumTileSize: CGFloat = 96
    let spacing = DraftAttachmentView.removeOutset
    let inset: CGFloat = 20

    var body: some View {
        NavigationView {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: minimumTileSize, maximum: DraftAttachment.previewSize),
                                                 spacing: spacing)],
                              spacing: spacing) {
                        ForEach(model.attachments) { attachment in
                            DraftAttachmentView(attachment: attachment) {
                                model.removeAttachment(attachment)
                            }
                            .id(attachment.id)
                        }
                    }
                    .padding(inset)
                }
                .onAppear {
                    if let id = model.reviewedAttachmentId {
                        reader.scrollTo(id, anchor: .center)
                    }
                }
            }
            .navigationTitle(L10n.Conversation.draftAttachmentsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    closeButton
                }
            }
        }
        .navigationViewStyle(.stack)
        .modifier(ResizableSheetDetents())
    }

    @ViewBuilder private var closeButton: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close, action: model.endAttachmentsReview)
        } else {
            Button(L10n.Global.close, action: model.endAttachmentsReview)
        }
    }
}

private struct ResizableSheetDetents: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.presentationDetents([.medium, .large])
        } else {
            content
        }
    }
}

struct MessagePanelView: View {
    static let horizontalInset: CGFloat = 20
    static let verticalInset: CGFloat = 10

    @ObservedObject var model: MessagePanelVM
    @ObservedObject var voiceRecording: VoiceRecordingVM
    @Binding var isFocused: Bool
    @SwiftUI.State private var text: String = ""
    @SwiftUI.State private var textHeight: CGFloat = 42
    @SwiftUI.State private var bottomSafeAreaInset: CGFloat = ScreenDimensionsManager.shared.safeAreaInsets.bottom
    let defaultControlSize: CGFloat = 42
    let textContainerLeadingInset: CGFloat = 14
    let sendIconSize: CGFloat = 25

    private var buttonVisualSidePadding: CGFloat {
        (defaultControlSize - sendIconSize) / 2
    }

    private var compactTextInputInset: CGFloat {
        max(0, textContainerLeadingInset - buttonVisualSidePadding)
    }

    struct MessagePanelImageButton: View {
        let model: MessagePanelVM
        let systemName: String
        let width: CGFloat
        let height: CGFloat

        var body: some View {
            Image(systemName: systemName)
                .resizable()
                .font(Font.title.weight(.light))
                .imageScale(.small)
                .scaledToFit()
                .padding(.horizontal, 9)
                .padding(.top, 13)
                .padding(.bottom, 5)
                .frame(width: width, height: height)
                .foregroundColor(model.styling.secondaryTextColor)
        }
    }

    @ViewBuilder
    private func moreActionsButton() -> some View {
        Menu(content: menuContent, label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .light))
                .foregroundColor(model.styling.secondaryTextColor)
                .messagePanelControlBackground(size: defaultControlSize)
        })
        .accessibilityLabel(L10n.Accessibility.conversationShareMedia)
        .accessibilityRemoveTraits(.isButton)
        .disabled(model.messageToEdit != nil || voiceRecording.state != .idle)
    }

    @ViewBuilder
    private func composerField() -> some View {
        VStack(spacing: 0) {
            composerQuote()
            if !model.attachments.isEmpty {
                DraftAttachmentsView(model: model)
                    .padding(.leading, textContainerLeadingInset)
            }
            if voiceRecording.state == .idle {
                if model.canSendText || model.messageToEdit != nil {
                    messageTextRow()
                }
            } else {
                VoiceRecordingControls(model: voiceRecording)
            }
        }
        .messagePanelGlass(in: RoundedRectangle(cornerRadius: defaultControlSize / 2))
        .sheet(isPresented: $model.isReviewingAttachments) {
            DraftAttachmentsReviewView(model: model)
        }
    }

    @ViewBuilder
    private func composerQuote() -> some View {
        if let quote = model.quote {
            ComposerQuoteView(quote: quote,
                              title: model.messageToEdit == nil ? nil : L10n.Global.editMessage,
                              accent: model.quoteAccent,
                              textColor: model.styling.textColor,
                              containerCornerRadius: defaultControlSize / 2,
                              cancel: cancelQuote)
                .id(ObjectIdentifier(quote))
        }
    }

    private func cancelQuote() {
        if model.messageToEdit != nil {
            model.cancelEdit()
        } else {
            model.cancelReply()
        }
    }

    @ViewBuilder
    private func messageTextRow() -> some View {
        HStack(alignment: .center, spacing: 0) {
            UITextViewWrapper(
                withBackground: true,
                placeholder: model.placeholder,
                leadingInset: textContainerLeadingInset,
                trailingInset: compactTextInputInset,
                text: $text,
                isFocused: $isFocused,
                dynamicHeight: $textHeight
            )
            .frame(minHeight: textHeight, maxHeight: textHeight)
            .accessibilityLabel(L10n.Accessibility.conversationComposeMessage)
            .onChange(of: text) { _ in
                model.handleTyping(message: text)
            }

            sendEmojiButton()
                .padding(.trailing, compactTextInputInset)
        }
    }

    @ViewBuilder
    private func sendEmojiButton() -> some View {
        Button(action: {
            self.model.sendDraft(text: text)
            text = ""
        }, label: {
            ZStack {
                if model.isDraftEmpty(text: text) {
                    Text(model.defaultEmoji)
                        .font(.system(size: 26))
                        .bold()
                } else {
                    Image(systemName: "paperplane")
                        .resizable()
                        .frame(width: sendIconSize, height: sendIconSize)
                        .foregroundColor(model.styling.secondaryTextColor)
                }
            }
            .frame(width: defaultControlSize, height: defaultControlSize)
            .contentShape(Rectangle())
        })
        .buttonStyle(.plain)
        .disabled(model.isLoadingAttachments)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: text.isEmpty)
    }

    var body: some View {
        VStack(spacing: 0) {
            if let hint = voiceRecording.hint {
                VoiceRecordingHint(text: hint)
                    .padding(.top, Self.verticalInset)
            }

            if model.isComposerAvailable {
                Group {
                    if voiceRecording.state == .idle || model.quote != nil {
                        HStack(alignment: .bottom, spacing: textContainerLeadingInset) {
                            if model.hasMoreActions {
                                moreActionsButton()
                            }
                            composerField()
                        }
                    } else {
                        VoiceRecordingPanel(model: voiceRecording)
                    }
                }
                .padding(.top, Self.verticalInset)
                .padding(.bottom, isFocused || bottomSafeAreaInset == 0 ? Self.verticalInset : 0)
            } else if let readOnlyText = model.readOnlyText {
                Text(readOnlyText)
                    .font(.footnote)
                    .foregroundColor(.conversationSecondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Self.verticalInset)
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { bottomSafeAreaInset = proxy.safeAreaInsets.bottom }
                    .onChange(of: proxy.safeAreaInsets.bottom) { bottomSafeAreaInset = $0 }
            }
        )
        .onChange(of: model.isEdit) { _ in
            isFocused = model.isEdit
        }
        .onChange(of: model.messageToEdit?.message.id) { _ in
            text = model.messageToEdit?.content ?? ""
        }
        .padding(.horizontal, Self.horizontalInset)
    }

    private func menuContent() -> some View {
        Group {
            if model.canSendFiles {
                Button(action: {
                    voiceRecording.start()
                }, label: {
                    Label(L10n.Alerts.recordAudioMessage, systemImage: "mic")
                })
                Button(action: {
                    model.recordVideo()
                }, label: {
                    Label(MessagePanelState.recordVido.toString(), systemImage: MessagePanelState.recordVido.imageName())
                })
                Button(action: {
                    model.shareLocation()
                }, label: {
                    Label(MessagePanelState.shareLocation.toString(), systemImage: MessagePanelState.shareLocation.imageName())
                })
                Button(action: {
                    model.sendFile()
                }, label: {
                    Label(MessagePanelState.sendFile.toString(), systemImage: MessagePanelState.sendFile.imageName())
                })
                Button(action: {
                    model.openGalery()
                }, label: {
                    Label(MessagePanelState.openGalery.toString(), systemImage: MessagePanelState.openGalery.imageName())
                })
                Button(action: {
                    self.model.sendPhoto()
                }, label: {
                    Label(MessagePanelState.sendPhoto.toString(), systemImage: MessagePanelState.sendPhoto.imageName())
                })
                .accessibilityHint(L10n.Accessibility.conversationCameraHint)
            }

            if model.canCreateDocuments {
                Button(action: {
                    model.newCollabDocument()
                }, label: {
                    Label(MessagePanelState.newCollabDocument.toString(),
                          systemImage: MessagePanelState.newCollabDocument.imageName())
                })
            }
        }
    }
}

private struct MessagePanelGlass<S: Shape>: ViewModifier {
    let shape: S
    let instantTransition: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if instantTransition {
                content
                    .glassEffect(in: shape)
                    .glassEffectTransition(.identity)
            } else {
                content
                    .glassEffect(in: shape)
            }
        } else {
            content
                .background(VisualEffect(style: .systemThinMaterial, withVibrancy: false))
                .clipShape(shape)
                .overlay(shape.stroke(Color(UIColor.separator), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 1)
        }
    }
}

extension View {
    func messagePanelGlass<S: Shape>(in shape: S, instantTransition: Bool = false) -> some View {
        modifier(MessagePanelGlass(shape: shape, instantTransition: instantTransition))
    }

    func messagePanelControlBackground(size: CGFloat) -> some View {
        frame(width: size, height: size)
            .messagePanelGlass(in: Circle())
    }
}
