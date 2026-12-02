/*
 * Copyright (C) 2023-2025 Savoir-faire Linux Inc.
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
import Combine

protocol MeasuredWidthKey: PreferenceKey where Value == CGFloat {}

extension MeasuredWidthKey {
    static var defaultValue: CGFloat { 0 }

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    func measuringWidth<Key: MeasuredWidthKey>(_ key: Key.Type, into width: Binding<CGFloat>) -> some View {
        reportingWidth(key)
            .onMeasuredWidthChange(key, into: width)
    }

    func reportingWidth<Key: MeasuredWidthKey>(_ key: Key.Type) -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: key, value: proxy.size.width)
        })
    }

    func onMeasuredWidthChange<Key: MeasuredWidthKey>(_ key: Key.Type, into width: Binding<CGFloat>) -> some View {
        onPreferenceChange(key) { measured in
            if measured > 0, width.wrappedValue != measured { width.wrappedValue = measured }
        }
    }
}

struct ConversationContentMaterialModifier<S: Shape>: ViewModifier {
    let tint: Color
    let shape: S

    private let tintOpacity: Double = 0.7

    func body(content: Content) -> some View {
        content.background(shape.fill(tint.opacity(tintOpacity)).background(shape.fill(.regularMaterial)))
    }
}

enum NavBarIcon {
    static let glyphSize: CGFloat = 20
    static let tapTarget: CGFloat = 44
    static let groupSpacing: CGFloat = 4
    static let groupPadding: CGFloat = 2
}

extension View {
    func conversationContentMaterial<S: Shape>(tint: Color, in shape: S) -> some View {
        modifier(ConversationContentMaterialModifier(tint: tint, shape: shape))
    }

    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .center,
        @ViewBuilder placeholder: () -> Content) -> some View {

        ZStack(alignment: alignment) {
            self

            if shouldShow {
                placeholder()
                    .allowsHitTesting(false)
            }
        }
    }

    func menuItemStyle() -> some View {
        self
            .frame(width: 22, height: 22)
            .foregroundColor(Color.jamiButtonSecondary)
    }

    // Shared style for icon-only navigation bar trailing buttons (smart list,
    // conversation, settings) so they stay visually and behaviorally consistent.
    // The frame provides the minimum tappable area for each button.
    func navBarIconStyle() -> some View {
        self
            .font(.system(size: NavBarIcon.glyphSize))
            .foregroundColor(.jami)
            .frame(width: NavBarIcon.tapTarget, height: NavBarIcon.tapTarget)
            .contentShape(Rectangle())
    }

    func shadowForConversation() -> some View {
        self.shadow(color: Color(UIColor.quaternaryLabel), radius: 2, x: 1, y: 2)
    }

    public func border<S>(_ content: S, width: CGFloat = 1, cornerRadius: CGFloat) -> some View where S: ShapeStyle {
        let roundedRect = RoundedRectangle(cornerRadius: cornerRadius)
        return clipShape(roundedRect)
            .overlay(roundedRect.strokeBorder(content, lineWidth: width))
    }

    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    func conditionalModifier<T: ViewModifier>(_ modifier: T, apply: Bool) -> some View {
        Group {
            if apply {
                self.modifier(modifier)
            } else {
                self
            }
        }
    }

    func conditionalCornerRadius(_ radius: CGFloat, apply: Bool) -> some View {
        self.modifier(ConditionalCornerRadius(radius: radius, apply: apply))
    }

    func applyMessageStyle(model: MessageContentVM) -> some View {
        modifier(MessageTextStyle(model: model))
            .marksMessageBubbleBottom()
    }

    // MARK: - Gesture suppression environment
    func suppressLongPress(_ value: Bool) -> some View {
        environment(\.suppressLongPress, value)
    }

    func contextMenuActive(_ value: Bool) -> some View {
        environment(\.contextMenuActive, value)
    }
}

extension Animation {
    static func dragableCaptureViewAnimation() -> Animation {
        return Animation.interpolatingSpring(stiffness: 100, damping: 20, initialVelocity: 0)
    }
}

struct ConditionalCornerRadius: ViewModifier {
    let radius: CGFloat
    let apply: Bool

    func body(content: Content) -> some View {
        if apply {
            content.cornerRadius(radius)
        } else {
            content
        }
    }
}

struct PlatformAdaptiveNavView<Content: View>: View {
    let content: () -> Content

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack {
                content()
            }
            .accentColor(.jami)
        } else {
            NavigationView {
                content()
            }
            .accentColor(.jami)
            .navigationViewStyle(StackNavigationViewStyle())
        }
    }
}

struct SlideTransition: ViewModifier {
    let directionUp: Bool

    func body(content: Content) -> some View {
        content
            .transition(.asymmetric(
                insertion: .move(edge: directionUp ? .bottom : .top),
                removal: .move(edge: directionUp ? .top : .bottom)
            ))
    }
}

extension View {
    func applySlideTransition(directionUp: Bool) -> some View {
        self.modifier(SlideTransition(directionUp: directionUp))
    }
}

extension View {
    func hideRowSeparator() -> some View {
        self
            .listRowSeparator(.hidden)
            .listRowSeparatorTint(.clear)
    }
}

extension Publishers {
    static var keyboardHeight: AnyPublisher<CGFloat, Never> {
        let willShow = NotificationCenter.default.publisher(for: UIApplication.keyboardWillShowNotification)
            .map { $0.keyboardHeight }

        let willHide = NotificationCenter.default.publisher(for: UIApplication.keyboardWillHideNotification)
            .map { _ in CGFloat(0) }

        return MergeMany(willShow, willHide)
            .eraseToAnyPublisher()
    }
}

extension Notification {
    var keyboardHeight: CGFloat {
        (userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue.height ?? 0
    }
}

struct OptionalMediumPresentationDetents: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.presentationDetents([.medium])
        } else {
            content
        }
    }
}

extension View {
    func optionalMediumPresentationDetents() -> some View {
        self.modifier(OptionalMediumPresentationDetents())
    }
}

struct OptionalListSectionSpacing: ViewModifier {
    let spacing: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content
                .listSectionSpacing(spacing)
        } else {
            content
        }
    }
}

extension View {
    func optionalListSectionSpacing(_ spacing: CGFloat) -> some View {
        self.modifier(OptionalListSectionSpacing(spacing: spacing))
    }

    @ViewBuilder
    func adaptiveInsetGroupedListStyle() -> some View {
        if #available(iOS 26.0, *) {
            self.listStyle(.insetGrouped)
        } else {
            self.listStyle(.grouped)
        }
    }

    @ViewBuilder
    func optionalFullWidthListSection() -> some View {
        if #available(iOS 26.0, *) {
            self.listSectionMargins(.horizontal, 0)
        } else {
            self
        }
    }

    @ViewBuilder
    func hidingTopScrollEdgeEffect() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(true, for: .top)
        } else {
            self
        }
    }

    @ViewBuilder
    func optionalScrollBounceBasedOnSize() -> some View {
        if #available(iOS 16.4, *) {
            self.scrollBounceBehavior(.basedOnSize)
        } else {
            self
        }
    }

    @ViewBuilder
    func pinnedTopBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if #available(iOS 26.0, *) {
            self.safeAreaBar(edge: .top, spacing: 0, content: content)
        } else {
            self.safeAreaInset(edge: .top, spacing: 0) {
                content()
                    .background(.bar)
            }
        }
    }
}

struct VisualEffect: UIViewRepresentable {
    let style: UIBlurEffect.Style
    var withVibrancy = false

    func makeUIView(context: Context) -> UIVisualEffectView {
        let blurEffect = UIBlurEffect(style: style)
        let effect = withVibrancy ? UIVibrancyEffect(blurEffect: blurEffect) : blurEffect
        return UIVisualEffectView(effect: effect)
    }
    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
    }
}

struct CloseButton: View {
    let action: () -> Void
    let accessibilityIdentifier: String

    var body: some View {
        Button(action: {
            action()
        }, label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.black)
                .padding(10) // Increases tap area
                .background(Circle().fill(Color.gray.opacity(0.4)))
                .accessibilityIdentifier(accessibilityIdentifier)
                .accessibilityLabel(L10n.Accessibility.close)
                .padding()
        })
    }
}

// MARK: - Accessibility
extension View {
    // Automatically apply accessibility focus to view when it appears.
    func accessibilityAutoFocusOnAppear(_ shouldFocus: Bool = true) -> some View {
        self.modifier(AccessibilityAutoFocusModifier(shouldFocus: shouldFocus))
    }

    func copyAction(_ text: String) -> some View {
        accessibilityAction(named: L10n.Global.copy) {
            UIPasteboard.general.string = text
        }
    }

    func copyableText(_ text: String) -> some View {
        textSelection(.enabled).copyAction(text)
    }
}

struct AccessibilityAutoFocusModifier: ViewModifier {
    let shouldFocus: Bool
    @AccessibilityFocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($isFocused)
            .onAppear {
                if shouldFocus {
                    isFocused = true
                }
            }
    }
}

struct ToggleCell: View {
    let toggleText: String
    let getAction: () -> Bool
    let setAction: (Bool) -> Void

    var body: some View {
        HStack {
            Text(toggleText)
            Spacer()
            Toggle("", isOn: Binding(
                get: { getAction() },
                set: { newValue in setAction(newValue) }
            ))
            .labelsHidden()
            .toggleStyle(SwitchToggleStyle(tint: Color.jami))
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SuppressLongPressKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct ContextMenuActiveKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct DrawsMessageBubbleKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

private struct MessageListWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private struct MessageReactionsMaxWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private struct MessageBubbleNotchEnvironmentKey: EnvironmentKey {
    static let defaultValue: CGRect? = nil
}

extension EnvironmentValues {
    var suppressLongPress: Bool {
        get { self[SuppressLongPressKey.self] }
        set { self[SuppressLongPressKey.self] = newValue }
    }

    var contextMenuActive: Bool {
        get { self[ContextMenuActiveKey.self] }
        set { self[ContextMenuActiveKey.self] = newValue }
    }

    var drawsMessageBubble: Bool {
        get { self[DrawsMessageBubbleKey.self] }
        set { self[DrawsMessageBubbleKey.self] = newValue }
    }

    var messageListWidth: CGFloat {
        get { self[MessageListWidthKey.self] }
        set { self[MessageListWidthKey.self] = newValue }
    }

    var messageReactionsMaxWidth: CGFloat {
        get { self[MessageReactionsMaxWidthKey.self] }
        set { self[MessageReactionsMaxWidthKey.self] = newValue }
    }

    var messageBubbleNotch: CGRect? {
        get { self[MessageBubbleNotchEnvironmentKey.self] }
        set { self[MessageBubbleNotchEnvironmentKey.self] = newValue }
    }
}

extension View {
    func onVideoFill<S: Shape>(_ shape: S, color: Color) -> some View {
        background(color).clipShape(shape)
    }

    func callGlass<S: Shape>(_ shape: S) -> some View {
        modifier(CallGlass(shape: shape))
    }
}

private struct CallGlass<S: Shape>: ViewModifier {
    let shape: S

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.background(Color.clear.glassEffect(.clear, in: shape))
        } else {
            content
                .background(VisualEffect(style: .systemMaterialDark))
                .clipShape(shape)
        }
    }
}
