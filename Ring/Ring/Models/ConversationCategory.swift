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
    case feeds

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
        case .feeds:
            return L10n.Smartlist.categoryFeeds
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
        case .feeds:
            return "dot.radiowaves.left.and.right"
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
        case .feeds:
            return "dot.radiowaves.left.and.right"
        }
    }

    var emptyStateTitle: String {
        switch self {
        case .all, .contacts:
            return L10n.Smartlist.noConversations
        case .groups:
            return L10n.Smartlist.noGroupConversations
        case .feeds:
            return L10n.Smartlist.noFeedConversations
        }
    }

    func emptyStateSubtitle(isSipAccount: Bool) -> String {
        switch self {
        case .all, .contacts:
            return isSipAccount ? L10n.Smartlist.noConversationsSubtitleSip : L10n.Smartlist.noConversationsSubtitle
        case .groups:
            return L10n.Smartlist.noGroupConversationsSubtitle
        case .feeds:
            return L10n.Smartlist.noFeedConversationsSubtitle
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
        case .feeds:
            return type == .feed
        }
    }

    static func withUnread(_ conversations: [(type: ConversationType, unreadMessages: Int)]) -> Set<ConversationCategory> {
        let unreadTypes = conversations.filter { $0.unreadMessages > 0 }.map { $0.type }
        return Set(allCases.filter { category in unreadTypes.contains(where: category.includes) })
    }
}

enum ConversationProfileKind {
    case contact
    case group
    case feed

    var editTitle: String {
        switch self {
        case .contact:
            return L10n.ProfileEditor.editContact
        case .group:
            return L10n.ProfileEditor.editGroup
        case .feed:
            return L10n.ProfileEditor.editFeed
        }
    }

    var editHint: String {
        switch self {
        case .contact:
            return L10n.ProfileEditor.editContactHint
        case .group:
            return L10n.ProfileEditor.editGroupHint
        case .feed:
            return L10n.ProfileEditor.editFeedHint
        }
    }

    var symbol: String {
        switch self {
        case .contact:
            return "person.fill"
        case .group:
            return "person.2.fill"
        case .feed:
            return "dot.radiowaves.left.and.right"
        }
    }

    var namePlaceholder: String {
        switch self {
        case .contact:
            return L10n.ProfileEditor.contactNamePlaceholder
        case .group:
            return L10n.ProfileEditor.groupNamePlaceholder
        case .feed:
            return L10n.FeedCreation.namePlaceholder
        }
    }
}
