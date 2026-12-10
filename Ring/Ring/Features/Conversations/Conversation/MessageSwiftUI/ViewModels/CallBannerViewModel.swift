/*
 * Copyright (C) 2025-2025 Savoir-faire Linux Inc.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
 */

import Foundation
import RxSwift
import RxRelay
import SwiftUI

class CallBannerViewModel: ObservableObject {
    @Published var isVisible = false
    @Published var activeCalls: [ActiveCall] = []

    private let callService: CallService
    private let disposeBag = DisposeBag()
    private let state: PublishSubject<State>

    /// Follows the screen's conversation, so it stays the same object when
    /// a temporary conversation becomes a real one.
    init(injectionBag: InjectionBag, conversation: Observable<ConversationModel?>, state: PublishSubject<State>) {
        self.callService = injectionBag.callService
        self.state = state

        setupCallSubscription(conversation: conversation)
    }

    private func setupCallSubscription(conversation: Observable<ConversationModel?>) {
        Observable.combineLatest(conversation.compactMap { $0 }, callService.activeCalls)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] conversation, accountTrackers in
                guard let self = self else { return }

                let incomingCalls = accountTrackers[conversation.accountId]?
                    .incomingNotAcceptedCalls(for: conversation.id) ?? []

                self.activeCalls = incomingCalls
                self.isVisible = !incomingCalls.isEmpty
            })
            .disposed(by: disposeBag)
    }

    func acceptVideoCall(for call: ActiveCall) {
        self.state.onNext(ConversationState.startCall(contactRingId: call.constructURI(), userName: ""))
    }

    func acceptAudioCall(for call: ActiveCall) {
        self.state.onNext(ConversationState.startAudioCall(contactRingId: call.constructURI(), userName: ""))
    }
}
