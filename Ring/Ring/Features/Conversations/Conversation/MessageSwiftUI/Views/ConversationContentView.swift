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

struct Flipped: ViewModifier {
    func body(content: Content) -> some View {
        content
            .rotationEffect(.radians(Double.pi))
            .scaleEffect(x: -1, y: 1, anchor: .center)
    }
}

extension View {
    func flipped() -> some View {
        modifier(Flipped())
    }
}

struct MessagePanelTopPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat?

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = value ?? nextValue()
    }
}

struct ConversationContentView: View {
    @ObservedObject var model: ConversationContentVM
    @ObservedObject var callBannerViewModel: CallBannerViewModel

    @SwiftUI.State private var envAppeared = false
    @SwiftUI.State private var isApplicationActive = UIApplication.shared.applicationState == .active

    init(model: ConversationContentVM) {
        self.model = model
        self.callBannerViewModel = model.callBannerViewModel
    }

    var body: some View {
        ZStack {
            MessagePaneView(model: model.messagePane) {
                if !model.typingIndicatorText.isEmpty {
                    TypingIndicatorView(
                        text: model.typingIndicatorText,
                        isApplicationActive: isApplicationActive
                    )
                    .id(model.typingIndicatorText)
                    .transition(.opacity)
                }
            } overlay: { fullBleedWidth in
                if model.shouldShowMap {
                    LocationSharingView(model: model, containerWidth: fullBleedWidth)
                }
                if model.isSyncing {
                    SyncingConversationView(model: model, isApplicationActive: isApplicationActive)
                }
                if callBannerViewModel.isVisible {
                    CallBannerView(viewModel: callBannerViewModel)
                }
            }
            if model.isTemporary {
                TemporaryConversationView(model: model, envAppeared: $envAppeared)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            isApplicationActive = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            isApplicationActive = false
        }
    }
}

// MARK: - Extracted Subviews

struct ConversationColorBackground: View {
    private struct Glow {
        let hueShift: CGFloat
        let peakOpacity: Double
        let center: UnitPoint
        let radiusScale: CGFloat
    }

    private static let glows = [
        Glow(hueShift: 0, peakOpacity: 0.1, center: UnitPoint(x: 0.15, y: 0.08), radiusScale: 0.85),
        Glow(hueShift: 60, peakOpacity: 0.08, center: UnitPoint(x: 0.92, y: 0.35), radiusScale: 0.77),
        Glow(hueShift: -60, peakOpacity: 0.07, center: UnitPoint(x: 0.25, y: 0.92), radiusScale: 0.85)
    ]

    private static let neutralChromaLimit: CGFloat = 0.08
    private static let darkestNeutralOnLight: CGFloat = 0.45
    private static let lightestNeutralOnDark: CGFloat = 0.88

    private static let falloffLocations: [Double] = [0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1]

    let color: UIColor

    @Environment(\.colorScheme)
    private var colorScheme

    private var drawsGlow: Bool {
        guard let oklab = OklabColor(color), oklab.chroma < Self.neutralChromaLimit else { return true }
        return colorScheme == .dark
            ? oklab.lightness <= Self.lightestNeutralOnDark
            : oklab.lightness >= Self.darkestNeutralOnLight
    }

    var body: some View {
        GeometryReader { proxy in
            let extent = max(proxy.size.width, proxy.size.height)
            ZStack {
                Color(UIColor.systemBackground)
                if drawsGlow {
                    ForEach(Self.glows.indices, id: \.self) { index in
                        gradient(for: Self.glows[index], extent: extent)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func falloff(at distance: Double) -> Double {
        pow(1 - distance * distance, 2)
    }

    private func gradient(for glow: Glow, extent: CGFloat) -> some View {
        let glowColor = Color(color.rotatingHue(by: glow.hueShift))
        return RadialGradient(stops: Self.falloffLocations.map { location in
                                  Gradient.Stop(color: glowColor.opacity(glow.peakOpacity * Self.falloff(at: location)),
                                                location: CGFloat(location))
                              },
                              center: glow.center,
                              startRadius: 0,
                              endRadius: extent * glow.radiusScale)
    }
}

private struct TypingIndicatorView: View {
    private static let animationInterval: TimeInterval = 0.5

    let text: String
    let isApplicationActive: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: Self.animationInterval, paused: !isApplicationActive)) { context in
            let dotCount = Int(context.date.timeIntervalSinceReferenceDate / Self.animationInterval) % 4
            HStack {
                Text("\(text)\(String(repeating: ".", count: dotCount))")
                    .font(.footnote)
                    .foregroundColor(.conversationSecondaryText)
                Spacer()
            }
        }
        .flipped()
        .padding(.horizontal)
        .padding(.vertical, 5)
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

private struct TemporaryConversationView: View {
    @ObservedObject var model: ConversationContentVM
    @Binding var envAppeared: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sizeCategory) private var sizeCategory

    private let emptyStateSpacing: CGFloat = 16
    private var textHorizontalPadding: CGFloat {
        sizeCategory.isAccessibilityCategory ? 16 : 48
    }

    var body: some View {
        let buttonIconSpacing: CGFloat = 6
        let buttonIconSize: CGFloat = 18
        let buttonVPadding: CGFloat = 10
        let factory = model.messagePane.timeline.makeAvatarFactory()
        ZStack {
            ConversationColorBackground(color: model.messagePane.color)
            VStack(spacing: emptyStateSpacing) {
                Spacer()
                Group {
                    if let jamiId = model.firstParticipantJamiId {
                        AvatarSwiftUIView(source: factory.provider(for: jamiId, size: .conversationInfo80))
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 80))
                            .foregroundColor(Color.jami)
                            .accessibilityHidden(true)
                    }
                }
                .scaleEffect(envAppeared ? 1.0 : 0.85)
                .opacity(envAppeared ? 1.0 : 0.0)
                .onAppear {
                    if reduceMotion {
                        envAppeared = true
                    } else {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) {
                            envAppeared = true
                        }
                    }
                }
                .onDisappear {
                    envAppeared = false
                }
                Text(L10n.Conversation.notContactLabel(model.displayNameForTemporary))
                    .font(.footnote)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, textHorizontalPadding)
                Button(action: {
                    model.sendRequest()
                }, label: {
                    HStack(spacing: buttonIconSpacing) {
                        Image(systemName: "paperplane.fill")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: buttonIconSize, height: buttonIconSize)
                            .foregroundColor(.jami)
                            .accessibilityHidden(true)
                        Text(L10n.Conversation.sendInvitationButton)
                            .font(.callout)
                            .foregroundColor(Color(UIColor.label))
                    }
                    .padding(.horizontal)
                    .padding(.vertical, buttonVPadding)
                    .background(Color.jamiTertiaryControl)
                    .cornerRadius(12)
                })
                .accessibilityIdentifier(ConversationAccessibilityIdentifiers.sendInvitationButton)
                Spacer()
                Spacer()
            }
        }
        .contentShape(Rectangle())
    }
}

