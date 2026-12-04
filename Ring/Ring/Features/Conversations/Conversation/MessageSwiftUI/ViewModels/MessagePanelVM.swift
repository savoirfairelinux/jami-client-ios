/*
 *  Copyright (C) 2024 - 2025 Savoir-faire Linux Inc.
 *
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

struct OutgoingMessage {
    enum Content {
        case text(String)
        case data(displayName: String, data: Data)
        case file(path: String, displayName: String, readyAfter: TimeInterval = 0)
    }

    let content: Content
    let parentId: String
}

struct DraftAttachment: Identifiable {
    enum Kind {
        case image
        case video
        case document
    }

    enum Status {
        case loading
        case ready(OutgoingMessage.Content)
        case failed
    }

    static let thumbnailSize: CGFloat = 64
    static let previewSize: CGFloat = 120

    let id = UUID()
    let displayName: String
    let kind: Kind
    var status: Status = .loading
    var thumbnail: UIImage?

    var isLoading: Bool {
        if case .loading = status { return true }
        return false
    }

    var readyContent: OutgoingMessage.Content? {
        if case .ready(let content) = status { return content }
        return nil
    }

    var isFailed: Bool {
        if case .failed = status { return true }
        return false
    }
}

struct DraftAttachmentOverflow {
    let cover: DraftAttachment
    let count: Int
    let isLoading: Bool
    let hasFailure: Bool
}

struct DraftAttachmentStrip {
    static let minimumSlots = 2

    let visible: [DraftAttachment]
    let overflow: DraftAttachmentOverflow?

    init(attachments: [DraftAttachment], availableWidth: CGFloat, tileSize: CGFloat, spacing: CGFloat) {
        let slots = max(Self.minimumSlots, Self.fittingTiles(width: availableWidth, tileSize: tileSize, spacing: spacing))
        guard attachments.count > slots else {
            visible = attachments
            overflow = nil
            return
        }
        visible = Array(attachments.prefix(slots - 1))
        let hidden = attachments.dropFirst(slots - 1)
        overflow = DraftAttachmentOverflow(cover: hidden[hidden.startIndex],
                                           count: hidden.count,
                                           isLoading: hidden.contains(where: { $0.isLoading }),
                                           hasFailure: hidden.contains(where: { $0.isFailed }))
    }

    private static func fittingTiles(width: CGFloat, tileSize: CGFloat, spacing: CGFloat) -> Int {
        let step = tileSize + spacing
        guard width.isFinite, width > 0, step > 0 else { return 0 }
        return Int(((width + spacing) / step).rounded(.down))
    }
}

enum MessagePanelState: State {
    case sendPhoto
    case openGalery
    case shareLocation
    case recordVido
    case sendFile
    case newCollabDocument
    case microphonePermissionDenied

    func toString() -> String {
        switch self {
        case .openGalery:
            return L10n.Alerts.uploadPhoto
        case .shareLocation:
            return L10n.Alerts.locationSharing
        case .recordVido:
            return L10n.Alerts.recordVideoMessage
        case .sendFile:
            return L10n.Alerts.uploadFile
        case .sendPhoto:
            return L10n.Alerts.sendPhoto
        case .newCollabDocument:
            return L10n.Collab.newDocument
        default:
            return ""
        }
    }

    func imageName() -> String {
        switch self {
        case .openGalery:
            return "photo"
        case .shareLocation:
            return "location"
        case .recordVido:
            return "camera"
        case .sendFile:
            return "doc"
        case .sendPhoto:
            return "camera"
        case .newCollabDocument:
            return "square.and.pencil"
        default:
            return ""
        }

    }
}

class MessagePanelVM: ObservableObject, MessageAppearanceProtocol {

    @Published private var conversationName = ""
    @Published var defaultEmoji = ConversationPreferences.defaultSymbol
    @Published var messageToReply: MessageContentVM?
    @Published var messageToEdit: MessageContentVM?
    @Published var isEdit: Bool = false
    @Published var avatarImage: UIImage?
    @Published var inReplyTo = ""
    @Published private(set) var quote: MessageReplyTargetVM?
    @Published private(set) var quoteAccent: Color = .clear
    @Published private(set) var attachments: [DraftAttachment] = [] {
        didSet {
            if attachments.isEmpty {
                isReviewingAttachments = false
            }
        }
    }
    @Published var isReviewingAttachments = false
    @Published private(set) var reviewedAttachmentId: DraftAttachment.ID?
    /// A collaborative document is a commit in the conversation's repository,
    /// so it can only be started where there is one.
    @Published var canWriteDocuments = false
    @Published var permissions = ConversationPermissions.unrestricted
    var styling: MessageStyling = MessageStyling()
    var threadRootId: String?
    @Published var isFeed = false

    var placeholder: String {
        if isFeed {
            return repliesByDefault ? L10n.Feed.writeComment : L10n.Feed.writePost
        }
        if threadRootId != nil {
            return L10n.Conversation.threadReplyPlaceholder
        }
        let placeholder = L10n.Conversation.messagePlaceholder
        return conversationName.isEmpty ? placeholder : placeholder + " " + conversationName
    }

    private var repliesByDefault: Bool {
        messageToReply != nil || threadRootId != nil
    }

    private let conversationSource: BehaviorRelay<ConversationModel?>
    private var conversation: ConversationModel? {
        return conversationSource.value
    }
    private let messagePanelState: PublishSubject<State>
    private let conversationsService: ConversationsService
    private let dataTransferService: DataTransferService
    private let accountService: AccountsService
    private let callService: CallService
    private var replyNameSubscription: AnyCancellable?

    let disposeBag = DisposeBag()

    var canSendText: Bool {
        permissions.allowsText(replying: repliesByDefault)
    }

    var canSendFiles: Bool {
        permissions.allowsFiles(replying: repliesByDefault)
    }

    var canCreateDocuments: Bool {
        canWriteDocuments && threadRootId == nil && permissions.allows(.createDocument)
    }

    /// Sharing a location is live and belongs to the conversation, not a thread.
    var offersLocationSharing: Bool {
        threadRootId == nil
    }

    var hasMoreActions: Bool {
        canSendFiles || canCreateDocuments
    }

    var isComposerAvailable: Bool {
        canSendText || hasMoreActions || messageToEdit != nil
    }

    var isLoadingAttachments: Bool {
        attachments.contains(where: { $0.isLoading })
    }

    init(injectionBag: InjectionBag, conversation: BehaviorRelay<ConversationModel?>,
         messagePanelState: PublishSubject<State>) {
        self.conversationSource = conversation
        self.messagePanelState = messagePanelState
        self.conversationsService = injectionBag.conversationsService
        self.dataTransferService = injectionBag.dataTransferService
        self.accountService = injectionBag.accountService
        self.callService = injectionBag.callService
    }

    deinit {
        attachments.compactMap(\.readyContent).forEach(Self.discardFile)
    }

    func subscribeBestName(bestName: Observable<String>) {
        bestName
            .share()
            .asObservable()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] bestName in
                guard let self = self else { return }
                let name = bestName.replacingOccurrences(of: "\0", with: "")
                guard !name.isEmpty else { return }
                self.conversationName = name
            })
            .disposed(by: self.disposeBag)
    }

    // MARK: MessagePanelState

    func isDraftEmpty(text: String) -> Bool {
        text.isEmpty && attachments.isEmpty
    }

    func sendDraft(text: String) {
        if messageToEdit != nil {
            editMessage(text: text)
            return
        }
        guard !isLoadingAttachments else { return }
        let contents = draftContents(text: text)
        attachments.removeAll()
        send(contents)
    }

    private func draftContents(text: String) -> [OutgoingMessage.Content] {
        if isDraftEmpty(text: text) {
            return [.text(defaultEmoji)]
        }
        let files = attachments.compactMap(\.readyContent)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? files : files + [.text(trimmed)]
    }

    func send(_ content: OutgoingMessage.Content) {
        send([content])
    }

    private func send(_ contents: [OutgoingMessage.Content]) {
        guard !contents.isEmpty else { return }
        let parentId = messageToReply?.message.id ?? threadRootId ?? ""
        if messageToReply != nil {
            endReply()
        }
        deliver(contents.map { OutgoingMessage(content: $0, parentId: parentId) })
        UIAccessibility.post(notification: .announcement, argument: L10n.Accessibility.conversationMessageSent)
    }

    func editMessage(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let message = messageToEdit, let conversation = conversation {
            conversationsService.editSwarmMessage(conversationId: conversation.id, accountId: conversation.accountId,
                                                  message: trimmed, parentId: message.message.id)
        }
        cancelEdit()
    }

    private func deliver(_ messages: [OutgoingMessage]) {
        guard let conversation = conversation else { return }
        let dataTransferService = self.dataTransferService
        for message in messages {
            switch message.content {
            case .text(let text):
                sendText(text, parentId: message.parentId, to: conversation)
            case .data(let displayName, let data):
                DispatchQueue.global(qos: .userInitiated).async {
                    dataTransferService.sendAndSaveFile(displayName: displayName, conversation: conversation,
                                                        imageData: data, replyTo: message.parentId)
                }
            case .file(let path, let displayName, let readyAfter):
                DispatchQueue.main.asyncAfter(deadline: .now() + readyAfter) {
                    dataTransferService.sendFile(conversation: conversation, filePath: path,
                                                 displayName: displayName, replyTo: message.parentId)
                }
            }
        }
    }

    private func sendText(_ text: String, parentId: String, to conversation: ConversationModel) {
        guard let account = accountService.getAccount(fromAccountId: conversation.accountId) else { return }
        // During a call with a SIP contact, text goes through the call.
        if !conversation.isSwarm(),
           let participantJamiId = conversation.getParticipants().first?.jamiId,
           let call = callService.call(participantId: participantJamiId, accountId: conversation.accountId) {
            callService.sendInCallMessage(callId: call, message: text, accountId: account)
            conversationsService.saveOutgoingNonSwarmMessage(withId: "", content: text, status: .unknown,
                                                             from: account, jamiId: participantJamiId)
            return
        }
        conversationsService.sendText(text, to: conversation, parentId: parentId, from: account)
    }

    /// Copies a picked file to where the conversation's files are sent from.
    func fileContent(copying url: URL, displayName: String) -> OutgoingMessage.Content? {
        guard let conversation = conversation,
              let copy = dataTransferService.copyFileForSending(from: url, displayName: displayName,
                                                                conversation: conversation) else { return nil }
        return .file(path: copy.path, displayName: displayName)
    }

    func attach(displayName: String, kind: DraftAttachment.Kind, load: (@escaping (OutgoingMessage.Content?) -> Void) -> Void) {
        let attachment = DraftAttachment(displayName: displayName, kind: kind)
        attachments.append(attachment)
        load { [weak self] content in
            DispatchQueue.global(qos: .userInitiated).async {
                let thumbnail = content.flatMap { Self.thumbnail(for: $0, kind: kind) }
                DispatchQueue.main.async {
                    guard let self = self,
                          let index = self.attachments.firstIndex(where: { $0.id == attachment.id }) else {
                        content.map(Self.discardFile)
                        return
                    }
                    if let content = content {
                        self.attachments[index].thumbnail = thumbnail
                        self.attachments[index].status = .ready(content)
                    } else {
                        self.attachments[index].status = .failed
                    }
                }
            }
        }
    }

    func removeAttachment(_ attachment: DraftAttachment) {
        guard let index = attachments.firstIndex(where: { $0.id == attachment.id }) else { return }
        attachments.remove(at: index).readyContent.map(Self.discardFile)
    }

    func reviewAttachments(from attachment: DraftAttachment) {
        reviewedAttachmentId = attachment.id
        isReviewingAttachments = true
    }

    func endAttachmentsReview() {
        isReviewingAttachments = false
    }

    private static func thumbnail(for content: OutgoingMessage.Content, kind: DraftAttachment.Kind) -> UIImage? {
        switch content {
        case .data(_, let data):
            return data.convertToImage(size: DraftAttachment.previewSize)
        case .file(let path, _, _):
            guard kind == .image else { return nil }
            return UIImage.getImagefromURL(fileURL: URL(fileURLWithPath: path), maxSize: DraftAttachment.previewSize * UIScreen.main.scale)
        case .text:
            return nil
        }
    }

    private static func discardFile(of content: OutgoingMessage.Content) {
        if case .file(let path, _, _) = content {
            try? FileManager.default.removeItem(atPath: path)
        }
    }

    func openGalery() {
        messagePanelState.onNext(MessagePanelState.openGalery)
    }

    func shareLocation() {
        discardDraftAttachments()
        messagePanelState.onNext(MessagePanelState.shareLocation)
    }

    func recordVideo() {
        discardDraftAttachments()
        messagePanelState.onNext(MessagePanelState.recordVido)
    }

    func sendFile() {
        messagePanelState.onNext(MessagePanelState.sendFile)
    }

    func sendPhoto() {
        messagePanelState.onNext(MessagePanelState.sendPhoto)
    }

    func newCollabDocument() {
        discardDraftAttachments()
        messagePanelState.onNext(MessagePanelState.newCollabDocument)
    }

    func configureReplyTo(message: MessageContentVM, quote: MessageReplyTargetVM) {
        cancelEdit()
        if messageToReply?.message.id != message.message.id {
            if messageToReply != nil || !permissions.allowsFiles(replying: true) {
                discardDraftAttachments()
            }
            inReplyTo = ""
        }
        messageToReply = message
        replyNameSubscription = message.$username
            .removeDuplicates()
            .sink { [weak self] name in
                guard let self = self, self.inReplyTo != name else { return }
                self.inReplyTo = name
            }
        message.updateUserName()
        show(quote: quote, of: message)
        isEdit = true
    }

    func configureEdit(message: MessageContentVM, quote: MessageReplyTargetVM) {
        cancelReply()
        messageToEdit = message
        show(quote: quote, of: message)
        isEdit = true
    }

    private func show(quote: MessageReplyTargetVM, of message: MessageContentVM) {
        quoteAccent = Color(UIColor.MessageBubblePalette.palette(for: message.preferencesColor).unbubbledReplyQuoteAccent)
        self.quote = quote
    }

    func cancelReply() {
        discardDraftAttachments()
        endReply()
    }

    private func endReply() {
        replyNameSubscription = nil
        inReplyTo = ""
        messageToReply = nil
        quote = nil
        isEdit = false
    }

    func discardDraftAttachments() {
        guard !attachments.isEmpty else { return }
        attachments.compactMap(\.readyContent).forEach(Self.discardFile)
        attachments.removeAll()
        UIAccessibility.post(notification: .announcement, argument: L10n.Accessibility.draftAttachmentsDiscarded)
    }

    func cancelEdit() {
        messageToEdit = nil
        quote = nil
        isEdit = false
    }

    func handleTyping(message: String) {
        guard let conversation = conversation else { return }
        conversationsService.setIsComposingMsg(to: conversation.getConversationURI(), from: conversation.accountId,
                                               isComposing: !message.isEmpty)
    }
}
