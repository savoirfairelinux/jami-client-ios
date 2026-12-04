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
import RxSwift

final class FeedPostVM: ObservableObject, NameObserver {
    @Published var username = ""
    let authorJamiId: String
    @Published private(set) var dateText: String
    var infoState: PublishSubject<State>?
    let disposeBag = DisposeBag()

    private let date: Date
    private var isNameRequested = false
    private var cachedTextBody: (content: String, linkColor: UIColor, body: MessageBubbleTextBody)?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    init(message: MessageModel, localJamiId: String) {
        let author = message.uri.isEmpty ? message.authorId : message.uri
        self.authorJamiId = author.isEmpty ? localJamiId : author
        self.date = message.receivedDate
        self.dateText = Self.dateFormatter.string(from: message.receivedDate)
    }

    func setInfoState(state: PublishSubject<State>) {
        self.infoState = state
    }

    func refreshDates() {
        let text = Self.dateFormatter.string(from: date)
        if dateText != text {
            dateText = text
        }
    }

    func onAppear() {
        guard !isNameRequested else { return }
        isNameRequested = true
        requestName(jamiId: authorJamiId)
    }

    func textBody(for content: String, linkColor: UIColor) -> MessageBubbleTextBody {
        if let cached = cachedTextBody, cached.content == content, cached.linkColor == linkColor {
            return cached.body
        }
        let body = fullURLBody(for: content, linkColor: linkColor)
            ?? MessageMarkdown.resolveBubbleBody(content: content,
                                                 linkColor: Color(linkColor),
                                                 baseFont: .body,
                                                 hasInlineLinks: true)
        cachedTextBody = (content, linkColor, body)
        return body
    }

    /// A post that is only a URL is not markdown: underscores or asterisks in it belong to the address.
    private func fullURLBody(for content: String, linkColor: UIColor) -> MessageBubbleTextBody? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = MessageMarkdownSupport.normalizedFullMessageURL(from: trimmed) else { return nil }
        var link = AttributedString(trimmed)
        link.link = url
        link.foregroundColor = Color(linkColor)
        link.underlineStyle = .single
        return .rich(link)
    }
}
