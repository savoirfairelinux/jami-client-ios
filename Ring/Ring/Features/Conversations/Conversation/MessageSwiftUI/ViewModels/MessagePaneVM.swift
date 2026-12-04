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

import UIKit
import Combine
import RxSwift
import RxRelay

/// The message pane of a screen: the timeline, the composer with voice
/// recording, and the actions on messages, kept in step with the
/// conversation's permissions, colour, and blocked and ended states. A
/// conversation and a thread each show one.
final class MessagePaneVM: ObservableObject {
    let timeline: MessageTimelineVM
    let composer: MessagePanelVM
    let voiceRecording: VoiceRecordingVM
    let actionHandler: MessageActionHandler
    let transferHelper: TransferHelper

    @Published private(set) var color = UIColor.defaultSwarmColor
    @Published private(set) var isBlocked = false
    @Published private(set) var isConversationEnded = false {
        didSet {
            guard oldValue != isConversationEnded else { return }
            self.timeline.isConversationEnded = isConversationEnded
        }
    }
    @Published var screenTapped = false
    /// The top of the composer in window coordinates, for gestures and previews.
    var composerTopY: CGFloat = 0

    private let navigationSubject = PublishSubject<State>()
    /// Navigation the pane asks for, from its message actions and its composer,
    /// for the screen's coordinator.
    var navigation: Observable<State> {
        return Observable.merge(actionHandler.navigation, navigationSubject.asObservable())
    }

    private let composerStateSubject = PublishSubject<State>()
    /// What the composer asks its screen to present: pickers, recording, location.
    var composerState: Observable<State> {
        return composerStateSubject.asObservable()
    }

    private var permissions = ConversationPermissions.unrestricted {
        didSet {
            guard oldValue != permissions else { return }
            self.composer.permissions = permissions
            self.timeline.permissions = permissions
        }
    }

    private let conversationService: ConversationsService
    private let accountService: AccountsService
    private let contactsService: ContactsService
    private let presenceService: PresenceService
    private let destructiveActionExecutor: ConversationDestructiveActionExecutor
    private let conversationSource: BehaviorRelay<ConversationModel?>
    private var conversation: ConversationModel? {
        return conversationSource.value
    }
    private var conversationDisposeBag = DisposeBag()
    private var swarmInfoDisposeBag = DisposeBag()
    private let disposeBag = DisposeBag()
    private var cancellables = Set<AnyCancellable>()

    init(injectionBag: InjectionBag, row: ConversationRowVM, filter: TimelineFilter = .conversation) {
        let conversation = row.conversationChanges
        self.conversationService = injectionBag.conversationsService
        self.accountService = injectionBag.accountService
        self.contactsService = injectionBag.contactsService
        self.presenceService = injectionBag.presenceService
        self.destructiveActionExecutor = ConversationDestructiveActionExecutor(injectionBag: injectionBag)
        self.conversationSource = conversation
        self.transferHelper = TransferHelper(injectionBag: injectionBag)
        self.composer = MessagePanelVM(injectionBag: injectionBag, conversation: conversation,
                                       messagePanelState: self.composerStateSubject)
        self.voiceRecording = VoiceRecordingVM(injectionBag: injectionBag,
                                               transferHelper: self.transferHelper,
                                               conversation: conversation,
                                               messagePanelState: self.composerStateSubject)
        self.actionHandler = MessageActionHandler(injectionBag: injectionBag, conversation: conversation,
                                                  composer: self.composer, voiceRecording: self.voiceRecording)
        self.timeline = MessageTimelineVM(injectionBag: injectionBag, transferHelper: self.transferHelper,
                                          actionHandler: self.actionHandler, conversation: conversation,
                                          filter: filter)
        self.voiceRecording.onSend = self.composer.send
        self.voiceRecording.onStart = self.composer.discardDraftAttachments
        self.actionHandler.attach(timeline: self.timeline)
        self.subscribePreferenceUpdates()
        self.subscribeStates(of: row)
    }

