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

import Combine

struct ReactionChoices {
    let preferred: [String]
    let others: [String]
    let own: Set<String>

    var all: [String] { preferred + others }
}

final class ReactionActions {
    static let like = "👍"

    private struct Addition: Hashable {
        let messageId: String
        let emoji: String
    }

    @Published private(set) var pendingRemovals = [String: String]()

    /// When each reaction still being sent was sent, so that a failed one can be sent again.
    private var pendingAdditions = [Addition: Date]()

    private(set) var conversation: ConversationModel?
    private(set) var localJamiId: String?

    private let conversationService: ConversationsService
    private let recentReactions: RecentReactions
    private let resendDelay: TimeInterval

    init(conversationService: ConversationsService,
         recentReactions: RecentReactions = RecentReactions(),
         resendDelay: TimeInterval = 3) {
        self.conversationService = conversationService
        self.recentReactions = recentReactions
        self.resendDelay = resendDelay
    }

    func configure(conversation: ConversationModel, localJamiId: String?) {
        self.conversation = conversation
        self.localJamiId = localJamiId
        pendingRemovals = [:]
        pendingAdditions = [:]
    }

    func ownEmojis(on message: MessageModel) -> Set<String> {
        Set(ownReactions(on: message).map(\.content))
    }

    func choices(on message: MessageModel) -> ReactionChoices {
        let preferred = recentReactions.reactions
        let own = ownEmojis(on: message)
        return ReactionChoices(preferred: preferred,
                               others: own.subtracting(preferred).sorted(),
                               own: own)
    }

    func toggle(_ emoji: String, on message: MessageModel) {
        if let own = ownReactions(on: message).first(where: { $0.content == emoji }) {
            remove(reactionId: own.id, from: message)
        } else {
            add(emoji, to: message)
        }
    }

    func remove(reactionId: String, from message: MessageModel) {
        guard let conversation = conversation, pendingRemovals[reactionId] == nil else { return }
        pendingRemovals[reactionId] = message.id
        conversationService.editSwarmMessage(conversationId: conversation.id, accountId: conversation.accountId, message: "", parentId: reactionId)
    }

    func reactionsUpdated(_ message: MessageModel) {
        pendingAdditions = pendingAdditions.filter { $0.key.messageId != message.id }
        let current = Set(message.reactions.map(\.id))
        let settled = pendingRemovals.filter { $0.value == message.id && !current.contains($0.key) }
        guard !settled.isEmpty else { return }
        settled.keys.forEach { pendingRemovals.removeValue(forKey: $0) }
    }

    private func ownReactions(on message: MessageModel) -> [MessageAction] {
        guard let localJamiId = localJamiId else { return [] }
        return message.reactions.filter {
            $0.author == localJamiId && pendingRemovals[$0.id] == nil
        }
    }

    private func add(_ emoji: String, to message: MessageModel) {
        guard let conversation = conversation, !emoji.isEmpty else { return }
        let addition = Addition(messageId: message.id, emoji: emoji)
        if let sent = pendingAdditions[addition], Date().timeIntervalSince(sent) < resendDelay { return }
        pendingAdditions[addition] = Date()
        recentReactions.record(emoji)
        conversationService.sendEmojiReactionMessage(conversationId: conversation.id, accountId: conversation.accountId, message: emoji, parentId: message.id)
    }
}
