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

import RxSwift
import UIKit

enum FeedAudience: CaseIterable {
    case sharedOnly
    case allContacts
}

class FeedCreationModel: ObservableObject, Stateable {
    @Published var name = ""
    @Published var description = ""
    @Published var avatar: UIImage?
    @Published var audience = FeedAudience.sharedOnly
    @Published var creationFailed = false

    let canTakePhoto = UIImagePickerController.isSourceTypeAvailable(.camera)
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
        guard let profile = makeProfile() else {
            creationFailed = true
            return
        }
        let conversationId = conversationsService.startFeedConversation(accountId: accountId,
                                                                        profile: profile,
                                                                        inviteAllContacts: audience == .allContacts)
        guard !conversationId.isEmpty else {
            creationFailed = true
            return
        }
        dismissHandler.dismissView()
        let accountId = self.accountId
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [stateSubject] in
            stateSubject.onNext(ConversationState.openConversationForConversationId(conversationId: conversationId,
                                                                                    accountId: accountId,
                                                                                    shouldOpenSmarList: false,
                                                                                    withAnimation: false))
        }
    }

    func removeAvatar() {
        avatar = nil
    }

    func cancel() {
        dismissHandler.dismissView()
    }

    private func makeProfile() -> [String: String]? {
        var profile = [ConversationAttributes.title.rawValue: trimmedName]
        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDescription.isEmpty {
            profile[ConversationAttributes.description.rawValue] = trimmedDescription
        }
        if let avatar {
            guard let data = avatar.convertToDataForSwarm() else { return nil }
            profile[ConversationAttributes.avatar.rawValue] = data.base64EncodedString()
        }
        return profile
    }
}
