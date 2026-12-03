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

import Foundation

enum ConversationCategory: String, CaseIterable {
    case all
    case contacts
    case groups

    static func available(isSipAccount: Bool) -> [ConversationCategory] {
        return isSipAccount ? [] : allCases
    }

    var title: String {
        switch self {
        case .all:
            return L10n.Smartlist.categoryAll
        case .contacts:
            return L10n.Smartlist.categoryContacts
        case .groups:
            return L10n.Smartlist.categoryGroups
        }
    }

    var chipSymbol: String {
        switch self {
        case .all:
            return "bubble.left.and.bubble.right.fill"
        case .contacts:
            return "person.fill"
        case .groups:
            return "person.2.fill"
        }
    }

    var emptyStateSymbol: String {
        switch self {
        case .all:
            return "bubble.left.and.bubble.right"
        case .contacts:
            return "person.badge.plus"
        case .groups:
            return "person.2"
        }
    }

    var emptyStateTitle: String {
        switch self {
        case .all, .contacts:
            return L10n.Smartlist.noConversations
        case .groups:
            return L10n.Smartlist.noGroupConversations
        }
    }

    func emptyStateSubtitle(isSipAccount: Bool) -> String {
        switch self {
        case .all, .contacts:
            return isSipAccount ? L10n.Smartlist.noConversationsSubtitleSip : L10n.Smartlist.noConversationsSubtitle
        case .groups:
            return L10n.Smartlist.noGroupConversationsSubtitle
        }
    }

    func includes(_ type: ConversationType) -> Bool {
        switch self {
        case .all:
            return true
        case .contacts:
            return type == .oneToOne || type == .sip
        case .groups:
            return type == .adminInvitesOnly || type == .invitesOnly || type == .publicChat
        }
    }

    static func withUnread(_ conversations: [(type: ConversationType, unreadMessages: Int)]) -> Set<ConversationCategory> {
        let unreadTypes = conversations.filter { $0.unreadMessages > 0 }.map { $0.type }
        return Set(allCases.filter { category in unreadTypes.contains(where: category.includes) })
    }
}
