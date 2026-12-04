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
import RxSwift

class FeedCreationModel: ObservableObject, Stateable {
    @Published var name = ""
    @Published var description = ""

    let dismissHandler = DismissHandler()
    private let stateSubject = PublishSubject<State>()
    lazy var state: Observable<State> = stateSubject.asObservable()

    private let accountId: String
    private let conversationsService: ConversationsService

    init(accountId: String, conversationsService: ConversationsService) {
        self.accountId = accountId
        self.conversationsService = conversationsService
    }

    var canCreate: Bool {
        !trimmedName.isEmpty
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func create() {
        guard canCreate else { return }
        let conversationId = conversationsService.startFeedConversation(accountId: accountId)
        guard !conversationId.isEmpty else { return }
        var infos = [ConversationAttributes.title.rawValue: trimmedName]
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDescription.isEmpty {
            infos[ConversationAttributes.description.rawValue] = trimmedDescription
        }
        conversationsService.updateConversationInfos(accountId: accountId, conversationId: conversationId, infos: infos)
        dismissHandler.dismissView()
        let accountId = self.accountId
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [stateSubject] in
            stateSubject.onNext(ConversationState.openConversationForConversationId(conversationId: conversationId,
                                                                                     accountId: accountId,
                                                                                     shouldOpenSmarList: false,
                                                                                     withAnimation: false))
        }
    }

    func cancel() {
        dismissHandler.dismissView()
    }
}
