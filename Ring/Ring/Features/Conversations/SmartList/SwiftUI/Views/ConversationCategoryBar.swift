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
    private let iconSpacing: CGFloat = 6
    @ScaledMetric(relativeTo: .subheadline)
    private var chipVerticalPadding: CGFloat = 6
    @ScaledMetric(relativeTo: .subheadline)
    private var unreadDotSize: CGFloat = 5.5
    @ScaledMetric(relativeTo: .subheadline)
    private var unreadDotGap: CGFloat = 1.5
    @ScaledMetric(relativeTo: .subheadline)
    private var unreadDotHorizontalInset: CGFloat = 3.5
    @ScaledMetric(relativeTo: .subheadline)
    private var unreadDotVerticalInset: CGFloat = 1.5

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: chipSpacing) {
                    ForEach(categories, id: \.self) { category in
                        chip(category)
                            .id(category)
                    }
                }
                .padding(.horizontal, rowHorizontalPadding)
            }
            .optionalScrollBounceBasedOnSize()
            .onAppear {
                proxy.scrollTo(selected)
            }
            .onChange(of: selected) { category in
                withAnimation {
                    proxy.scrollTo(category)
                }
            }
        }
    }

    private func chip(_ category: ConversationCategory) -> some View {
        let isSelected = category == selected
        let hasUnread = unread.contains(category)
        return Button {
            select(category)
        } label: {
            HStack(spacing: iconSpacing) {
                icon(category, hasUnread: hasUnread, isSelected: isSelected)
                Text(category.title)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(.medium))
            .foregroundColor(isSelected ? .white : Color(UIColor.label))
            .padding(.horizontal, chipHorizontalPadding)
            .padding(.vertical, chipVerticalPadding)
            .frame(minHeight: chipHeight)
            .background(Capsule().fill(isSelected ? Color.jami : Color(UIColor.tertiarySystemFill)))
            .padding(.vertical, tapTargetPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(hasUnread ? L10n.Smartlist.categoryHasUnread : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func icon(_ category: ConversationCategory, hasUnread: Bool, isSelected: Bool) -> some View {
        Image(systemName: category.chipSymbol)
            .accessibilityHidden(true)
            .mask {
                Rectangle()
                    .overlay(alignment: .topTrailing) {
                        if hasUnread {
                            unreadDot(diameter: unreadDotSize + 2 * unreadDotGap)
                                .blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
            }
            .overlay(alignment: .topTrailing) {
                if hasUnread {
                    unreadDot(diameter: unreadDotSize)
                        .foregroundColor(isSelected ? .white : .jami)
                }
            }
    }

    private func unreadDot(diameter: CGFloat) -> some View {
        Circle()
            .frame(width: diameter, height: diameter)
            .offset(x: diameter / 2 - unreadDotHorizontalInset, y: unreadDotVerticalInset - diameter / 2)
    }
}
