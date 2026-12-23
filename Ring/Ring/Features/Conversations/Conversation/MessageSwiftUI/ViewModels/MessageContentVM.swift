/*
 *  Copyright (C) 2017-2025 Savoir-faire Linux Inc.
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
import UniformTypeIdentifiers

enum TransferAction: Identifiable {
    var id: Self { self }

    case accept
    case cancel

    func toString() -> String {
        switch self {
        case .accept:
            return "Accept"
        case .cancel:
            return "Cancel"
        }
    }
}

enum ContextualMenuItem: Identifiable {
    var id: Self { self }

    case preview
    case forward
    case share
    case save
    case copy
    case reply
    case deleteMessage
    case deleteFile
    case edit
    case editHistory

    func toString() -> String {
        switch self {
        case .preview:
            return L10n.Global.preview
        case .forward:
            return L10n.Global.forward
        case .share:
            return L10n.Global.share
        case .save:
            return L10n.Global.save
        case .copy:
            return L10n.Global.copy
        case .reply:
            return L10n.Global.reply
        case .deleteMessage:
            return L10n.Global.deleteMessage
        case .deleteFile:
            return L10n.Global.deleteFile
        case .edit:
            return L10n.Global.editMessage
        case .editHistory:
            return L10n.Conversation.editHistory
        }
    }

    var isDestructive: Bool {
        switch self {
        case .deleteMessage, .deleteFile:
            return true
        default:
            return false
        }
    }

    func image() -> String {
        switch self {
        case .preview:
            return "arrow.up.left.and.arrow.down.right"
        case .forward:
            return "arrowshape.turn.up.right"
        case .share:
            return "square.and.arrow.up"
        case .save:
            return "square.and.arrow.down"
        case .copy:
            return "doc.on.doc"
        case .reply:
            return "arrowshape.turn.up.left"
        case .deleteMessage:
            return "xmark.bin"
        case .deleteFile:
            return "xmark.bin"
        case .edit:
            return "pencil"
        case .editHistory:
            return "clock.arrow.circlepath"
        }
    }
}

enum MessageTimePlacement {
    case inline
    case belowText
    case editedRow
    case belowEmoji
}

// swiftlint:disable type_body_length
class MessageContentVM: ObservableObject, PlayerDelegate, MessageAppearanceProtocol, NameObserver {

    @Published var content = "" {
        didSet {
            guard oldValue != content else { return }
            invalidateTextPresentationCache()
        }
    }
    @Published var accessibilityLabelValue = ""
    @Published var metadata: LPLinkMetadata?
    @Published private(set) var linkThumbnail: UIImage?
    private var wantsLinkThumbnail = false
    private var linkThumbnailRequested = false
    private static let linkThumbnailSize = CGSize(width: 240, height: 240)

    // file transfer
    @Published var fileName: String = ""
    @Published var fileInfo: String = ""
    @Published var fileProgress: CGFloat = 0
    @Published var transferActions = [TransferAction]()
    @Published var showProgress: Bool = true
    @Published var playerHeight: CGFloat = 80
    @Published var playerWidth: CGFloat = 250
    @Published var player: PlayerViewModel?
    @Published var corners: UIRectCorner = [.allCorners]
    @Published var menuItems = [ContextualMenuItem]()
    @Published var backgroundColor: Color = Color.jamiMessageCellReceived
    @Published var finalImage: UIImage?
    @Published private(set) var thumbnailSize: CGSize?
    @Published var messageDeleted = false
    @Published var messageEdited = false
    @Published var messageDeletedText = "" {
        didSet {
            guard oldValue != messageDeletedText else { return }
            cachedShownTextIsRightToLeft = nil
        }
    }
    @Published var editIndicator = L10n.Conversation.edited
    @Published private(set) var editions = [MessageAction]()
    @Published var editionColor = Color.secondary
    @Published private(set) var isEmojiOnly = false
    @Published private(set) var endsEmojiRun = true
    @Published private(set) var hasReactions = false
    @Published var scale: CGFloat = 1
    var url: URL?
    var fileSize: Int64 = 0
    var transferStatus: DataTransferStatus = .unknown
    var dataTransferProgressUpdater: Timer?
    private var didRequestThumbnail = false

    // view parameters
    var borderColor: Color = .clear
    static let bubbleCornerRadius: CGFloat = 12
    let cornerRadius = MessageContentVM.bubbleCornerRadius
    static let bubbleTextInset: CGFloat = 12
    var textInset: CGFloat = MessageContentVM.bubbleTextInset
    static let bubbleTextVerticalInset: CGFloat = 7
    var textVerticalInset: CGFloat = MessageContentVM.bubbleTextVerticalInset
    private static let minMediaAspectRatio: CGFloat = 0.35

    /// Very thin or wide images are cropped to this range so they stay visible and tappable.
    static func mediaAspectRatio(of size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 1 }
        return min(max(size.width / size.height, minMediaAspectRatio), 1 / minMediaAspectRatio)
    }

    static func mediaDecodePixelSize(of size: CGSize, fitting maxPixelSize: CGFloat) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return maxPixelSize }
        let elongation = max(size.width, size.height) / min(size.width, size.height)
        return maxPixelSize * min(max(elongation * minMediaAspectRatio, 1), 1 / minMediaAspectRatio)
    }

    var styling: MessageStyling = MessageStyling()

    var message: MessageModel
    @Published private(set) var timeText = ""
    let accessibilityDateLabel: String
    @Published private(set) var fullDateText = ""
    var isIncoming: Bool
    var isHistory: Bool
    var type: MessageType = .text
    var maxImageSize: CGFloat = 300
    let screenScale: CGFloat = UIScreen.main.scale
    var imageSize: CGFloat {
        return maxImageSize * screenScale
    }
    var disposeBag = DisposeBag()

    private var sequencing: MessageSequencing = .unknown {
        didSet {
            self.corners = self.updatedCorners()
            // text need to be updated to trigger view redrowing
            let oldContent = self.content
            self.content = oldContent
        }
    }

    private struct URLInfo {
        let isFullURL: Bool
        let parsedURL: URL?
        let hasInlineLinks: Bool

        init(content: String) {
            let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
            let matches = MessageMarkdownSupport.allowedLinkMatches(in: trimmed)

            if let normalizedURL = MessageMarkdownSupport.normalizedFullMessageURL(from: trimmed) {
                self.isFullURL = true
                self.parsedURL = normalizedURL
                self.hasInlineLinks = false
            } else {
                self.isFullURL = false
                self.parsedURL = nil
                self.hasInlineLinks = !matches.isEmpty
            }
        }
    }

    private var cachedURLInfo: URLInfo?
    private var lastContentForURLInfo: String = ""
    private var cachedDisplayContent: String?
    private var cachedBubbleTextBody: MessageBubbleTextBody?
    private var cachedShownTextIsRightToLeft: Bool?

    private func invalidateTextPresentationCache() {
        cachedDisplayContent = nil
        cachedBubbleTextBody = nil
        cachedShownTextIsRightToLeft = nil
    }

    /// Returns cached URL info, recomputing only when content changes.
    private var urlInfo: URLInfo {
        if let cached = cachedURLInfo, lastContentForURLInfo == content {
            return cached
        }
        let info = URLInfo(content: content)
        cachedURLInfo = info
        lastContentForURLInfo = content
        return info
    }

    private var shownText: String {
        if messageDeleted {
            return messageDeletedText
        }
        if isFullURL {
            return content
        }
        switch bubbleTextBody {
        case .plain(let text):
            return text
        case .rich(let attributed):
            return String(attributed.characters)
        }
    }

    private var shownTextIsRightToLeft: Bool {
        if let cached = cachedShownTextIsRightToLeft { return cached }
        let isRightToLeft = shownText.lastParagraphIsRightToLeft
        cachedShownTextIsRightToLeft = isRightToLeft
        return isRightToLeft
    }

    func timePlacement(in layoutDirection: LayoutDirection) -> MessageTimePlacement {
        if isEmojiOnly {
            return .belowEmoji
        }
        if messageEdited && !messageDeleted {
            return .editedRow
        }
        if shownTextIsRightToLeft != (layoutDirection == .rightToLeft) {
            return .belowText
        }
        return .inline
    }

    func inlineTimeText(in layoutDirection: LayoutDirection) -> String? {
        timePlacement(in: layoutDirection) == .inline ? timeText : nil
    }

    func showsInlineTransferTime(in layoutDirection: LayoutDirection) -> Bool {
        transferActions.isEmpty && fileInfo.lastParagraphIsRightToLeft == (layoutDirection == .rightToLeft)
    }

    var isFullURL: Bool {
        return urlInfo.isFullURL
    }

    func getURL() -> URL? {
        return urlInfo.parsedURL
    }

    var linkColor: UIColor {
        if !isIncoming && hasBubbleBackground {
            return palette.sentText
        }
        return UIColor.adaptiveMessageLinkColor(on: contrastBackgroundUIColor)
    }

    var timeColor: Color {
        !isIncoming && hasBubbleBackground && metadata == nil
            ? Color(palette.sentTime)
            : .conversationSecondaryText
    }

    var hasBubbleBackground: Bool {
        !type.isContact && !isEmojiOnly
    }

    var receivedBubbleColor: Color {
        Color(palette.receivedBackground)
    }

    /// The palette's own object: rebuilt dynamic colors never compare equal.
    var receivedLinkColor: UIColor {
        palette.receivedLink
    }

    private var contrastBackgroundUIColor: UIColor = .clear
    private(set) var replyQuoteAccentColor: Color = .clear

    private var palette: UIColor.MessageBubblePalette {
        .palette(for: preferencesColor)
    }

    /// Plain-text preview for list and reply strip.
    var displayContent: String {
        if let cached = cachedDisplayContent { return cached }
        let value = MessageMarkdown.displayText(from: content)
        cachedDisplayContent = value
        return value
    }

    /// Rich or stripped bubble body; URL branching stays in the view (full URL / preview card).
    var bubbleTextBody: MessageBubbleTextBody {
        if let cached = cachedBubbleTextBody { return cached }
        let hasInlineLinks = !isFullURL && urlInfo.hasInlineLinks
        let body = MessageMarkdown.resolveBubbleBody(
            content: content,
            linkColor: Color(linkColor),
            baseFont: styling.textFont,
            hasInlineLinks: hasInlineLinks
        )
        cachedBubbleTextBody = body
        return body
    }

    @Published var username = "" {
        didSet {
            self.messageDeletedText = L10n.Conversation.deletedMessage(username)
        }
    }

    // state
    var contextMenuState: PublishSubject<State>
    var transferState: PublishSubject<State>
    var infoState: PublishSubject<State>?
    private var isNameBound = false
    weak var actionHandler: MessageActionHandler?
    var preferencesColor: UIColor
    var canReact: Bool {
        permissions.allows(.reaction)
    }

    @Published var permissions = ConversationPermissions.unrestricted {
        didSet {
            guard oldValue != permissions else { return }
            updateMenuitems()
        }
    }
    @Published var isConversationEnded = false {
        didSet {
            guard oldValue != isConversationEnded else { return }
            updateMenuitems()
        }
    }

    required init(message: MessageModel, contextMenuState: PublishSubject<State>, transferState: PublishSubject<State>, isHistory: Bool, preferencesColor: UIColor) {
        self.contextMenuState = contextMenuState
        self.transferState = transferState
        self.message = message
        self.accessibilityDateLabel = message.incoming ? L10n.Accessibility.messageReceivedDate : L10n.Accessibility.messageSentDate
        self.type = message.type
        self.isIncoming = message.incoming
        self.isHistory = isHistory
        self.content = message.content
        self.accessibilityLabelValue = message.accessibilityLabelValue
        self.transferStatus = message.transferStatus
        self.preferencesColor = preferencesColor
        self.playerWidth = maxDimension
        self.refreshDates()
        self.updateMessageStyle()
        self.fetchMetadata()
    }

    func refreshDates() {
        timeText = message.receivedDate.messageTimeString()
        fullDateText = message.receivedDate.messageFullDateString()
    }

    func setInfoState(state: PublishSubject<State>) {
        self.infoState = state
        if self.type == .fileTransfer {
            self.fileName = message.content
            self.updateTransferInfo()
        }
        self.updateMessageEditions()
    }

    private func updateMessageStyle() {
        self.isEmojiOnly = self.message.isEmojiOnly()
        self.updateBackgroundColor()
        self.updateTextColor()
        self.updateTextFont()
        self.updateInset()
        self.editionColor = self.isIncoming ? styling.secondaryTextColor : styling.textColor.opacity(0.8)
        invalidateTextPresentationCache()
    }

    private func updateTextColor() {
        if !self.isIncoming && self.hasBubbleBackground {
            self.styling.textColor = Color(palette.sentText)
        } else if self.isLink() {
            let backgroundIsLightColor: Bool = Color(self.contrastBackgroundUIColor).isLight(threshold: 0.8) ?? true
            self.styling.textColor = backgroundIsLightColor ? .blue : .white
        } else {
            self.styling.textColor = self.styling.defaultTextColor
        }
    }

    private func updateTextFont() {
        if self.isEmojiOnly {
            self.styling.textFont = Font(UIFont.systemFont(ofSize: 44.0, weight: UIFont.Weight.medium))
        } else {
            self.styling.textFont = self.styling.defaultTextFont
        }
    }

    private func updateBackgroundColor() {
        if !self.hasBubbleBackground {
            self.contrastBackgroundUIColor = .clear
            self.backgroundColor = .clear
        } else if self.isIncoming {
            self.contrastBackgroundUIColor = palette.receivedContrastBackground
            self.backgroundColor = Color(palette.receivedBackground)
        } else {
            self.contrastBackgroundUIColor = palette.sentBackground
            self.backgroundColor = Color(palette.sentBackground)
        }
        self.updateReplyQuoteAccentColor()
    }

    private func updateReplyQuoteAccentColor() {
        guard self.isHistory else { return }
        let accent: UIColor
        if !self.hasBubbleBackground {
            accent = palette.unbubbledReplyQuoteAccent
        } else if self.isIncoming {
            accent = palette.receivedReplyQuoteAccent
        } else {
            accent = palette.sentReplyQuoteAccent
        }
        self.replyQuoteAccentColor = Color(accent)
    }

    private func updateInset() {
        if self.isEmojiOnly {
            self.textInset = 0
            self.textVerticalInset = 2
        } else {
            self.textInset = Self.bubbleTextInset
            self.textVerticalInset = Self.bubbleTextVerticalInset
        }
    }

    func setEndsEmojiRun(_ endsEmojiRun: Bool) {
        self.endsEmojiRun = endsEmojiRun
    }

    func setHasReactions(_ hasReactions: Bool) {
        if self.hasReactions != hasReactions {
            self.hasReactions = hasReactions
        }
    }

    var showsTimeBelowEmoji: Bool {
        endsEmojiRun && !hasReactions
    }

    var showsTimeBelowReactions: Bool {
        isEmojiOnly && endsEmojiRun && hasReactions
    }

    func setSequencing(sequencing: MessageSequencing) {
        if self.sequencing != sequencing {
            self.sequencing = sequencing
        }
    }

    func setTransferStatus(transferStatus: DataTransferStatus) {
        if self.transferStatus != transferStatus {
            self.transferStatus = transferStatus
            self.updateTransferInfo()
        }
    }

    private func updatedCorners() -> UIRectCorner {
        switch sequencing {
        case .firstOfSequence:
            return isIncoming ? [.topLeft, .topRight, .bottomRight] : [.topLeft, .topRight, .bottomLeft]
        case .lastOfSequence:
            return isIncoming ? [.topRight, .bottomLeft, .bottomRight] : [.topLeft, .bottomLeft, .bottomRight]
        case .middleOfSequence:
            return isIncoming ? [.topRight, .bottomRight] : [.topLeft, .bottomLeft]
        case .singleMessage, .unknown:
            return [.allCorners]
        }
    }

    private func isLink() -> Bool {
        return self.type == .text && urlInfo.isFullURL && urlInfo.parsedURL != nil
    }

    private func fetchMetadata() {
        guard self.type == .text, let url = urlInfo.parsedURL, urlInfo.isFullURL else { return }
        self.updateTextColor()
        LPMetadataProvider().startFetchingMetadata(for: url) {(metaDataObj, error) in
            DispatchQueue.main.async { [weak self, weak metaDataObj] in
                guard let self = self else { return }
                guard error == nil, let metaDataObj = metaDataObj else {
                    return
                }
                self.metadata = metaDataObj
                self.loadLinkThumbnailIfNeeded()
            }
        }
    }

    private func loadLinkThumbnailIfNeeded() {
        guard wantsLinkThumbnail, !linkThumbnailRequested,
              let provider = metadata?.imageProvider else { return }
        linkThumbnailRequested = true
        provider.loadObject(ofClass: UIImage.self) { [weak self] image, _ in
            let thumbnail = (image as? UIImage)?.resizeIntoRectangle(of: MessageContentVM.linkThumbnailSize)
            DispatchQueue.main.async {
                self?.linkThumbnail = thumbnail
            }
        }
    }

    var offersReply: Bool {
        !messageDeleted && isPermitted(.reply) && isAvailable(.reply)
    }

    /// Reactions are added from the message menu, which only texts and files have.
    var offersReaction: Bool {
        !messageDeleted && canReact && (type == .text || type == .fileTransfer)
    }

    func canPresentMenu(_ mode: ContextMenuMode) -> Bool {
        switch mode {
        case .actions:
            return !menuItems.isEmpty && !messageDeleted
        case .editHistory:
            return menuItems.contains(.editHistory)
        case .reactions:
            return true
        }
    }

    private func updateMenuitems() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let items: [ContextualMenuItem]
            switch self.type {
            case .text:
                items = self.textMenuItems().filter { self.isPermitted($0) && self.isAvailable($0) }
            case .fileTransfer:
                items = self.fileTransferMenuItems().filter { self.isPermitted($0) && self.isAvailable($0) }
            default:
                return
            }
            // Runs on every row appearance; an unchanged assignment would still invalidate the row.
            if items != self.menuItems {
                self.menuItems = items
            }
        }
    }

    private func textMenuItems() -> [ContextualMenuItem] {
        if isIncoming {
            return [.reply, .copy, .forward] + editHistoryMenuItems()
        }
        var items: [ContextualMenuItem] = [.reply]
        if metadata == nil {
            items.append(.edit)
        }
        items += [.copy, .forward, .deleteMessage]
        return items + editHistoryMenuItems()
    }

    private func isPermitted(_ item: ContextualMenuItem) -> Bool {
        switch item {
        case .reply:
            return permissions.allowsReplies
        case .edit:
            return permissions.allows(.edit)
        case .deleteMessage:
            return permissions.allows(.delete)
        case .deleteFile:
            return permissions.allows(.deleteFile)
        case .preview, .forward, .share, .save, .copy, .editHistory:
            return true
        }
    }

    private func isAvailable(_ item: ContextualMenuItem) -> Bool {
        switch item {
        case .reply, .edit:
            return !isConversationEnded
        case .deleteMessage, .deleteFile, .preview, .forward, .share, .save, .copy, .editHistory:
            return true
        }
    }

    private func editHistoryMenuItems() -> [ContextualMenuItem] {
        message.isMessageEdited() && !message.isMessageDeleted() ? [.editHistory] : []
    }

    private func fileTransferMenuItems() -> [ContextualMenuItem] {
        let isAudioOnly = player?.hasVideo.value == false
        var items: [ContextualMenuItem]
        if url != nil {
            items = isAudioOnly ? [.reply, .save, .forward, .share] : [.reply, .save, .forward, .preview, .share]
        } else {
            items = [.reply, .forward, .share]
        }
        if !isIncoming {
            items += [.deleteMessage]
        }
        return items
    }

    // MARK: file transfer

    private func updateTransferInfo() {
        self.updateTransferActions()
        self.updateFileDescription()
        self.updateMenuitems()
        if self.fileSize == 0 {
            self.transferState.onNext(TransferState.getSize(viewModel: self))
        }
        if self.transferStatus == .ongoing {
            self.startProgressMonitor()
        } else {
            self.stopProgressMonitor()
        }
        if self.transferStatus != .success {
            return
        }
        if self.player == nil {
            self.transferState.onNext(TransferState.getPlayer(viewModel: self))
        }
        if self.url == nil {
            self.transferState.onNext(TransferState.getURL(viewModel: self))
        }
        self.loadThumbnailIfNeeded()
    }

    private func updateTransferActions() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            switch self.transferStatus {
            case .created, .awaiting:
                self.transferActions = !self.isIncoming ? [.cancel] : [.accept, .cancel]
            case .ongoing:
                self.transferActions = [.cancel]
            case .success, .error, .unknown, .canceled:
                self.transferActions = [TransferAction]()
            }
        }
    }

    private func updateFileDescription() {
        DispatchQueue.main.async {[weak self] in
            guard let self = self else { return }
            if self.fileSize == 0 {
                self.fileInfo = self.transferStatus.description
            } else {
                self.fileInfo = self.getFileSizeString(bytes: self.fileSize) + " - " + self.transferStatus.description
            }
        }
    }

    private func getFileSizeString(bytes: Int64) -> String {
        if bytes < 1024 {
            return "\(bytes) bytes"
        } else if bytes < 1024 * 1024 {
            return "\(bytes / 1024) KB"
        } else if bytes < 1024 * 1024 * 1024 {
            return "\(bytes / (1024 * 1024)) MB"
        }
        return "\(bytes / (1024 * 1024 * 1024)) GB"
    }

    private func startProgressMonitor() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.showProgress = true
        }
        if self.dataTransferProgressUpdater != nil {
            return
        }
        if self.message.incoming {
            self.dataTransferProgressUpdater = Timer
                .scheduledTimer(timeInterval: 0.5,
                                target: self,
                                selector: #selector(self.updateProgressBar),
                                userInfo: nil,
                                repeats: true)
        }
    }

    private func stopProgressMonitor() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.showProgress = false
        }
        guard let updater = self.dataTransferProgressUpdater else { return }
        updater.invalidate()
        self.dataTransferProgressUpdater = nil
    }

    @objc
    func updateProgressBar(timer: Timer) {
        self.transferState.onNext(TransferState.getProgress(viewModel: self))
    }

    func extractedVideoFrame(with height: CGFloat) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if let player = self.player, let firstImage = player.firstFrame,
               let image = UIImage.createFrom(sampleBuffer: firstImage),
               let frameSize = image.getNewSize(of: CGSize(width: self.maxDimension, height: self.maxDimension)) {
                self.playerHeight = frameSize.height
                self.playerWidth = frameSize.width
            } else {
                self.playerHeight = height
            }
        }
    }

    func playerDidBecomeReady() {
        if player?.hasVideo.value == false {
            playerHeight = AudioMessageLayout.height
        }
        updateMenuitems()
    }

    var audioPlayerColors: AudioMessageColors {
        let textColor = styling.textColor
        let palette = self.palette
        if isIncoming {
            return AudioMessageColors(background: backgroundColor,
                                      text: textColor,
                                      control: Color(palette.receivedPlaybackControl),
                                      controlIcon: Color(palette.receivedControl),
                                      progress: Color(palette.receivedPlaybackProgress),
                                      time: .conversationSecondaryText)
        }
        return AudioMessageColors(background: backgroundColor,
                                  text: textColor,
                                  control: Color(palette.sentPlaybackControl),
                                  controlIcon: Color(palette.sentControl),
                                  progress: Color(palette.sentPlaybackProgress),
                                  time: Color(palette.sentTime))
    }

    func updatePlayer(player: PlayerViewModel?) {
        guard let player = player else { return }
        var playerSize = CGSize(width: playerWidth, height: playerHeight)
        if let firstImage = player.firstFrame,
           let image = UIImage.createFrom(sampleBuffer: firstImage),
           let frameSize = image.getNewSize(of: CGSize(width: maxDimension, height: maxDimension)) {
            playerSize = frameSize
            playerHeight = frameSize.height
            playerWidth = frameSize.width
        } else if !player.hasVideo.value {
            playerSize.height = AudioMessageLayout.height
        }
        self.playerHeight = playerSize.height
        self.playerWidth = playerSize.width
        self.player = player
        player.delegate = self
        self.borderColor = Color(UIColor.tertiaryLabel)
    }

    func swarmColorUpdated(color: UIColor) {
        self.preferencesColor = color
        self.updateMessageStyle()
    }

    func updateMessageEditions() {
        self.content = self.message.content
        self.messageDeleted = self.message.isMessageDeleted()
        self.messageEdited = self.message.isMessageEdited()
        self.accessibilityLabelValue = self.message.accessibilityLabelValue
        // File transfer menus don't depend on edits and are refreshed with the transfer info.
        if self.type != .fileTransfer {
            self.updateMenuitems()
        }
        if self.messageDeleted || self.messageEdited {
            self.updateMessageStyle()
        }

        if self.message.isMessageDeleted() {
            self.messageDeletedText = L10n.Conversation.deletedMessage(self.username)
            self.updateUserName()
        }
        self.editions = self.message.editions
    }

    func updateUserName() {
        guard !isNameBound else { return }
        self.requestName(jamiId: self.message.authorId)
    }

    func subscribeToNameObservable(_ nameObservable: Observable<String>) {
        guard !isNameBound else { return }
        isNameBound = true
        bindName(to: nameObservable)
    }

    func updateUsername(name: String, jamiId: String) {
        guard message.authorId == jamiId, !name.isEmpty else { return }
        self.username = name
    }

    func updateFileSize(size: Int64) {
        self.fileSize = size
    }

    func updateProgress(progress: CGFloat) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.fileProgress = progress
        }
    }

    func updateFileURL(url: URL?) {
        self.url = url
    }

    func startTargetReplyAnimation() {
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.3)) { [weak self] in
                guard let self = self else { return }
                self.scale = 1.3
            }
            withAnimation(Animation.easeInOut(duration: 0.1).delay(0.3)) {[weak self] in
                guard let self = self else { return }
                self.scale = 1
            }
        }
    }

    func isGifImage() -> Bool {
        return self.url?.pathExtension == "gif"
    }

    var fileSymbolName: String {
        let fileExtension = (fileName as NSString).pathExtension.lowercased()
        let fileType = UTType(filenameExtension: fileExtension)
        if fileExtension == "ogg" || fileType?.conforms(to: .audio) == true {
            return "waveform"
        }
        if fileExtension == "webm" || fileType?.conforms(to: .movie) == true {
            return "video"
        }
        if fileType?.conforms(to: .image) == true {
            return "photo"
        }
        return "doc"
    }

    func loadThumbnailIfNeeded() {
        guard self.type == .fileTransfer, self.finalImage == nil,
              !self.didRequestThumbnail, let url = self.url else { return }
        self.didRequestThumbnail = true
        let isGif = self.isGifImage()
        var sourceSize: CGSize?
        if self.player == nil, !isGif {
            sourceSize = UIImage.thumbnailSize(url: url, maxPixelSize: .greatestFiniteMagnitude)
            self.thumbnailSize = sourceSize
        }
        let maxSize = sourceSize.map { MessageContentVM.mediaDecodePixelSize(of: $0, fitting: self.imageSize) } ?? self.imageSize
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let image = isGif
                ? UIImage.gifImageWithUrl(url, maxSize: maxSize)
                : UIImage.getImagefromURL(fileURL: url, maxSize: maxSize)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.finalImage = image
                if image == nil {
                    self.thumbnailSize = nil
                }
            }
        }
    }

    var maxDimension: CGFloat {
        let screenWidth = ScreenDimensionsManager.shared.adaptiveWidth
        // iPhone 5 width
        if screenWidth <= 320 {
            return 200
            // iPhone 6, iPhone 6 Plus and iPhone XR width
        } else if screenWidth > 320 && screenWidth <= 414 {
            return 250
            // iPad width
        } else if screenWidth > 414 {
            return 300
        }
        return 250
    }

    // MARK: actions received from UI

    func onAppear() {
        if self.type == .fileTransfer {
            self.transferState.onNext(TransferState.getPlayer(viewModel: self))
            self.transferState.onNext(TransferState.getURL(viewModel: self))
            loadThumbnailIfNeeded()
        }
        updateMenuitems()
    }

    func onQuoteAppear() {
        if self.type == .text {
            wantsLinkThumbnail = true
            loadLinkThumbnailIfNeeded()
            return
        }
        guard self.type == .fileTransfer, self.fileSymbolName == "photo" else { return }
        self.transferState.onNext(TransferState.getURL(viewModel: self))
        loadThumbnailIfNeeded()
    }

    func transferAction(action: TransferAction) {
        switch action {
        case .accept:
            self.transferState.onNext(TransferState.accept(viewModel: self))
        case .cancel:
            self.transferState.onNext(TransferState.cancel(viewModel: self))
        }
    }

    func contextMenuSelect(item: ContextualMenuItem) {
        switch item {
        case .copy:
            UIPasteboard.general.string = self.content
        case .preview:
            presentMediaPreview()
        case .forward:
            forwardFile()
        case .share:
            shareFile()
        case .save:
            saveFile()
        case .reply:
            reply()
        case .deleteMessage:
            delete()
        case .deleteFile:
            delete()
        case .edit:
            edit()
        case .editHistory:
            break
        }
    }

    /// Opens a full-screen media preview for this message's content.
    /// Videos and images are delegated to the action handler; other file types
    /// fall back to UIDocumentInteractionController via contextMenuState.
    func presentMediaPreview(sourceFrame: CGRect = .zero, sourceFrameProvider: (() -> CGRect)? = nil) {
        guard let url = self.url, let handler = actionHandler else { return }
        let isVideo = player?.hasVideo.value == true
        let isImage = url.pathExtension.isImageExtension()
        if isVideo || isImage {
            handler.handleMediaPreview(for: self, sourceFrame: sourceFrame, sourceFrameProvider: sourceFrameProvider)
        } else {
            self.contextMenuState.onNext(ContextMenu.openDocument(url: url))
        }
    }
}

extension MessageContentVM: MediaPreviewActionsDelegate {
    func deleteMessage() {
        delete()
    }
}

extension MessageContentVM {
    func shareFile() {
        guard let url = self.url else { return }
        self.contextMenuState.onNext(ContextMenu.share(items: [url as Any]))
    }

    func forwardFile() {
        self.contextMenuState.onNext(ContextMenu.forward(message: self))
    }

    func reply() {
        self.contextMenuState.onNext(ContextMenu.reply(message: self))
    }

    func toggleLike() {
        self.contextMenuState.onNext(ContextMenu.react(message: self, emoji: ReactionActions.like))
    }

    func saveFile() {
        guard let fileURL = self.url else { return }
        self.contextMenuState.onNext(ContextMenu.saveFile(url: fileURL))
    }

    func delete() {
        if self.message.type == .text || self.message.type == .fileTransfer {
            self.contextMenuState.onNext(ContextMenu.delete(message: self))
        }
    }

    func edit() {
        if self.message.type == .text {
            self.contextMenuState.onNext(ContextMenu.edit(message: self))
        }
    }
}
