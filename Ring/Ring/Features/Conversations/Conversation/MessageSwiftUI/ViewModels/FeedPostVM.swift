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
    let dateText: String
    var infoState: PublishSubject<State>?
    let disposeBag = DisposeBag()

    private var isNameRequested = false
    private var cachedTextBody: (content: String, linkColor: UIColor, body: MessageBubbleTextBody)?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    init(message: MessageModel, localJamiId: String) {
        let author = message.uri.isEmpty ? message.authorId : message.uri
        self.authorJamiId = author.isEmpty ? localJamiId : author
        self.dateText = Self.dateFormatter.string(from: message.receivedDate)
    }

    func setInfoState(state: PublishSubject<State>) {
        self.infoState = state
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
        let body = MessageMarkdown.resolveBubbleBody(content: content,
                                                     linkColor: Color(linkColor),
                                                     baseFont: .body,
                                                     hasInlineLinks: true)
        cachedTextBody = (content, linkColor, body)
        return body
    }
}
