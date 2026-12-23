/*
 *  Copyright (C) 2017-2021 Savoir-faire Linux Inc.
 *
 *  Author: Silbino Gonçalves Matado <silbino.gmatado@savoirfairelinux.com>
 *  Author: Kateryna Kostiuk <kateryna.kostiuk@savoirfairelinux.com>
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
import RxRelay

enum ConversationType: Int {
    case oneToOne = 0
    case adminInvitesOnly = 1
    case invitesOnly = 2
    case publicChat = 3
    case feed = 5
    case sip = 101

    init?(daemonMode: String) {
        guard let mode = Int(daemonMode) else { return nil }
        self.init(rawValue: mode)
    }

    var stringValue: String {
        switch self {
        case .oneToOne:
            return L10n.Swarm.oneToOne
        case .adminInvitesOnly:
            return L10n.Swarm.adminInvitesOnly
        case .invitesOnly:
            return L10n.Swarm.invitesOnly
        case .publicChat:
            return L10n.Swarm.publicChat
        case .feed:
            return L10n.Swarm.feed
        default:
            return L10n.Swarm.others
        }
    }
}

enum ConversationMemberEvent: Int {
    case add
    case joins
    case leave
    case banned
    case unbanned
}

enum FileTransferType: Int {
    case audio
    case video
    case image
    case gif
    case unknown
}
enum ConversationSchema: Int {
    case jami
    case swarm
}

enum ConversationAttributes: String {
    case title = "title"
    case description = "description"
    case avatar = "avatar"
    case mode = "mode"
    case conversationId = "id"
    case syncing = "syncing"
}

enum ConversationPreferenceAttributes: String {
    case color
    case ignoreNotifications
    case symbol
}

enum ConversationMemberAttributes: String {
    case uri
    case role
    case lastDisplayed
}

enum ConversationPermission: String {
    case text
    case textReply
    case file
    case fileReply
    case reaction
    case call
    case hostConference
    case edit
    case delete
    case deleteFile
    case createDocument
    case deleteDocument
    case updateDocument
    case addDocumentAttachment
    case join
    case leave
    case addMember
    case banUnbanMember
    case updateProfile
}

struct ConversationPermissions: Equatable {
    private let granted: Set<ConversationPermission>?

    static let unrestricted = ConversationPermissions(granted: nil)

    init(names: [String]) {
        self.granted = Set(names.compactMap(ConversationPermission.init(rawValue:)))
    }

    private init(granted: Set<ConversationPermission>?) {
        self.granted = granted
    }

    func allows(_ permission: ConversationPermission) -> Bool {
        return granted?.contains(permission) ?? true
    }

    var allowsCalls: Bool {
        return allows(.call) || allows(.hostConference)
    }

    var allowsReplies: Bool {
        return allows(.textReply) || allows(.fileReply)
    }

    func allowsText(replying: Bool) -> Bool {
        return allows(replying ? .textReply : .text)
    }

    func allowsFiles(replying: Bool) -> Bool {
        return allows(replying ? .fileReply : .file)
    }

    var allowsPublishing: Bool {
        return allowsText(replying: false) || allowsFiles(replying: false)
    }
}

struct ConversationPreferences {
    static let defaultSymbol = "👍"

    var color: String = UIColor.defaultSwarmColorHex
    var ignoreNotifications: Bool = false
    var symbol: String = ConversationPreferences.defaultSymbol

    mutating func update(info: [String: String]) {
        if let color = info[ConversationPreferenceAttributes.color.rawValue] {
            self.color = color
        }
        if let ignoreNotifications = info[ConversationPreferenceAttributes.ignoreNotifications.rawValue] {
            self.ignoreNotifications = (ignoreNotifications as NSString).boolValue
        }
        if let symbol = info[ConversationPreferenceAttributes.symbol.rawValue] {
            self.symbol = symbol.isSingleEmojiCharacter ? symbol : Self.defaultSymbol
        }
    }

    func getColor() -> UIColor {
        return UIColor(hexString: color)!
    }
}

struct ConversationParticipant: Equatable, Hashable {
    var jamiId: String = ""
    var role: ParticipantRole = .member
    var lastDisplayed: String = ""
    var isLocal: Bool = false

    private static func jamiId(from uri: String) -> String {
        return JamiURI(from: uri).hash ?? uri
    }

    init (info: [String: String], isLocal: Bool) {
        self.isLocal = isLocal
        if let uri = info[ConversationMemberAttributes.uri.rawValue], !uri.isEmpty {
            self.jamiId = Self.jamiId(from: uri)
        }
        if let role = info[ConversationMemberAttributes.role.rawValue],
           let memberRole = ParticipantRole(rawValue: role) {
            self.role = memberRole
        }
        if let lastRead = info[ConversationMemberAttributes.lastDisplayed.rawValue] {
            self.lastDisplayed = lastRead
        }
    }

    init (jamiId: String) {
        self.jamiId = Self.jamiId(from: jamiId)
    }

    init (jamiId: String, isLocal: Bool) {
        self.jamiId = Self.jamiId(from: jamiId)
        self.isLocal = isLocal
    }

    static func == (lhs: ConversationParticipant, rhs: ConversationParticipant) -> Bool {
        return lhs.jamiId == rhs.jamiId
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(jamiId)
    }
}

struct LoadedMessages {
    var messages: [MessageModel]
    var fromHistory: Bool
    var reset = false
}

struct ReadReceipts: Equatable {
    static let none = ReadReceipts(readPositions: [:], lastDelivered: nil)

    /// The newest message each other member has read, by member id.
    var readPositions: [String: String]
    /// The newest own message delivered and newer than every loaded read position.
    var lastDelivered: String?
}

struct ConversationInfo {
    var type: ConversationType
    /// contact hash for dialog, conversation title for multiparticipants
    var hash = ""
    var avatar = ""
    var title = ""
    var description = ""
    var preferences = ConversationPreferences()
    var participants = [ConversationParticipant]()
    var permissions = ConversationPermissions.unrestricted
    var isSynchronizing = false

    init(type: ConversationType) {
        self.type = type
    }

    init(daemonInfo: [String: String]) {
        self.init(type: ConversationInfo.parseType(from: daemonInfo))
        self.updateInfo(info: daemonInfo)
    }

    var isCoredialog: Bool {
        if self.participants.count > 2 { return false }
        return self.type == .oneToOne || self.type == .sip
    }

    var profileKind: ConversationProfileKind {
        if self.type == .feed { return .feed }
        return self.isCoredialog ? .contact : .group
    }

    static func parseType(from info: [String: String]) -> ConversationType {
        if let mode = info[ConversationAttributes.mode.rawValue],
           let type = ConversationType(daemonMode: mode) {
            return type
        }
        // Swarm conversations default to invitesOnly when mode is missing
        return .invitesOnly
    }

    mutating func addParticipant(jamiId: String) {
        self.participants.append(ConversationParticipant(jamiId: jamiId, isLocal: false))
    }

    mutating func updateInfo(info: [String: String]) {
        if let syncing = info[ConversationAttributes.syncing.rawValue], syncing == "true" {
            self.isSynchronizing = true
        } else if info[ConversationAttributes.mode.rawValue] == nil {
            self.isSynchronizing = true
        } else {
            self.isSynchronizing = false
        }
        if let hash = info[ConversationAttributes.title.rawValue], !hash.isEmpty {
            self.hash = hash
        }
        updateProfile(profile: info)
        if let type = info[ConversationAttributes.mode.rawValue],
           let conversationType = ConversationType(daemonMode: type) {
            self.type = conversationType
        }
    }

    mutating func updateProfile(profile: [String: String]) {
        if let avatar = profile[ConversationAttributes.avatar.rawValue] {
            self.avatar = avatar
        }
        if let title = profile[ConversationAttributes.title.rawValue] {
            self.title = title
        }
        if let description = profile[ConversationAttributes.description.rawValue] {
            self.description = description
        }
    }

    mutating func updatePreferences(preferences: [String: String]) {
        self.preferences.update(info: preferences)
    }

    mutating func setParticipants(from participantsInfo: [[String: String]], accountURI: String) {
        let localJamiId = JamiURI(from: accountURI).hash
        self.participants = participantsInfo.compactMap { participantInfo in
            guard let uri = participantInfo[ConversationMemberAttributes.uri.rawValue], !uri.isEmpty else { return nil }
            var participant = ConversationParticipant(info: participantInfo, isLocal: false)
            participant.isLocal = participant.jamiId == localJamiId
            return participant
        }
    }
}

final class ConversationStreams {
    let info: BehaviorRelay<ConversationInfo>
    let newMessages = BehaviorRelay<LoadedMessages>(value: LoadedMessages(messages: [MessageModel](), fromHistory: false))
    let messagesUpdated = PublishSubject<[MessageModel]>()
    let reactionsUpdated = PublishSubject<MessageModel>()
    let unreadMessages = BehaviorRelay<Int>(value: 0)
    let allMessagesLoaded = BehaviorRelay<Bool>(value: false)
    let loadingOlderMessages = BehaviorRelay<Bool>(value: false)
    let readReceipts = BehaviorRelay<ReadReceipts>(value: .none)
    let threads = BehaviorRelay<MessageThreads>(value: .empty)

    init(info: ConversationInfo) {
        self.info = BehaviorRelay(value: info)
    }
}

class ConversationModel: Equatable {
    let id: String
    let accountId: String
    private let streams: ConversationStreams

    var info: ConversationInfo {
        return streams.info.value
    }

    var infoChanges: Observable<ConversationInfo> {
        return streams.info.asObservable()
    }

    var newMessages: Observable<LoadedMessages> {
        return streams.newMessages.asObservable()
    }

    var messagesUpdated: Observable<[MessageModel]> {
        return streams.messagesUpdated.asObservable()
    }

    var reactionsUpdated: Observable<MessageModel> {
        return streams.reactionsUpdated.asObservable()
    }

    var numberOfUnreadMessages: Observable<Int> {
        return streams.unreadMessages.asObservable()
    }

    var unreadMessagesCount: Int {
        return streams.unreadMessages.value
    }

    /// Whether the first message of the conversation has been loaded.
    var allMessagesLoaded: Bool {
        return streams.allMessagesLoaded.value
    }

    /// Whether older messages have been requested and have not arrived yet.
    var isLoadingOlderMessages: Bool {
        return streams.loadingOlderMessages.value
    }

    var readReceipts: Observable<ReadReceipts> {
        return streams.readReceipts.asObservable()
    }

    /// The threads of the loaded messages.
    var threads: Observable<MessageThreads> {
        return streams.threads.asObservable()
    }

    var hash: String {
        return info.hash
    }

    var avatar: String {
        return info.avatar
    }

    var title: String {
        return info.title
    }

    var description: String {
        return info.description
    }

    var preferences: ConversationPreferences {
        return info.preferences
    }

    var permissions: ConversationPermissions {
        return info.permissions
    }

    var isSynchronizing: Bool {
        return info.isSynchronizing
    }

    var synchronizing: Observable<Bool> {
        return streams.info.map { $0.isSynchronizing }.distinctUntilChanged()
    }

    var type: ConversationType {
        return info.type
    }

    private var participants: [ConversationParticipant] {
        return info.participants
    }

    init(id: String, accountId: String, streams: ConversationStreams) {
        self.id = id
        self.accountId = accountId
        self.streams = streams
    }

    convenience init(id: String = "", accountId: String = "", info: ConversationInfo) {
        self.init(id: id, accountId: accountId, streams: ConversationStreams(info: info))
    }

    convenience init(type: ConversationType) {
        self.init(info: ConversationInfo(type: type))
    }

    convenience init(withParticipantUri participantUri: JamiURI, accountId: String, type: ConversationType, isLocal: Bool = false) {
        var info = ConversationInfo(type: type)
        info.participants = [ConversationParticipant(jamiId: participantUri.hash ?? "", isLocal: isLocal)]
        info.hash = participantUri.hash ?? ""
        self.init(accountId: accountId, info: info)
    }

    convenience init (withParticipantUri participantUri: JamiURI, accountId: String, hash: String, type: ConversationType) {
        var info = ConversationInfo(type: type)
        info.participants = [ConversationParticipant(jamiId: participantUri.hash ?? "")]
        info.hash = hash
        self.init(accountId: accountId, info: info)
    }

    static func == (lhs: ConversationModel, rhs: ConversationModel) -> Bool {
        if lhs.type != rhs.type { return false }
        /*
         Swarm conversations must have an unique id, unless it temporary oneToOne
         conversation. For non swarm conversations and for temporary swarm
         conversations check participant and accountId.
         */
        if !lhs.isSwarm() && !rhs.isSwarm() || lhs.id.isEmpty || rhs.id.isEmpty {
            if let rParticipant = rhs.getParticipants().first, let lParticipant = lhs.getParticipants().first {
                return (lParticipant == rParticipant && lhs.accountId == rhs.accountId)
            }
            return false
        }
        return lhs.id == rhs.id
    }

    func getLastReadMessage() -> String? {
        return self.participants.filter { participant in
            participant.isLocal
        }.first?.lastDisplayed
    }

    func isCoredialog() -> Bool {
        return info.isCoredialog
    }

    var profileKind: ConversationProfileKind {
        return info.profileKind
    }

    func isCoreDialogMatch(conversation: ConversationModel) -> Bool {
        return self.isCoredialog() &&
            conversation.isCoredialog() &&
            self.getParticipants().first == conversation.getParticipants().first
    }

    func getParticipants() -> [ConversationParticipant] {
        return self.participants.filter { participant in
            !participant.isLocal
        }
    }

    func getAllLocalParticipants() -> [ConversationParticipant] {
        return self.participants.filter { participant in
            participant.isLocal
        }
    }

    func getAllParticipants() -> [ConversationParticipant] {
        return self.participants
    }

    func getLocalParticipants() -> ConversationParticipant? {
        return self.participants.filter { participant in
            participant.isLocal
        }.first
    }

    func isDialog() -> Bool {
        return self.participants.count <= 2
    }

    func isOnlyLocalParticipant() -> Bool {
        return self.participants.filter { participant in
            !participant.isLocal
        }.isEmpty
    }

    func containsParticipant(participant: String) -> Bool {
        return self.getParticipants()
            .map { participant in
                return participant.jamiId
            }
            .contains(participant)
    }

    func getConversationURI() -> String {
        return "swarm:" + self.id
    }

    func isSwarm() -> Bool {
        return self.type != .sip
    }

    func isSip() -> Bool {
        return self.type == .sip
    }

}
