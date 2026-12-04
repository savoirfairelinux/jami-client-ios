/*
 *  Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

struct ConversationProfileEditorAvatar: View {
    let avatar: UIImage?
    let placeholderSystemName: String
    var metrics = Metrics.editor
    @Binding var showingOptions: Bool

    struct Metrics {
        let avatarSize: CGFloat
        let placeholderIconSize: CGFloat
        let badgeSize: CGFloat
        let badgeIconSize: CGFloat
        let badgeInset: CGFloat
        let badgeRingColor: Color

        static let editor = Metrics(avatarSize: Constants.AvatarSize.conversationInfo120.points,
                                    placeholderIconSize: 60,
                                    badgeSize: 34,
                                    badgeIconSize: 15,
                                    badgeInset: 2,
                                    badgeRingColor: Color(UIColor.systemGroupedBackground))

        static let inline = Metrics(avatarSize: 64,
                                    placeholderIconSize: 30,
                                    badgeSize: 24,
                                    badgeIconSize: 12,
                                    badgeInset: -3,
                                    badgeRingColor: Color(UIColor.secondarySystemGroupedBackground))
    }

    private enum Layout {
        static let badgeRingWidth: CGFloat = 2
    }

    var body: some View {
        Button(action: showOptions) {
            avatarCircle
                .overlay(alignment: .bottomTrailing) {
                    badge
                }
        }
        .buttonStyle(AvatarPickerButtonStyle())
        .accessibilityLabel(L10n.ProfileEditor.changePicture)
        .accessibilityValue(avatar == nil ? L10n.ProfileEditor.noPicture
                                : L10n.ProfileEditor.pictureSelected)
        .accessibilityHint(L10n.ProfileEditor.changePictureHint)
    }

    private var avatarCircle: some View {
        ZStack {
            if let image = avatar {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                noPicture
            }
        }
        .frame(width: metrics.avatarSize, height: metrics.avatarSize)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var noPicture: some View {
        ZStack {
            Color(UIColor.secondarySystemFill)
            Circle()
                .strokeBorder(Color(UIColor.separator), lineWidth: AvatarMetrics.borderWidth)
            Image(systemName: placeholderSystemName)
                .font(.system(size: metrics.placeholderIconSize, weight: .semibold))
                .foregroundColor(Color(UIColor.secondaryLabel))
        }
    }

    private var badge: some View {
        Image(systemName: "camera.fill")
            .font(.system(size: metrics.badgeIconSize, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: metrics.badgeSize, height: metrics.badgeSize)
            .background(Circle().fill(Color.jami))
            .overlay(
                Circle().strokeBorder(metrics.badgeRingColor, lineWidth: Layout.badgeRingWidth)
            )
            .padding(.trailing, metrics.badgeInset)
            .padding(.bottom, metrics.badgeInset)
            .accessibilityHidden(true)
    }

    private func showOptions() {
        hideKeyboard()
        showingOptions = true
    }
}

private struct AvatarPickerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
