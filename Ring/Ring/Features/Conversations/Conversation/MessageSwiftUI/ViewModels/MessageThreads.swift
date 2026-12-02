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

struct MessageThreads: Equatable {
    static let empty = MessageThreads(rootIds: [:], summaries: [:])

    private let rootIds: [String: String]
    private let summaries: [String: ThreadSummary]

    private init(rootIds: [String: String], summaries: [String: ThreadSummary]) {
        self.rootIds = rootIds
        self.summaries = summaries
    }

    init(newestFirst messages: [MessageModel]) {
        let byId = Dictionary(messages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var resolved = [String: String?]()

        func resolveRoot(of messageId: String) -> String? {
            var path = [String]()
            var visited = Set<String>()
            var current = messageId
            var root: String?
            while visited.insert(current).inserted {
                if let known = resolved[current] {
                    root = known
                    break
                }
                guard let message = byId[current] else { break }
                path.append(current)
                guard message.isReply() else {
                    root = current
                    break
                }
                current = message.reply
            }
            path.forEach { resolved[$0] = root }
            return root
        }

        var rootIds = [String: String]()
        var summaries = [String: ThreadSummary]()

        for message in messages where message.isReply() {
            guard let root = resolveRoot(of: message.id) else { continue }
            rootIds[message.id] = root
            summaries[root] = ThreadSummary(replyCount: (summaries[root]?.replyCount ?? 0) + 1)
        }

        self.init(rootIds: rootIds, summaries: summaries)
    }

    func isReplyInThread(_ messageId: String) -> Bool {
        return rootIds[messageId] != nil
    }

    func rootId(of messageId: String) -> String? {
        return rootIds[messageId]
    }

    func summary(of rootId: String) -> ThreadSummary? {
        return summaries[rootId]
    }

    func messages(inThread rootId: String, from messages: [MessageModel]) -> [MessageModel] {
        return messages.filter { $0.id == rootId || rootIds[$0.id] == rootId }
    }
}