    private func subscribeStates(of row: ConversationRowVM) {
        row.$isBlocked
            .receive(on: DispatchQueue.main)
            .sink { [weak self] blocked in
                self?.isBlocked = blocked
            }
            .store(in: &cancellables)
        row.swarmInfoChanges
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] swarmInfo in
                guard let self = self else { return }
                self.swarmInfoDisposeBag = DisposeBag()
                swarmInfo?.conversationEnded
                    .observe(on: MainScheduler.instance)
                    .subscribe(onNext: { [weak self] isEnded in
                        self?.isConversationEnded = isEnded
                    })
                    .disposed(by: self.swarmInfoDisposeBag)
            })
            .disposed(by: disposeBag)
    }

    func load(_ conversation: ConversationModel) {
        self.conversationDisposeBag = DisposeBag()
        conversation.infoChanges
            .map { $0.permissions }
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] permissions in
                self?.permissions = permissions
            })
            .disposed(by: self.conversationDisposeBag)
        self.subscribeType(of: conversation)
        self.updatePreferences(of: conversation)
        self.composer.canWriteDocuments = conversation.isSwarm()
        self.permissions = conversation.permissions
        self.timeline.load(conversation)
    }

    private func subscribeType(of conversation: ConversationModel) {
        conversation.infoChanges
            .map { $0.type == .feed }
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] isFeed in
                self?.composer.isFeed = isFeed
            })
            .disposed(by: self.conversationDisposeBag)
    }

    func subscribeScreenTapped(screenTapped: Observable<Bool>) {
        screenTapped
            .subscribe(onNext: { [weak self] tapped in
                self?.screenTapped = tapped
            })
            .disposed(by: self.disposeBag)
    }

    var removeConversationTitle: String {
        conversation.map { ConversationDestructiveAction.removeConversation.title(for: $0) } ?? ""
    }

    var removeConversationConfirmation: String {
        conversation.map { ConversationDestructiveAction.removeConversation.confirmationMessage(for: $0) } ?? ""
    }

    var removeConversationButtonTitle: String {
        conversation.map { ConversationDestructiveAction.removeConversation.confirmationButtonTitle(for: $0) } ?? ""
    }

    func removeConversation() {
        guard let conversation = conversation else { return }
        destructiveActionExecutor.perform(.removeConversation, on: conversation)
    }

    func unblock() {
        guard let conversation = conversation,
              let account = accountService.getAccount(fromAccountId: conversation.accountId),
              conversation.isCoredialog(),
              let jamiId = conversation.getParticipants().first?.jamiId,
              let contact = contactsService.contact(withHash: jamiId) else {
            return
        }

        contactsService.unbanContact(contact: contact, account: account)
        presenceService.subscribeBuddy(withAccountId: account.id,
                                       withJamiId: contact.hash,
                                       withFlag: true)
    }

    /// Opens the video recorder. The composer sends the recording, as a reply
    /// when it has a reply target.
    func recordVideoFile() {
        closeAllPlayers()
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let conversation = self.conversation else { return }
            let replyingTo = self.composer.messageToReply == nil ? nil : self.composer.inReplyTo
            let presenter = self.actionHandler.mediaPreviewPresentationHost?()
            self.navigationSubject.onNext(ConversationState.recordFile(conversation: conversation,
                                                                       replyingTo: replyingTo,
                                                                       presenter: presenter,
                                                                       onSend: self.composer.send))
        }
    }

    func closeAllPlayers() {
        self.transferHelper.closeAllPlayers()
    }

    private func subscribePreferenceUpdates() {
        self.conversationService
            .sharedResponseStream
            .filter { [weak self] event in
                guard let conversation = self?.conversationSource.value else { return false }
                return event.eventType == ServiceEventType.conversationPreferencesUpdated &&
                    event.getEventInput(ServiceEventInput.accountId) == conversation.accountId &&
                    event.getEventInput(ServiceEventInput.conversationId) == conversation.id
            }
            .subscribe(onNext: { [weak self] _ in
                guard let conversation = self?.conversationSource.value else { return }
                self?.updatePreferences(of: conversation)
            })
            .disposed(by: self.disposeBag)
    }

    private func updatePreferences(of conversation: ConversationModel) {
        let preferences = conversation.preferences
        let color = UIColor(hexString: preferences.color)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if let color = color, self.color != color {
                self.color = color
                self.timeline.swarmColor = color
            }
            self.composer.defaultEmoji = preferences.symbol
        }
    }
}
