/*
 * Copyright (C) 2024-2025 Savoir-faire Linux Inc.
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
import SwiftUI
import Combine
import RxSwift
import RxRelay

enum RequestStatus {
    case pending
    case accepted
    case declined
    case banned

    func toString(isFeed: Bool) -> String {
        switch self {
        case .pending:
            return ""
        case .accepted:
            return isFeed ? L10n.Invitations.subscribed : L10n.Invitations.accepted
        case .declined:
            return isFeed ? L10n.Invitations.dismissed : L10n.Invitations.declined
        case .banned:
            return L10n.Invitations.blocked
        }
    }

    func color() -> Color {
        switch self {
        case .pending:
            return Color(UIColor.white)
        case .accepted:
            return Color(UIColor.systemGreen)
        case .declined:
            return Color(UIColor.orange)
        case .banned:
            return Color(UIColor.systemRed)
        }
    }
}

enum RequestAction {
    case accept, discard, block
}

class RequestNameResolver: ObservableObject, Identifiable, Hashable {
    var bestName: String = "" // Name to be shown in the request list. It is either the swarm title or the names of every participant in the conversation.
    let id: String
    /*
     Name to be shown in the requests widget title on the smartList.
     It is either the swarm title or the name of the first participant.
     The request widget title is a name for every request,
     separated by commas.
     */
    var requestName = BehaviorRelay(value: "")
    let request: RequestModel
    var registeredNames = [String: String]() // Dictionary of jamiId and registered name
    let nameService: NameService
    let disposeBag = DisposeBag()
    var nameResolved = BehaviorRelay(value: false)

    init(request: RequestModel, nameService: NameService) {
        self.request = request
        self.id = request.getIdentifier()
        self.nameService = nameService
        self.setName()
    }

    private func setName() {
        if !request.name.isEmpty {
            updateNameOnMainThread(with: request.name)
            requestName.accept(request.name)
            self.nameResolved.accept(true)
        } else {
            handleNoInvitationName()
        }
    }

    private func updateNameOnMainThread(with name: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.bestName = name
        }
    }

    private func updateNameFromRegistered() {
        let newBestName = constructNameFromRegisteredNames()
        updateNameOnMainThread(with: newBestName)
        if let name = registeredNames.first {
            requestName.accept(name.value.isEmpty ? name.key : name.value)
        }
    }

    private func constructNameFromRegisteredNames() -> String {
        return registeredNames.enumerated()
            .map { _, element in
                let (jamiId, name) = element
                return name.isEmpty ? jamiId : name
            }
            .joined(separator: ", ")
    }

    private func handleNoInvitationName() {
        initializeParticipantEntries()
        updateNameFromRegistered()
        performLookup()
    }

    private func initializeParticipantEntries() {
        // Create a dictionary of participant IDs and names, so names can be updated when lookup is finished.
        for participant in request.participants {
            registeredNames[participant.jamiId] = ""
        }
    }

    private func performLookup() {
        for jamiId in registeredNames.keys {
            lookupUserName(jamiId: jamiId)
        }
    }

    private func lookupUserName(jamiId: String) {
        nameService.usernameLookupStatus.asObservable()
            .filter { lookupNameResponse in
                return lookupNameResponse.requestedName == jamiId
            }
            .take(1)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { lookupNameResponse in
                if lookupNameResponse.state == .found && !lookupNameResponse.name.isEmpty {
                    self.registeredNames[jamiId] = lookupNameResponse.name
                    self.updateNameFromRegistered()
                    self.nameResolved.accept(true)
                }
            })
            .disposed(by: disposeBag)

        nameService.lookupAddress(withAccount: request.accountId, nameserver: "", address: jamiId)
    }

    func getIdentifier() -> String {
        return request.getIdentifier()
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: RequestNameResolver, rhs: RequestNameResolver) -> Bool {
        return lhs.id == rhs.id
    }
}

