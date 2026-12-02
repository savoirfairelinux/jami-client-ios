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

struct ThreadSummaryView: View {
    let summary: ThreadSummary
    let open: () -> Void

    private let spacing: CGFloat = 4
    private let verticalPadding: CGFloat = 4
    private let minimumTapHeight: CGFloat = 44

    private var repliesText: String {
        summary.replyCount == 1 ? L10n.Conversation.threadOneReply : L10n.Conversation.threadReplies(summary.replyCount)
    }

    var body: some View {
        Button(action: open) {
            HStack(spacing: spacing) {
                Image(systemName: "arrowshape.turn.up.backward")
                    .font(.footnote.weight(.semibold))
                Text(repliesText)
                    .font(.footnote.weight(.semibold))
            }
            .foregroundColor(.conversationSecondaryText)
            .lineLimit(1)
            .padding(.vertical, verticalPadding)
            .frame(minHeight: minimumTapHeight, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(repliesText)
        .accessibilityHint(L10n.Conversation.threadOpenHint)
        .accessibilityAddTraits(.isButton)
    }
}
