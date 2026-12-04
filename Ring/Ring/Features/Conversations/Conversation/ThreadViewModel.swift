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
import Combine
import RxSwift

/// One thread of a conversation: its root and replies, from the
/// conversation's loaded messages, with the message actions and composer.
final class ThreadViewModel: Stateable, ObservableObject {
    let messagePane: MessagePaneVM
    let rootId: String
    @Published private(set) var title = L10n.Conversation.threadTitle
    @Published private(set) var conversationName = ""

    private let row: ConversationRowVM
    private let disposeBag = DisposeBag()
    private let stateSubject = PublishSubject<State>()
    lazy var state: Observable<State> = {
        return self.stateSubject.asObservable()
    }()

    init(injectionBag: InjectionBag, row: ConversationRowVM, rootId: String, focusMessageId: String? = nil) {
        self.row = row
        self.rootId = rootId
        self.messagePane = MessagePaneVM(injectionBag: injectionBag, row: row,
                                         filter: .thread(rootId: rootId))
        messagePane.composer.threadRootId = rootId
        row.bestName
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] bestName in
                self?.conversationName = bestName.replacingOccurrences(of: "\0", with: "")
            })
            .disposed(by: disposeBag)
        messagePane.navigation
            .subscribe(onNext: { [weak self] state in
                guard let self = self else { return }
                if case ContextMenu.openThread(let rootId, let focusMessageId) = state {
                    self.stateSubject.onNext(ConversationState.openThread(row: self.row, rootId: rootId,
                                                                          focusMessageId: focusMessageId))
                    return
                }
                self.stateSubject.onNext(state)
            })
            .disposed(by: disposeBag)
        row.conversationChanges
            .compactMap { $0 }
            .distinctUntilChanged { $0 === $1 }
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] conversation in
                self?.title = conversation.type == .feed ? L10n.Feed.postTitle : L10n.Conversation.threadTitle
                self?.messagePane.load(conversation)
            })
            .disposed(by: disposeBag)
        if let focusMessageId = focusMessageId {
            messagePane.timeline.focus(on: focusMessageId)
        }
    }

    deinit {
        messagePane.closeAllPlayers()
    }
}
