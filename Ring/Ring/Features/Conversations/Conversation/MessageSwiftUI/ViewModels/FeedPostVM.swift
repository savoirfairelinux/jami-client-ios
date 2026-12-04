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

final class FeedPostVM: ObservableObject {
    private struct CachedTextBody {
        let content: String
        let font: Font
        let linkColor: UIColor
        let body: MessageBubbleTextBody
    }

    let authorJamiId: String
    @Published private(set) var dateText: String
    @Published private(set) var shortDateText: String

    private let date: Date
    private var cachedTextBody: CachedTextBody?

    init(message: MessageModel) {
        self.authorJamiId = message.uri.isEmpty ? message.authorId : message.uri
        self.date = message.receivedDate
        self.dateText = message.receivedDate.relativeDayAndTimeString()
        self.shortDateText = message.receivedDate.conversationTimestamp()
    }

    func refreshDates() {
        let text = date.relativeDayAndTimeString()
        if dateText != text {
            dateText = text
        }
        let shortText = date.conversationTimestamp()
        if shortDateText != shortText {
            shortDateText = shortText
        }
    }

    func textBody(for content: String, font: Font, linkColor: UIColor) -> MessageBubbleTextBody {
        if let cached = cachedTextBody, cached.content == content, cached.font == font, cached.linkColor == linkColor {
            return cached.body
        }
        let body = fullURLBody(for: content, linkColor: linkColor)
            ?? MessageMarkdown.resolveBubbleBody(content: content,
                                                 linkColor: Color(linkColor),
                                                 baseFont: font,
                                                 hasInlineLinks: true)
        cachedTextBody = CachedTextBody(content: content, font: font, linkColor: linkColor, body: body)
        return body
    }

    /// A post that is only a URL is not markdown: underscores or asterisks in it belong to the address.
    private func fullURLBody(for content: String, linkColor: UIColor) -> MessageBubbleTextBody? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard MessageMarkdownSupport.normalizedFullMessageURL(from: trimmed) != nil else { return nil }
        return MessageMarkdown.attributedStringWithInlineLinks(from: trimmed, linkColor: Color(linkColor)).map { .rich($0) }
    }
}
