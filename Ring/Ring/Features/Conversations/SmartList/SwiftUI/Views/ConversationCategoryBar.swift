/*
 *  Copyright (C) 2026 Savoir-faire Linux Inc.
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

struct ConversationCategoryBar: View {
    let categories: [ConversationCategory]
    let selected: ConversationCategory
    let unread: Set<ConversationCategory>
    let select: (ConversationCategory) -> Void

    private let chipSpacing: CGFloat = 6
    private let chipHorizontalPadding: CGFloat = 14
    private let chipHeight: CGFloat = 34
    private let rowHorizontalPadding: CGFloat = 16
    private let tapTargetPadding: CGFloat = 5
    private let unreadDotSize: CGFloat = 7
    private let labelSpacing: CGFloat = 5

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: chipSpacing) {
                ForEach(categories, id: \.self) { category in
                    chip(category)
                }
            }
            .padding(.horizontal, rowHorizontalPadding)
        }
    }

    private func chip(_ category: ConversationCategory) -> some View {
        let isSelected = category == selected
        let hasUnread = unread.contains(category)
        return Button {
            select(category)
        } label: {
            HStack(spacing: labelSpacing) {
                Text(category.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                if hasUnread {
                    Circle()
                        .fill(isSelected ? Color.white : Color.jami)
                        .frame(width: unreadDotSize, height: unreadDotSize)
                }
            }
            .foregroundColor(isSelected ? .white : Color(UIColor.label))
            .padding(.horizontal, chipHorizontalPadding)
            .frame(minHeight: chipHeight)
            .background(Capsule().fill(isSelected ? Color.jami : Color(UIColor.tertiarySystemFill)))
            .padding(.vertical, tapTargetPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(category.title)
        .accessibilityValue(hasUnread ? L10n.Smartlist.categoryHasUnread : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
