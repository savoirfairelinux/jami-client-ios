/*
 * Copyright (C) 2022-2025 Savoir-faire Linux Inc.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
 */

import SwiftUI
import RxSwift

struct PlayerSwiftUI: View {
    @ObservedObject var model: MessageContentVM
    var player: PlayerViewModel
    let onLongGesture: () -> Void
    var ratio: CGFloat = 1
    var withControls: Bool
    var customCornerRadius: CGFloat = 0
    private var mediaCornerRadius: CGFloat? {
        customCornerRadius == 0 ? nil : customCornerRadius
    }
    var messageTime: String?
    @Environment(\.colorScheme)
    var colorScheme
    @Environment(\.drawsMessageBubble)
    private var drawsMessageBubble

    var body: some View {
        ZStack(alignment: .center) {
            if colorScheme == .dark && player.hasVideo.value {
                model.borderColor
                    .frame(width: model.playerWidth * ratio + 2, height: model.playerHeight * ratio + 2)
                    .modifier(MessageCornerRadius(model: model, radius: mediaCornerRadius))
            }
            PlayerView(viewModel: player, withControls: withControls,
                       onVideoTap: { frame, frameProvider in model.presentMediaPreview(sourceFrame: frame, sourceFrameProvider: frameProvider) },
                       onVideoLongPress: onLongGesture,
                       audioColors: drawsMessageBubble ? model.audioPlayerColors : model.audioPlayerColors.withoutBackground(),
                       messageTime: messageTime)
                .frame(height: model.playerHeight * ratio)
                .frame(width: model.playerWidth * ratio)
                .modifier(MessageCornerRadius(model: model, radius: mediaCornerRadius))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(player.pause.value ? L10n.Accessibility.audioPlayerPlay : L10n.Accessibility.audioPlayerPause)
        .accessibilityAddTraits(.isButton)
        .conditionalModifier(AccessibilityGestureModifier(action: togglePauseWithVoiceOver), apply: UIAccessibility.isVoiceOverRunning)
    }

    private func togglePauseWithVoiceOver() {
        if player.playbackFailed.value {
            UIAccessibility.post(notification: .announcement, argument: L10n.Accessibility.audioPlayerUnavailable)
        }
        player.togglePause()
    }
}

struct ImageOrGifView: View {
    @ObservedObject var message: MessageContentVM

    var image: UIImage
    let onLongGesture: () -> Void
    let minHeight: CGFloat
    let maxHeight: CGFloat
    var customCornerRadius: CGFloat = 0
    private var mediaCornerRadius: CGFloat? {
        customCornerRadius == 0 ? nil : customCornerRadius
    }

    var body: some View {
        Color.clear
            .aspectRatio(MessageContentVM.mediaAspectRatio(of: image.size), contentMode: .fit)
            .frame(minHeight: minHeight, maxHeight: maxHeight)
            .overlay(mediaContent.allowsHitTesting(false))
            .modifier(MessageCornerRadius(model: message, radius: mediaCornerRadius))
            .messageGesture(
                onLongPress: onLongGesture,
                onTap: { frame, frameProvider in message.presentMediaPreview(sourceFrame: frame, sourceFrameProvider: frameProvider) }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(message.accessibilityLabelValue)
            .accessibilityAddTraits([.isImage, .isButton])
    }

    @ViewBuilder
    private var mediaContent: some View {
        if message.isGifImage() {
            AnimatedImageView(image: image)
        } else {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        }
    }
}

private struct AnimatedImageView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            view.setContentHuggingPriority(.defaultLow, for: axis)
            view.setContentCompressionResistancePriority(.defaultLow, for: axis)
        }
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        if view.image !== image {
            view.image = image
        }
    }
}

struct MediaView: View {
    @ObservedObject var message: MessageContentVM
    let onLongGesture: () -> Void
    let minHeight: CGFloat
    let maxHeight: CGFloat
    let withPlayerControls: Bool
    let cornerRadius: CGFloat
    var messageTime: String?
    @Environment(\.messageBubbleNotch)
    private var notch

    var body: some View {
        if let player = self.message.player {
            PlayerSwiftUI(model: message, player: player, onLongGesture: onLongGesture, withControls: withPlayerControls, customCornerRadius: cornerRadius, messageTime: messageTime)
        } else if let image = message.finalImage {
            ImageOrGifView(message: message, image: image, onLongGesture: onLongGesture, minHeight: minHeight, maxHeight: maxHeight, customCornerRadius: cornerRadius)

        } else if let thumbnailSize = message.thumbnailSize {
            Color.clear
                .aspectRatio(MessageContentVM.mediaAspectRatio(of: thumbnailSize), contentMode: .fit)
                .frame(minHeight: minHeight, maxHeight: maxHeight)
                .background(thumbnailPlaceholder)
                .if(cornerRadius != 0) { $0.modifier(MessageCornerRadius(model: message, radius: cornerRadius)) }
                .messageGesture(onLongPress: onLongGesture)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(message.accessibilityLabelValue)
                .accessibilityAddTraits(.isImage)
        } else {
            DefaultTransferView(model: message, time: messageTime, onLongGesture: onLongGesture)
        }
    }

    @ViewBuilder private var thumbnailPlaceholder: some View {
        let fill = Color(UIColor.secondarySystemFill)
        if cornerRadius != 0 {
            fill
        } else if let notch = notch {
            GeometryReader { proxy in
                MessageBubbleShape(radius: message.cornerRadius, corners: message.corners,
                                   notch: MessageBubbleNotch.local(notch, in: proxy))
                    .fill(fill)
            }
        } else {
            MessageBubbleShape(radius: message.cornerRadius, corners: message.corners).fill(fill)
        }
    }
}

struct AccessibilityGestureModifier: ViewModifier {
    var action: () -> Void

    func body(content: Content) -> some View {
        content.onTapGesture {
            action() // Call the action when the gesture is detected
        }
    }
}
