/*
 * Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

struct CallMoreActionsView: View {

    private enum Metrics {
        static let margin: CGFloat = 20
        static let rowHeight: CGFloat = 52
        static let glyphSpacing: CGFloat = 14
        static let verticalInset: CGFloat = 8
        static let sectionTitleSpacing: CGFloat = 8
    }

    @ObservedObject var model: CallViewModel
    /// Opened from the audio button: only the outputs, closing after a pick.
    var showsOnlyAudioOutputs = false
    @SwiftUI.State private var contentHeight: CGFloat?
    @SwiftUI.State private var barHeight: CGFloat = 0
    @Environment(\.presentationMode)
    private var presentationMode
    @ScaledMetric(relativeTo: .body)
    private var glyph: CGFloat = 24

    private var textLeading: CGFloat { Metrics.margin + glyph + Metrics.glyphSpacing }

    var body: some View {
        let actions = showsOnlyAudioOutputs ? [] : model.controlsPlan?.more ?? []
        let outputs = model.audioOutputs
        PlatformAdaptiveNavView {
            content(actions: actions, outputs: outputs)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        closeButton
                    }
                }
        }
        .fittedSheetHeight(barHeight + (contentHeight ?? 2 * Metrics.verticalInset
                                        + CGFloat(actions.count) * Metrics.rowHeight),
                           systemGlass: showsOnlyAudioOutputs)
    }

    @ViewBuilder private var closeButton: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close) { presentationMode.wrappedValue.dismiss() }
        } else {
            Button(L10n.Global.close) { presentationMode.wrappedValue.dismiss() }
        }
    }

    private func content(actions: [ControlAction], outputs: AudioOutputState) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                if outputs.available.count > 1 {
                    audioOutputSection(outputs)
                    if !actions.isEmpty {
                        Divider()
                    }
                }
                ForEach(actions) { action in
                    row(action)
                    if action.id != actions.last?.id {
                        Divider()
                            .padding(.leading, textLeading)
                    }
                }
            }
            .padding(.vertical, Metrics.verticalInset)
            .background(GeometryReader { proxy in
                Color.clear.preference(key: ContentHeightKey.self, value: proxy.size.height)
            })
        }
        .background(GeometryReader { proxy in
            Color.clear.preference(key: BarHeightKey.self, value: proxy.safeAreaInsets.top)
        })
        .onPreferenceChange(ContentHeightKey.self) { height in
            if height > 0, height != contentHeight { contentHeight = height }
        }
        .onPreferenceChange(BarHeightKey.self) { height in
            if height != barHeight { barHeight = height }
        }
    }

    @ViewBuilder
    private func row(_ action: ControlAction) -> some View {
        if let isOn = action.isOn {
            rowInsets(Toggle(isOn: Binding(get: { isOn },
                                           set: { _ in model.perform(action.intent) })) {
                label(action)
            }
            .toggleStyle(SwitchToggleStyle(tint: Color.jami)))
            .disabled(!action.isEnabled)
        } else {
            Button {
                model.selectMoreAction(action.intent)
            } label: {
                rowInsets(label(action)
                            .frame(maxWidth: .infinity, alignment: .leading))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(!action.isEnabled)
        }
    }

    // MARK: - Audio output

    private func audioOutputSection(_ state: AudioOutputState) -> some View {
        VStack(alignment: .leading, spacing: Metrics.sectionTitleSpacing) {
            Text(L10n.Calls.audioOutput)
                .font(.footnote)
                .foregroundColor(.secondary)
                .textCase(.uppercase)
                .accessibilityHidden(true)
            AudioOutputPicker(state: state, onSelect: model.selectAudioOutput)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.bottom, Metrics.margin - Metrics.verticalInset)
    }

    private func rowInsets<Content: View>(_ content: Content) -> some View {
        content
            .padding(.horizontal, Metrics.margin)
            .frame(minHeight: Metrics.rowHeight)
    }

    private func label(_ action: ControlAction) -> some View {
        HStack(spacing: Metrics.glyphSpacing) {
            Image(systemName: action.systemImage)
                .font(.body)
                .frame(width: glyph, height: glyph)
                .accessibilityHidden(true)
            Text(action.accessibilityLabel)
                .font(.body)
        }
        .foregroundColor(.primary)
    }
}

private struct BarHeightKey: PreferenceKey {
    static var defaultValue: CGFloat { 0 }

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat { 0 }

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private extension View {
    /// With `systemGlass`, iOS 26 draws its own Liquid Glass sheet behind the
    /// content instead of the call canvas color.
    @ViewBuilder
    func fittedSheetHeight(_ height: CGFloat, systemGlass: Bool) -> some View {
        if #available(iOS 26.0, *), systemGlass {
            presentationDetents([.height(height)])
                .presentationDragIndicator(.visible)
                .scrollBounceBehavior(.basedOnSize)
        } else if #available(iOS 16.4, *) {
            presentationDetents([.height(height)])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color(UIColor.jamiCallCanvas))
                .scrollBounceBehavior(.basedOnSize)
        } else if #available(iOS 16.0, *) {
            presentationDetents([.height(height)])
                .presentationDragIndicator(.visible)
                .background(Color(UIColor.jamiCallCanvas).ignoresSafeArea())
        } else {
            background(Color(UIColor.jamiCallCanvas).ignoresSafeArea())
        }
    }
}

/// One round button per output, or plain rows at accessibility text sizes.
struct AudioOutputPicker: View {

    private enum Metrics {
        static let maxPerRow = 4
        static let columnSpacing: CGFloat = 8
        static let rowSpacing: CGFloat = 14
        static let nameSpacing: CGFloat = 8
        static let rowHeight: CGFloat = 52
        static let rowGlyphSpacing: CGFloat = 14
    }

    let state: AudioOutputState
    let onSelect: (AudioOutput) -> Void

    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3)
    private var circle: CGFloat = 56
    @ScaledMetric(relativeTo: .body)
    private var glyph: CGFloat = 24

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    ForEach(state.available, id: \.self, content: row)
                }
            } else {
                LazyVGrid(columns: columns, spacing: Metrics.rowSpacing) {
                    ForEach(state.available, id: \.self, content: button)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.Calls.audioOutput)
        .animation(.default, value: state.available)
        .animation(.default, value: state.current)
    }

    /// Always the full row's columns, so a few outputs start at the leading
    /// edge at the size they have in a full row.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Metrics.columnSpacing, alignment: .top),
              count: Metrics.maxPerRow)
    }

    private func button(_ output: AudioOutput) -> some View {
        let isSelected = output == state.current
        return Button {
            onSelect(output)
        } label: {
            VStack(spacing: Metrics.nameSpacing) {
                Image(systemName: output.systemImage)
                    .font(.title3)
                    .foregroundColor(isSelected ? .black : .white)
                    .frame(width: circle, height: circle)
                    .background(Circle().fill(isSelected ? Color.white : Color.white.opacity(0.14)))
                    .accessibilityHidden(true)
                // Two lines are always reserved so names in a row line up.
                ZStack(alignment: .top) {
                    Text(verbatim: " \n ")
                        .hidden()
                    Text(output.displayName)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(output.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func row(_ output: AudioOutput) -> some View {
        let isSelected = output == state.current
        return Button {
            onSelect(output)
        } label: {
            HStack(spacing: Metrics.rowGlyphSpacing) {
                Image(systemName: output.systemImage)
                    .font(.body)
                    .frame(width: glyph, height: glyph)
                    .accessibilityHidden(true)
                Text(output.displayName)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                }
            }
            .foregroundColor(.primary)
            .frame(minHeight: Metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(output.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