class RequestRowViewModel: ObservableObject, Identifiable, Hashable {
    @Published var avatar: UIImage?
    @Published var receivedDate: String
    @Published var status: RequestStatus = .pending
    @Published var markedToRemove: Bool = false
    let avatarSize: CGFloat = Constants.defaultAvatarSize
    let request: RequestModel
    let id: String
    let nameResolver: RequestNameResolver
    let disposeBag = DisposeBag()
    private let profilesService: ProfilesService
    private var senderMember: GroupAvatarMember?
    private var selfMember: GroupAvatarMember?
    private var senderProfileName: String?
    private var senderRegisteredName: String?
    private let renderSubject = PublishSubject<Void>()

    init(request: RequestModel, nameResolver: RequestNameResolver,
         profilesService: ProfilesService, sharedSelfMember: BehaviorRelay<GroupAvatarMember?>) {
        self.nameResolver = nameResolver
        self.id = request.getIdentifier()
        self.request = request
        self.profilesService = profilesService
        self.receivedDate = request.receivedDate.conversationTimestamp()
        self.setAvatar()

        if !request.isCoredialog() {
            Observable.merge(
                nameResolver.nameResolved
                    .filter { $0 }
                    .map { _ in () }
                    .observe(on: MainScheduler.instance),
                renderSubject.asObservable()
            )
            .debounce(.milliseconds(50), scheduler: MainScheduler.instance)
            .subscribe(onNext: { [weak self] in
                self?.updateSenderMemberName()
                self?.setAvatar()
            })
            .disposed(by: disposeBag)
            subscribeSenderProfile()
            subscribeSenderRegisteredName()
            subscribeSharedSelfProfile(sharedSelfMember: sharedSelfMember)
        } else {
            nameResolver.nameResolved
                .startWith(nameResolver.nameResolved.value)
                .observe(on: MainScheduler.instance)
                .subscribe(onNext: { [weak self] resolved in
                    if resolved {
                        self?.updateSenderMemberName()
                        self?.setAvatar()
                    }
                })
                .disposed(by: disposeBag)
        }
    }

    private func subscribeSenderProfile() {
        guard let jamiId = request.participants.first?.jamiId else { return }
        let profileUri = "jami:" + jamiId
        profilesService.getProfile(uri: profileUri, accountId: request.accountId)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] profile in
                guard let self = self else { return }
                let trimmedAlias = profile.alias?.trimmingCharacters(in: .whitespacesAndNewlines)
                self.senderProfileName = (trimmedAlias?.isEmpty == false) ? trimmedAlias : nil
                let newMember = GroupAvatarMember.resolve(
                    profilePhoto: profile.photo,
                    profileName: self.senderProfileName,
                    registeredName: self.senderFallbackName(),
                    jamiId: jamiId
                )
                guard newMember != self.senderMember else { return }
                self.senderMember = newMember
                self.renderSubject.onNext(())
            })
            .disposed(by: disposeBag)
    }

    private func subscribeSenderRegisteredName() {
        // Only look up if the request carries a display name; no name means no registration to resolve.
        guard !request.name.isEmpty,
              let jamiId = request.participants.first?.jamiId else { return }

        nameResolver.nameService.usernameLookupStatus.asObservable()
            .filter { lookupNameResponse in
                lookupNameResponse.requestedName == jamiId
            }
            .take(1)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] lookupNameResponse in
                guard let self = self else { return }
                guard lookupNameResponse.state == .found,
                      !lookupNameResponse.name.isEmpty else { return }
                self.senderRegisteredName = lookupNameResponse.name
                self.updateSenderMemberName()
                self.setAvatar()
            })
            .disposed(by: disposeBag)

        nameResolver.nameService.lookupAddress(withAccount: request.accountId, nameserver: "", address: jamiId)
    }

    private func subscribeSharedSelfProfile(sharedSelfMember: BehaviorRelay<GroupAvatarMember?>) {
        sharedSelfMember
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] newMember in
                guard let self = self else { return }
                guard newMember != self.selfMember else { return }
                self.selfMember = newMember
                self.renderSubject.onNext(())
            })
            .disposed(by: disposeBag)
    }

    private func updateSenderMemberName() {
        guard let current = senderMember else { return }
        guard senderProfileName == nil else { return }
        guard let fallbackName = senderFallbackName() else { return }
        let updated = GroupAvatarMember(image: current.image, name: fallbackName)
        guard updated != current else { return }
        senderMember = updated
    }

    private func senderFallbackName() -> String? {
        if let senderRegisteredName = senderRegisteredName, !senderRegisteredName.isEmpty {
            return senderRegisteredName
        }
        if request.name.isEmpty {
            return nameResolver.bestName.isEmpty ? nil : nameResolver.bestName
        }
        return nil
    }

    private func setAvatar() {
        let newAvatar = createAvatar()
        DispatchQueue.main.async { [weak self] in
            self?.avatar = newAvatar
        }
    }

    private func createAvatar() -> UIImage {
        if let avatarData = nameResolver.request.avatar, let image = UIImage(data: avatarData) {
            return image
        } else if request.isCoredialog() {
            return UIImage.createContactAvatar(username: nameResolver.bestName, size: CGSize(width: avatarSize, height: avatarSize))
        } else if request.conversationType == .feed {
            return GroupAvatarRenderer.renderIcon(ConversationProfileKind.feed.symbol,
                                                  backgroundColor: avatarBackgroundColor(for: request.name),
                                                  totalSize: avatarSize)
        } else {
            let members = [senderMember, selfMember].compactMap { $0 }
            return GroupAvatarRenderer.render(members: members, totalSize: avatarSize)
        }
    }

    func requestAccepted() {
        self.status = .accepted
    }

    func requestDiscarded() {
        self.status = .declined
    }

    func requestBlocked() {
        self.status = .banned
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: RequestRowViewModel, rhs: RequestRowViewModel) -> Bool {
        return lhs.id == rhs.id
    }
}

