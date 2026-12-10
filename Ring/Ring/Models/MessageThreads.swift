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

struct ThreadSummary: Equatable {
    let replyCount: Int
}

/// Which loaded replies belong to which thread. A thread is a message that is
/// not a reply and every reply under it; a reply whose chain does not reach a
/// loaded root waits until it does.
struct MessageThreads: Equatable {
    static let empty = MessageThreads()

    private var roots = Set<String>()
    private var rootIds = [String: String]()
    private var summaries = [String: ThreadSummary]()
    // Replies waiting for the root of the message they answer, by that message.
    private var waiting = [String: [String]]()

    private init() {}

    init(newestFirst messages: [MessageModel]) {
        messages.forEach { self.add($0) }
    }

    /// Adds a loaded message. Returns whether a thread changed.
    @discardableResult
    mutating func add(_ message: MessageModel) -> Bool {
        let messageId = message.id
        guard !roots.contains(messageId), rootIds[messageId] == nil else { return false }
        guard message.isReply() else {
            roots.insert(messageId)
            return attachWaiting(on: messageId, to: messageId)
        }
        let parentId = message.reply
        if let root = roots.contains(parentId) ? parentId : rootIds[parentId] {
            attach(messageId, to: root)
            return true
        }
        waiting[parentId, default: []].append(messageId)
        return false
    }

    private mutating func attach(_ messageId: String, to root: String) {
        rootIds[messageId] = root
        summaries[root] = ThreadSummary(replyCount: (summaries[root]?.replyCount ?? 0) + 1)
        attachWaiting(on: messageId, to: root)
    }

    @discardableResult
    private mutating func attachWaiting(on messageId: String, to root: String) -> Bool {
        guard let replies = waiting.removeValue(forKey: messageId) else { return false }
        replies.forEach { attach($0, to: root) }
        return true
    }

    func isReplyInThread(_ messageId: String) -> Bool {
        return rootIds[messageId] != nil
    }

    func rootId(of messageId: String) -> String? {
        return rootIds[messageId]
    }

    func replies(of rootId: String) -> [String] {
        return rootIds.compactMap { $0.value == rootId ? $0.key : nil }
    }

    func summary(of rootId: String) -> ThreadSummary? {
        return summaries[rootId]
    }
}
