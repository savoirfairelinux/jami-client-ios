/*
 *  Copyright (C) 2024-2026 Savoir-faire Linux Inc.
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
import SwiftUI
import RxSwift
import RxRelay
import Combine

class ConversationStatePublisher: StatePublisher<ConversationState> {
    func showDialpad() {
        self.stateSubject.onNext(ConversationState.showDialpad(inCall: false))
    }

    func createSwarm(onCreated: ((_ conversationId: String) -> Void)? = nil) {
        self.stateSubject.onNext(ConversationState.createSwarm(onCreated: onCreated))
    }

    func createFeed() {
        self.stateSubject.onNext(ConversationState.createFeed)
    }

    func scanQRCode() {
        self.stateSubject.onNext(ConversationState.qrCode)
    }

    func openAboutJami() {
        self.stateSubject.onNext(ConversationState.openAboutJami)
    }

    func createAccount() {
        self.stateSubject.onNext(ConversationState.createNewAccount)
    }
}

enum SmartListBarAction {
    case toggleAccounts
    case compose
    case contacts
}

// swiftlint:disable type_body_length
class ConversationsViewModel: ObservableObject {
    struct SearchFlowState: Equatable {
        var text = ""
        var isActive = false
        var isSearchBarDisabled = false
    }

    // temporary conversation for jami or sip
    @Published var temporaryConversation: ConversationRowVM? {
        didSet { updateSearchStatusIfNeeded() }
    }
    // jams search  result
    @Published var jamsSearchResult = [ConversationRowVM]() {
        didSet { updateSearchStatusIfNeeded() }
    }

    // conversation for blocked contact
    @Published var blockedConversation: ConversationRowVM? {
        didSet { updateSearchStatusIfNeeded() }
    }
    @Published var publicDirectoryTitle = L10n.Smartlist.results
    @Published var publicDirectoryHint = L10n.Smartlist.publicDirectoryHint
    @Published var searchingLabel = ""
    @Published var connectionState: ConnectionType = .connected
    @Published var searchQuery: String = ""
    @Published private(set) var searchFlow = SearchFlowState()
    @Published var searchStatus: SearchStatus = .notSearching

    private let conversationsSource: ConversationDataSource

    @Published var filteredConversations: [ConversationRowVM] = []
    @Published private(set) var categories: [ConversationCategory] = []
    @Published private(set) var category: ConversationCategory = .all
    @Published private(set) var unreadCategories: Set<ConversationCategory> = []
    @Published private(set) var conversationsLoaded = false
    @Published var selectedConversationId: String?

    /// Identity of the conversations `List`. Changing this (on account switch)
    /// forces SwiftUI to discard and rebuild the entire list, releasing the
    /// previous account's row hosting views (and the view models they retain in
    /// the `UITableView` reuse pool) so they can deinit.
    @Published var currentAccountId: String = ""

    var disposeBag = DisposeBag()
    let requestsService: RequestsService
    let accountsService: AccountsService
    let networkService: NetworkService
    let injectionBag: InjectionBag
    private let destructiveActionExecutor: ConversationDestructiveActionExecutor

    lazy var accountsModel: AccountsViewModel = {
        return AccountsViewModel(
            accountService: self.injectionBag.accountService,
            profileService: self.injectionBag.profileService,
            nameService: self.injectionBag.nameService,
            stateEmitter: self.stateEmitter
        )
    }()

    lazy var requestsModel: RequestsViewModel = {
        return RequestsViewModel(injectionBag: self.injectionBag)
    }()

    lazy var searchModel: JamiSearchViewModel = {
        return JamiSearchViewModel(
            with: self.injectionBag,
            source: self.conversationsSource,
            searchOnlyExistingConversations: false
        )
    }()

    let stateEmitter: ConversationStatePublisher
    let barActions = PassthroughSubject<SmartListBarAction, Never>()

    required init(with injectionBag: InjectionBag, conversationsSource: ConversationDataSource, stateEmitter: ConversationStatePublisher) {
        self.injectionBag = injectionBag
        self.requestsService = injectionBag.requestsService
        self.accountsService = injectionBag.accountService
        self.networkService = injectionBag.networkService
        self.destructiveActionExecutor = ConversationDestructiveActionExecutor(injectionBag: injectionBag)
        self.currentAccountId = injectionBag.accountService.currentAccount?.id ?? ""
        self.stateEmitter = stateEmitter
        self.conversationsSource = conversationsSource
        self.setupNewConversationHandler()
        self.observeSearchModelUpdates()
        self.observeNetworkState()
        self.observeAccountChange()
        self.setupFilteredConversations()
        self.updateDirectoryCopy(for: self.accountsService.currentAccount)
        self.resetCategory(for: self.accountsService.currentAccount)
    }

    var listsEveryCategory: Bool {
        return category == .all || searchFlow.isActive
    }

    private func setupFilteredConversations() {
        Publishers.CombineLatest4($searchQuery,
                                  conversationsSource.$rows,
                                  $category,
                                  $searchFlow.map(\.isActive).removeDuplicates())
            .map { searchQuery, rows, category, isSearching in
                let scoped = isSearching ? rows : rows.filter { category.includes($0.conversation.type) }
                if searchQuery.isEmpty {
                    return scoped
                } else {
                    return scoped.filter { $0.matches(searchQuery) }
                }
            }
            .assign(to: &$filteredConversations)

        conversationsSource.$rows
            .map { rows -> AnyPublisher<Set<ConversationCategory>, Never> in
                Publishers.MergeMany(rows.map { $0.$unreadMessages.dropFirst().map { _ in () } })
                    .prepend(())
                    // @Published emits before the property is set; read the counts once it has been.
                    .receive(on: DispatchQueue.main)
                    .map { ConversationCategory.withUnread(rows.map { (type: $0.conversation.type, unreadMessages: $0.unreadMessages) }) }
                    .eraseToAnyPublisher()
            }
            .switchToLatest()
            .removeDuplicates()
            .assign(to: &$unreadCategories)

        conversationsSource.$loadedAccountId
            .combineLatest($currentAccountId)
            .map { loadedAccountId, currentAccountId in loadedAccountId == currentAccountId }
            .removeDuplicates()
            .assign(to: &$conversationsLoaded)
    }

    private func observeSearchModelUpdates() {
        searchModel
            .temporaryConversation
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] conversation in
                guard let self = self else { return }
                self.temporaryConversation = conversation
            })
            .disposed(by: self.disposeBag)

        searchModel
            .blockedConversation
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] conversation in
                guard let self = self else { return }
                self.blockedConversation = conversation
            })
            .disposed(by: self.disposeBag)

        searchModel
            .jamsTemporaryResults
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] conversations in
                guard let self = self else { return }
                self.jamsSearchResult = conversations
            })
            .disposed(by: self.disposeBag)
        searchModel
            .searchStatus
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] status in
                guard let self = self else { return }
                self.updateSearchStatus(with: status)
            })
            .disposed(by: self.disposeBag)
    }

    private func observeAccountChange() {
        accountsService.currentAccountChanged
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] account in
                guard let self = self else { return }
                self.currentAccountId = account?.id ?? ""
                self.updateDirectoryCopy(for: account)
                self.resetCategory(for: account)
            })
            .disposed(by: disposeBag)
    }

    func select(_ category: ConversationCategory) {
        guard self.category != category, categories.contains(category) else { return }
        self.category = category
        requestsModel.show(category)
    }

    private func resetCategory(for account: AccountModel?) {
        categories = ConversationCategory.available(isSipAccount: account?.type == .sip)
        category = .all
        requestsModel.show(category)
    }

    private func updateDirectoryCopy(for account: AccountModel?) {
        let isJams = account?.isJams == true
        publicDirectoryTitle = isJams ? L10n.Smartlist.jamsResults : L10n.Smartlist.results
        publicDirectoryHint = isJams ? L10n.Smartlist.jamsDirectoryHint : L10n.Smartlist.publicDirectoryHint
    }

    private func observeNetworkState() {
        networkService.connectionState
            .startWith(networkService.connectionState.value)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] state in
                self?.connectionState = state
            })
            .disposed(by: self.disposeBag)
    }

    private func setupNewConversationHandler() {
        conversationsSource.onNewRowCreated = { [weak self] conversationModel in
            guard let self = self else { return }
            self.conversationFromTemporaryCreated(conversation: conversationModel)
        }

        conversationsSource.getTemporaryConversation = { [weak self] conversation in
            guard let self = self else { return nil }
            return self.findMatchingTemporaryConversation(for: conversation)
        }
    }

    private func findMatchingTemporaryConversation(for conversation: ConversationModel) -> ConversationRowVM? {
        if let tempConversation = temporaryConversation, tempConversation.conversation.isCoreDialogMatch(conversation: conversation) {
            return tempConversation
        }
        return jamsSearchResult.first { $0.conversation.isCoreDialogMatch(conversation: conversation) }
    }

    func conversationFromTemporaryCreated(conversation: ConversationModel) {
        guard findMatchingTemporaryConversation(for: conversation) != nil else { return }

        DispatchQueue.main.async {[weak self] in
            guard let self = self else { return }
            if self.presentedConversation.isTemporaryPresented() {
                self.presentedConversation.resetPresentedConversation()
            }
            self.dismissSearch()
        }
    }

    func showConversation(withRow row: ConversationRowVM,
                          publisher: ConversationStatePublisher) {
        markConversationPresented(row)
        let state = ConversationState
            .conversationDetail(row: row)
        publisher.emitState(state)
    }

    func showAccount(publisher: ConversationStatePublisher) {
        guard let account = accountsService.currentAccount else { return }
        let state = ConversationState.showAccountSettings(account: account)
        publisher.emitState(state)
    }

    func showConversationFromQRCode(jamiId: String,
                                    publisher: ConversationStatePublisher) {
        // Ensure there is a current account available
        guard let account = accountsService.currentAccount else { return }

        // Attempt to find an existing one-to-one conversation with the specified jamiId
        if let existingConversation = conversationsSource.rows.first(where: {
            $0.conversation.isCoredialog() && $0.conversation.getParticipants().first?.jamiId == jamiId
        }) {
            // Update and show the existing conversation
            markConversationPresented(existingConversation)
            let state = ConversationState
                .conversationDetail(row: existingConversation)
            publisher.emitState(state)
            return
        }

        // Attempt to find blocked conversation
        if let blockedConversation = conversationsSource.blockedRows.first(where: { $0.isCoreConversationWith(jamiId: jamiId) }) {
            markConversationPresented(blockedConversation)
            let state = ConversationState
                .conversationDetail(row: blockedConversation)
            publisher.emitState(state)
            return
        }

        // Create a new temporary swarm conversation since no existing one matched
        let tempConversation = createTemporarySwarmConversation(with: jamiId, accountId: account.id)
        temporaryConversation = tempConversation
        markConversationPresented(tempConversation)
        let state = ConversationState
            .conversationDetail(row: tempConversation)
        publisher.emitState(state)
    }

    private func createTemporarySwarmConversation(with hash: String, accountId: String) -> ConversationRowVM {
        let uri = JamiURI.init(schema: URIType.ring, infoHash: hash)
        let isSelf = self.accountsService.getAccount(fromAccountId: accountId)?.jamiId == hash
        let conversation = ConversationModel(withParticipantUri: uri,
                                             accountId: accountId,
                                             type: .oneToOne,
                                             isLocal: isSelf)
        let newConversation = ConversationRowVM(with: self.injectionBag)
        newConversation.userName.accept(hash)
        newConversation.conversation = conversation
        newConversation.isTemporary = true
        return newConversation
    }

    func isSipAccount() -> Bool {
        guard let account = self.accountsService.currentAccount else { return false }
        return account.type == .sip
    }

    func showSipConversation(withNumber number: String,
                             publisher: ConversationStatePublisher) {
        guard let account = self.accountsService
                .currentAccount else {
            return
        }
        let uri = JamiURI.init(schema: URIType.sip,
                               infoHash: number,
                               account: account)
        let conversation = ConversationModel(withParticipantUri: uri,
                                             accountId: account.id,
                                             hash: number,
                                             type: .sip)
        let newConversation = ConversationRowVM(with: self.injectionBag)
        newConversation.conversation = conversation
        let state = ConversationState
            .conversationDetail(row: newConversation)
        publisher.emitState(state)
    }

    func isSelected(_ row: ConversationRowVM) -> Bool {
        guard let id = row.conversation?.id, !id.isEmpty else { return false }
        return id == selectedConversationId
    }

    func performDestructiveAction(_ action: ConversationDestructiveAction, row: ConversationRowVM) {
        guard let conversation = row.conversation else { return }
        destructiveActionExecutor.perform(action, on: conversation)
    }

    // MARK: - PresentedConversation
    struct PresentedConversation {
        let temporaryConversationId = "temporary"
        var presentedId: String = ""

        mutating func updatePresentedConversation(row: ConversationRowVM) {
            if row.conversation.id.isEmpty {
                presentedId = temporaryConversationId
            } else {
                presentedId = row.conversation.id
            }
        }

        func isTemporaryPresented() -> Bool {
            return self.presentedId == temporaryConversationId
        }

        mutating func resetPresentedConversation() {
            self.presentedId = ""
        }
    }

    var presentedConversation = PresentedConversation()

    /// Set while a conversation opened from search results is on screen, holding the
    /// query to restore on return. `nil` means search closed for another reason and
    /// the query should be cleared instead.
    private var suspendedSearchQuery: String?

    private func markConversationPresented(_ row: ConversationRowVM) {
        presentedConversation.updatePresentedConversation(row: row)
        if searchFlow.isActive {
            suspendedSearchQuery = searchQuery
        }
    }

    func smartListDidReappear() -> Bool {
        presentedConversation.resetPresentedConversation()
        let suspended = suspendedSearchQuery
        suspendedSearchQuery = nil
        return !(suspended ?? "").isEmpty
    }

    // MARK: - Search
    func updateSearchText(_ text: String) {
        searchFlow.text = text
        performSearch(query: text.lowercased())
    }

    func startSwarmCreation() {
        stateEmitter.createSwarm(onCreated: { [weak self] _ in
            self?.dismissSearch()
        })
    }

    func setSearchActive(_ isActive: Bool) {
        searchFlow.isActive = isActive
        if isActive {
            // Fresh session: drop any restore a previous return failed to consume.
            suspendedSearchQuery = nil
            return
        }
        // Closing search clears the query, unless a result was opened from it — then
        // markConversationPresented snapshotted the query and we keep it to restore.
        guard suspendedSearchQuery == nil else { return }
        searchFlow.text = ""
        performSearch(query: "")
    }

    func setSearchBarDisabled(_ isDisabled: Bool) {
        searchFlow.isSearchBarDisabled = isDisabled
    }

    private func dismissSearch() {
        suspendedSearchQuery = nil
        searchFlow = SearchFlowState(text: "", isActive: false, isSearchBarDisabled: true)
        performSearch(query: "")
    }

    func performSearch(query: String) {
        self.searchQuery = query
        searchModel.searchBarText.accept(query)
    }

    private func updateSearchStatus(with status: SearchStatus? = nil) {
        if let status = status {
            switch status {
            case .noResult:
                evaluateSearchResults()
            default:
                searchStatus = status
            }
        } else {
            evaluateSearchResults()
        }
    }

    private func updateSearchStatusIfNeeded() {
        guard let account = self.accountsService.currentAccount else { return }
        if searchQuery.count > 2 || account.isJams || isSipAccount() {
            evaluateSearchResults()
        } else {
            searchStatus = .invalidId
        }
    }

    private func evaluateSearchResults() {
        if temporaryConversation != nil {
            searchStatus = .foundTemporary
        } else if !jamsSearchResult.isEmpty {
            searchStatus = .foundJams
        } else {
            searchStatus = .noResult
        }
    }

    // MARK: - menu settings

    func donate() {
        SharedActionsPresenter.openDonationLink()
    }

    var accountInfoToShare: String {
        return self.accountsService.accountInfoToShare?.joined(separator: "\n") ?? ""
    }
}
// swiftlint:enable type_body_length