class RequestsViewModel: ObservableObject {
    private let sharedSelfGroupMember = BehaviorRelay<GroupAvatarMember?>(value: nil)

    @Published var requestsRow = [RequestRowViewModel]()
    @Published var requestNames = ""
    @Published var unreadRequests = 0
    @Published var requestViewOpened = false
    var requestsNameResolvers = ThreadSafeArray<RequestNameResolver>(label: "com.requestsNameResolvers")// requests and resolved name
    @Published private(set) var category: ConversationCategory = .all

    var title: String {
        return category == .feeds ? L10n.Smartlist.availableFeeds : L10n.Smartlist.invitationReceived
    }

    var iconName: String {
        return category == .feeds ? category.chipSymbol : "envelope.badge"
    }

    var unreadRequestsAccessibilityLabel: String {
        let count = "\(unreadRequests)"
        if category == .feeds {
            return unreadRequests > 1 ? L10n.Accessibility.pendingFeedsRowPlural(count) : L10n.Accessibility.pendingFeedsRowSingular(count)
        }
        return unreadRequests > 1 ? L10n.Accessibility.pendingRequestsRowPlural(count) : L10n.Accessibility.pendingRequestsRowSingular(count)
    }

    var unreadRequestsAccessibilityHint: String {
        return category == .feeds ? L10n.Accessibility.pendingFeedsRowHint : L10n.Accessibility.pendingRequestsRowHint
    }

    let requestsService: RequestsService
    let conversationService: ConversationsService
    let accountService: AccountsService
    let contactsService: ContactsService
    let presenceService: PresenceService
    let injectionBar: InjectionBag
    let nameService: NameService

    let disposeBag = DisposeBag()
    var titleDisposeBag = DisposeBag()

    init(injectionBag: InjectionBag) {
        self.requestsService = injectionBag.requestsService
        self.conversationService = injectionBag.conversationsService
        self.accountService = injectionBag.accountService
        self.nameService = injectionBag.nameService
        self.contactsService = injectionBag.contactsService
        self.presenceService = injectionBag.presenceService
        self.injectionBar = injectionBag
        self.subscribeToNewRequests()
        self.bindSharedGroupRequestSelfAvatar()
    }