private struct SyncingConversationView: View {
    private static let animationInterval: TimeInterval = 0.5

    @ObservedObject var model: ConversationContentVM
    let isApplicationActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sizeCategory) private var sizeCategory

    private let emptyStateSpacing: CGFloat = 16
    private var textHorizontalPadding: CGFloat {
        sizeCategory.isAccessibilityCategory ? 16 : 48
    }

    var body: some View {
        let textSpacing: CGFloat = 7
        let dotSize: CGFloat = 7
        let dotSpacing: CGFloat = 6
        let dotsPadding: CGFloat = 4
        let dotOpacities: [Double] = [1.0, 0.55, 0.25]
        VStack(spacing: emptyStateSpacing) {
            Spacer()
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 40))
                .foregroundColor(Color.jami)
                .accessibilityHidden(true)
            VStack(spacing: textSpacing) {
                Text(L10n.Conversation.syncingTitle)
                    .font(.body.weight(.semibold))
                    .foregroundColor(Color(UIColor.label))
                Text(model.syncMessage)
                    .font(.footnote)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, textHorizontalPadding)
            TimelineView(
                .animation(
                    minimumInterval: Self.animationInterval,
                    paused: !isApplicationActive || reduceMotion
                )
            ) { context in
                let syncPhase = Int(context.date.timeIntervalSinceReferenceDate / Self.animationInterval) % 3
                HStack(spacing: dotSpacing) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(Color.jami)
                            .frame(width: dotSize, height: dotSize)
                            .opacity(reduceMotion ? 1.0 : dotOpacities[(index - syncPhase + 3) % 3])
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: syncPhase)
                    }
                }
            }
            .accessibilityHidden(true)
            .padding(.top, dotsPadding)
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ConversationColorBackground(color: model.messagePane.color))
        .contentShape(Rectangle())
    }
}

struct ScrollToLatestButton: View {
    static let tapTargetSize: CGFloat = 44
    private static let circleSize: CGFloat = 40
    static let visualInset: CGFloat = (tapTargetSize - circleSize) / 2

    let newMessagesCount: Int
    let conversationColor: UIColor
    let action: () -> Void

    private let chevronSize: CGFloat = 17
    private let badgeOffset: CGFloat = 6
    private let badgeMinSize: CGFloat = 18
    private let badgeHorizontalPadding: CGFloat = 5

    private var palette: UIColor.MessageBubblePalette {
        .palette(for: conversationColor)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.down")
                .font(.system(size: chevronSize, weight: .medium))
                .foregroundColor(Color(palette.receivedControl))
                .frame(width: Self.circleSize, height: Self.circleSize)
                .messagePanelGlass(in: Circle(), instantTransition: true)
                .overlay(alignment: .topTrailing) {
                    if newMessagesCount > 0 {
                        badge
                            .offset(x: badgeOffset, y: -badgeOffset)
                    }
                }
                .frame(width: Self.tapTargetSize, height: Self.tapTargetSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.Accessibility.scrollToLatestMessage)
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        switch newMessagesCount {
        case 0: return ""
        case 1: return L10n.Accessibility.oneNewMessage
        default: return L10n.Accessibility.newMessagesCount(newMessagesCount)
        }
    }

    private var badge: some View {
        Text(verbatim: String(newMessagesCount))
            .font(Font.caption2.weight(.semibold).monospacedDigit())
            .foregroundColor(Color(palette.sentText))
            .padding(.horizontal, badgeHorizontalPadding)
            .frame(minWidth: badgeMinSize, minHeight: badgeMinSize)
            .background(Capsule().fill(Color(palette.sentBackground)))
    }
}