    private func bindSharedGroupRequestSelfAvatar() {
        let profileService = injectionBar.profileService
        Observable.merge(
            Observable.just(accountService.currentAccount),
            accountService.currentAccountChanged.asObservable()
        )
        .observe(on: MainScheduler.instance)
        .flatMapLatest { account -> Observable<GroupAvatarMember?> in
            guard let account = account else {
                return Observable.just(nil)
            }
            return profileService.getAccountProfile(accountId: account.id)
                .map { profile in
                    GroupAvatarMember.resolve(
                        profilePhoto: profile.photo,
                        profileName: profile.alias,
                        registeredName: account.registeredName,
                        jamiId: account.jamiId
                    )
                }
                .map { Optional($0) }
        }
        .distinctUntilChanged()
        .subscribe(onNext: { [weak self] member in
            self?.sharedSelfGroupMember.accept(member)
        })
        .disposed(by: disposeBag)
    }

    func subscribeToNewRequests() {
        let conversationsStream = conversationService.conversations
            .share()
            .startWith(conversationService.currentConversations)

        let requestsStream = requestsService.requests.asObservable()

        let unhandledRequests = Observable.combineLatest(requestsStream, conversationsStream) {
            [weak self] requests, conversations -> [RequestModel] in
            guard let self = self, let account = self.accountService.currentAccount else {
                return []
            }
            return self.filterRequestsNotInConversations(requests: requests, conversations: conversations, accountId: account.id)
        }

        unhandledRequests
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] newRequests in
                self?.processNewRequests(newRequests)
            })
            .disposed(by: disposeBag)
    }

    private func filterRequestsNotInConversations(requests: [RequestModel], conversations: [ConversationModel], accountId: String) -> [RequestModel] {
        let conversationIds = Set(conversations.map { $0.id })
        return requests.filter { $0.accountId == accountId && !conversationIds.contains($0.conversationId) }
    }

    private func processNewRequests(_ newRequests: [RequestModel]) {
        let newItems = self.findNewRequests(from: newRequests)
        let outdatedItems = self.findOutdatedRequests(comparedTo: newRequests)

        self.removeOutdatedItems(outdatedItems)
        self.addNewRequests(newItems)
        self.sortRequestsByReceivedDate()

        self.updateUnreadCount()
        if visibleRequests().isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self = self else { return }
                self.requestViewOpened = false
            }
        }
        if newItems.isEmpty && outdatedItems.isEmpty {
            // Skip updating requestNames if there are no new or outdated items.
            return
        }
        observeRequestNames()
    }

    private func findNewRequests(from newRequests: [RequestModel]) -> [RequestModel] {
        return newRequests.filter { newItem in
            !self.requestsNameResolvers.contains { $0.request.getIdentifier() == newItem.getIdentifier() }
        }
    }

    private func findOutdatedRequests(comparedTo newRequests: [RequestModel]) -> [RequestNameResolver] {
        return self.requestsNameResolvers.filter { oldItem in
            !newRequests.contains { $0.getIdentifier() == oldItem.request.getIdentifier() }
        }
    }

    private func removeOutdatedItems(_ items: [RequestNameResolver]) {
        let identifiers = Set(items.map { $0.request.getIdentifier() })
        self.requestsNameResolvers.removeAll { identifiers.contains($0.request.getIdentifier()) }
        self.markRowsForRemoval(with: identifiers)
    }

    private func markRowsForRemoval(with identifiers: Set<String>) {
        identifiers.forEach { identifier in
            for row in requestsRow where row.request.getIdentifier() == identifier {
                withAnimation(.easeInOut(duration: 0.2)) {
                    row.markedToRemove = true
                }
                self.scheduleRowRemoval(identifier)
            }
        }
    }

    private func scheduleRowRemoval(_ identifier: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self = self else { return }
            withAnimation(.easeInOut(duration: 0.5)) {
                self.requestsRow.removeAll { $0.request.getIdentifier() == identifier }
            }
        }
    }

    private func addNewRequests(_ newRequests: [RequestModel]) {
        let newViewModels = newRequests.map { RequestNameResolver(request: $0, nameService: self.nameService) }
        self.requestsNameResolvers.append(contentsOf: newViewModels)
        if requestViewOpened {
            for nameResolver in newViewModels where isVisible(nameResolver) {
                requestsRow.append(makeRowViewModel(nameResolver: nameResolver))
            }
        }
    }

    private func sortRequestsByReceivedDate() {
        self.requestsNameResolvers.sort(by: { $0.request.receivedDate < $1.request.receivedDate })
    }

    func show(_ category: ConversationCategory) {
        guard self.category != category else { return }
        self.category = category
        self.updateUnreadCount()
        self.observeRequestNames()
    }

    private func isVisible(_ nameResolver: RequestNameResolver) -> Bool {
        return category.includes(nameResolver.request.conversationType)
    }

    private func visibleRequests() -> [RequestNameResolver] {
        return self.requestsNameResolvers.filter { self.isVisible($0) }
    }

    private func updateUnreadCount() {
        self.unreadRequests = self.visibleRequests().count
    }

    private func observeRequestNames() {
        self.titleDisposeBag = DisposeBag()
        let visible = visibleRequests()
        guard !visible.isEmpty else {
            self.requestNames = ""
            return
        }

        // Create a combined observable for request names
        Observable.combineLatest(visible.map { $0.requestName.asObservable() })
            .map { names in names.joined(separator: ", ") }
            .subscribe(onNext: { combinedNames in
                DispatchQueue.main.async { [weak self] in
                    self?.requestNames = combinedNames
                }
            })
            .disposed(by: self.titleDisposeBag)
    }

    // MARK: - presenting requests list

    func presentRequests() {
        // When the list of requests is presented, maintain the same number of requests.
        // Create rows from the current requests so that the list does not change as requests are processed.
        generateRequestRows()
        requestViewOpened.toggle()
    }

    func generateRequestRows() {
        requestsRow = [RequestRowViewModel]()
        for nameResolver in visibleRequests() {
            requestsRow.append(makeRowViewModel(nameResolver: nameResolver))
        }
    }

    private func makeRowViewModel(nameResolver: RequestNameResolver) -> RequestRowViewModel {
        return RequestRowViewModel(
            request: nameResolver.request,
            nameResolver: nameResolver,
            profilesService: injectionBar.profileService,
            sharedSelfMember: sharedSelfGroupMember
        )
    }

    // MARK: - request actions

    func accept(requestRow: RequestRowViewModel) {
        processRequest(requestRow, action: .accept) {
            if requestRow.request.isCoredialog(), let jamiId = requestRow.request.participants.first?.jamiId {
                self.presenceService.subscribeBuddy(withAccountId: requestRow.request.accountId, withJamiId: jamiId, withFlag: true)
            }
        }
    }

    func discard(requestRow: RequestRowViewModel) {
        processRequest(requestRow, action: .discard)
    }

    func block(requestRow: RequestRowViewModel) {
        processRequest(requestRow, action: .block) {
            guard let jamiId = requestRow.request.participants.first?.jamiId else { return }
            self.removeContactAndBan(jamiId: jamiId, accountId: requestRow.request.accountId)
        }
    }

    private func processRequest(_ requestRow: RequestRowViewModel, action: RequestAction, completion: (() -> Void)? = nil) {
        let requestServiceAction = (action == .accept) ? requestsService.acceptConverversationRequest : requestsService.discardConverversationRequest

        requestServiceAction(requestRow.request.conversationId, requestRow.request.accountId)
            .subscribe(
                onError: { error in
                    print("Error processing request: \(error.localizedDescription)")
                },
                onCompleted: { [weak requestRow] in
                    guard let requestRow = requestRow else { return }
                    switch action {
                    case .accept:
                        requestRow.requestAccepted()
                        completion?()
                    case .discard:
                        requestRow.requestDiscarded()
                    case .block:
                        requestRow.requestBlocked()
                        completion?()
                    }
                }
            )
            .disposed(by: disposeBag)
    }

    private func removeContactAndBan(jamiId: String, accountId: String) {
        contactsService.removeContact(withId: jamiId, ban: true, withAccountId: accountId)
            .subscribe()
            .disposed(by: disposeBag)
    }
}
