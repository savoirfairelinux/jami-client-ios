// swiftlint:disable all
// Generated using SwiftGen — https://github.com/SwiftGen/SwiftGen

import Foundation

// swiftlint:disable superfluous_disable_command file_length implicit_return prefer_self_in_static_references

// MARK: - Strings

// swiftlint:disable explicit_type_interface function_parameter_count identifier_name line_length
// swiftlint:disable nesting type_body_length type_name vertical_whitespace_opening_braces
internal enum L10n {
  internal enum AboutJami {
    /// Community Management
    internal static let communityManagement = L10n.tr("Localizable", "aboutJami.communityManagement", fallback: "Community Management")
    /// Contribute
    internal static let contribute = L10n.tr("Localizable", "aboutJami.contribute", fallback: "Contribute")
    /// Jami, a GNU package, is software for universal and distributed peer-to-peer communication that respects the freedom and privacy of its users. Visit
    internal static let declaration1 = L10n.tr("Localizable", "aboutJami.declaration1", fallback: "Jami, a GNU package, is software for universal and distributed peer-to-peer communication that respects the freedom and privacy of its users. Visit")
    /// to learn more.
    internal static let declaration2 = L10n.tr("Localizable", "aboutJami.declaration2", fallback: "to learn more.")
    /// Developers
    internal static let developers = L10n.tr("Localizable", "aboutJami.developers", fallback: "Developers")
    /// Feedback
    internal static let feedback = L10n.tr("Localizable", "aboutJami.feedback", fallback: "Feedback")
    /// We would like to thank our contributors, whose efforts over many years have made this software what it is.
    internal static let header = L10n.tr("Localizable", "aboutJami.header", fallback: "We would like to thank our contributors, whose efforts over many years have made this software what it is.")
    /// This is a list of people who have made a significant investment of time, with useful results, into Jami. Any such contributors who want to be added to the list should contact us.
    internal static let info = L10n.tr("Localizable", "aboutJami.info", fallback: "This is a list of people who have made a significant investment of time, with useful results, into Jami. Any such contributors who want to be added to the list should contact us.")
    /// Media
    internal static let media = L10n.tr("Localizable", "aboutJami.media", fallback: "Media")
    /// This program comes with absolutely no warranty. See the
    internal static let noWarranty1 = L10n.tr("Localizable", "aboutJami.noWarranty1", fallback: "This program comes with absolutely no warranty. See the")
    /// version 3 or later for details.
    internal static let noWarranty2 = L10n.tr("Localizable", "aboutJami.noWarranty2", fallback: "version 3 or later for details.")
    /// Special thanks to
    internal static let specialThanks = L10n.tr("Localizable", "aboutJami.specialThanks", fallback: "Special thanks to")
  }
  internal enum Accessibility {
    /// About Jami
    internal static let aboutJamiTitle = L10n.tr("Localizable", "accessibility.aboutJamiTitle", fallback: "About Jami")
    /// Double-tap to edit the profile
    internal static let accountSummaryEditProfileHint = L10n.tr("Localizable", "accessibility.accountSummaryEditProfileHint", fallback: "Double-tap to edit the profile")
    /// Settings
    internal static let accountSummaryEditSettingsButton = L10n.tr("Localizable", "accessibility.accountSummaryEditSettingsButton", fallback: "Settings")
    /// QR Code
    internal static let accountSummaryQrCode = L10n.tr("Localizable", "accessibility.accountSummaryQrCode", fallback: "QR Code")
    /// Double-tap to view the account QR code
    internal static let accountSummaryQrCodeHint = L10n.tr("Localizable", "accessibility.accountSummaryQrCodeHint", fallback: "Double-tap to view the account QR code")
    /// Duration
    internal static let audioPlayerDuration = L10n.tr("Localizable", "accessibility.audioPlayerDuration", fallback: "Duration")
    /// Elapsed time
    internal static let audioPlayerElapsedTime = L10n.tr("Localizable", "accessibility.audioPlayerElapsedTime", fallback: "Elapsed time")
    /// Mute
    internal static let audioPlayerMute = L10n.tr("Localizable", "accessibility.audioPlayerMute", fallback: "Mute")
    /// Pause
    internal static let audioPlayerPause = L10n.tr("Localizable", "accessibility.audioPlayerPause", fallback: "Pause")
    /// Play
    internal static let audioPlayerPlay = L10n.tr("Localizable", "accessibility.audioPlayerPlay", fallback: "Play")
    /// Seek
    internal static let audioPlayerSeek = L10n.tr("Localizable", "accessibility.audioPlayerSeek", fallback: "Seek")
    /// Audio unavailable
    internal static let audioPlayerUnavailable = L10n.tr("Localizable", "accessibility.audioPlayerUnavailable", fallback: "Audio unavailable")
    /// Unmute
    internal static let audioPlayerUnmute = L10n.tr("Localizable", "accessibility.audioPlayerUnmute", fallback: "Unmute")
    /// Double-tap to shrink the picture
    internal static let avatarCollapseHint = L10n.tr("Localizable", "accessibility.avatarCollapseHint", fallback: "Double-tap to shrink the picture")
    /// Double-tap to enlarge the picture
    internal static let avatarExpandHint = L10n.tr("Localizable", "accessibility.avatarExpandHint", fallback: "Double-tap to enlarge the picture")
    /// Close
    internal static let close = L10n.tr("Localizable", "accessibility.close", fallback: "Close")
    /// Double-tap to open camera
    internal static let conversationCameraHint = L10n.tr("Localizable", "accessibility.conversationCameraHint", fallback: "Double-tap to open camera")
    /// Compose a message
    internal static let conversationComposeMessage = L10n.tr("Localizable", "accessibility.conversationComposeMessage", fallback: "Compose a message")
    /// Message sent
    internal static let conversationMessageSent = L10n.tr("Localizable", "accessibility.conversationMessageSent", fallback: "Message sent")
    /// Conversation blocked
    internal static let conversationRowBlocked = L10n.tr("Localizable", "accessibility.conversationRowBlocked", fallback: "Conversation blocked")
    /// Last message at %@
    internal static func conversationRowLastMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.conversationRowLastMessage", String(describing: p1), fallback: "Last message at %@")
    }
    /// Synchronization in progress
    internal static let conversationRowSyncing = L10n.tr("Localizable", "accessibility.conversationRowSyncing", fallback: "Synchronization in progress")
    /// %@ unread messages.
    internal static func conversationRowUnreadCount(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.conversationRowUnreadCount", String(describing: p1), fallback: "%@ unread messages.")
    }
    /// Share media
    internal static let conversationShareMedia = L10n.tr("Localizable", "accessibility.conversationShareMedia", fallback: "Share media")
    /// Start video call with %@
    internal static func conversationStartVideoCall(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.conversationStartVideoCall", String(describing: p1), fallback: "Start video call with %@")
    }
    /// Start audio call with %@
    internal static func conversationStartVoiceCall(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.conversationStartVoiceCall", String(describing: p1), fallback: "Start audio call with %@")
    }
    /// Enter username to check availability.
    internal static let createAccountVerifyUsernamePrompt = L10n.tr("Localizable", "accessibility.createAccountVerifyUsernamePrompt", fallback: "Enter username to check availability.")
    /// %@, unable to load
    internal static func draftAttachmentFailed(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.draftAttachmentFailed", String(describing: p1), fallback: "%@, unable to load")
    }
    /// %@, loading
    internal static func draftAttachmentLoading(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.draftAttachmentLoading", String(describing: p1), fallback: "%@, loading")
    }
    /// Attachments removed
    internal static let draftAttachmentsDiscarded = L10n.tr("Localizable", "accessibility.draftAttachmentsDiscarded", fallback: "Attachments removed")
    /// %d more attachments
    internal static func draftAttachmentsMore(_ p1: Int) -> String {
      return L10n.tr("Localizable", "accessibility.draftAttachmentsMore", p1, fallback: "%d more attachments")
    }
    /// Added: %@
    internal static func editHistoryAdded(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.editHistoryAdded", String(describing: p1), fallback: "Added: %@")
    }
    /// Copied
    internal static let editHistoryCopied = L10n.tr("Localizable", "accessibility.editHistoryCopied", fallback: "Copied")
    /// Removed: %@
    internal static func editHistoryRemoved(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.editHistoryRemoved", String(describing: p1), fallback: "Removed: %@")
    }
    /// File received, name not available
    internal static let fileTransferUnnamed = L10n.tr("Localizable", "accessibility.fileTransferUnnamed", fallback: "File received, name not available")
    /// In reply to message
    internal static let inReply = L10n.tr("Localizable", "accessibility.inReply", fallback: "In reply to message")
    /// Message deleted
    internal static let messageBubbleDeleted = L10n.tr("Localizable", "accessibility.messageBubbleDeleted", fallback: "Message deleted")
    /// Edited
    internal static let messageBubbleEdited = L10n.tr("Localizable", "accessibility.messageBubbleEdited", fallback: "Edited")
    /// Read
    internal static let messageBubbleRead = L10n.tr("Localizable", "accessibility.messageBubbleRead", fallback: "Read")
    /// Unread
    internal static let messageBubbleUnread = L10n.tr("Localizable", "accessibility.messageBubbleUnread", fallback: "Unread")
    /// %1$@ %2$d
    internal static func messageReactionCount(_ p1: Any, _ p2: Int) -> String {
      return L10n.tr("Localizable", "accessibility.messageReactionCount", String(describing: p1), p2, fallback: "%1$@ %2$d")
    }
    /// %@, including you
    internal static func messageReactionIncludingYou(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.messageReactionIncludingYou", String(describing: p1), fallback: "%@, including you")
    }
    /// Reactions
    internal static let messageReactions = L10n.tr("Localizable", "accessibility.messageReactions", fallback: "Reactions")
    /// Shows who reacted
    internal static let messageReactionsHint = L10n.tr("Localizable", "accessibility.messageReactionsHint", fallback: "Shows who reacted")
    /// %d more
    internal static func messageReactionsMore(_ p1: Int) -> String {
      return L10n.tr("Localizable", "accessibility.messageReactionsMore", p1, fallback: "%d more")
    }
    /// Received
    internal static let messageReceivedDate = L10n.tr("Localizable", "accessibility.messageReceivedDate", fallback: "Received")
    /// Sent
    internal static let messageSentDate = L10n.tr("Localizable", "accessibility.messageSentDate", fallback: "Sent")
    /// %d new messages
    internal static func newMessagesCount(_ p1: Int) -> String {
      return L10n.tr("Localizable", "accessibility.newMessagesCount", p1, fallback: "%d new messages")
    }
    /// 1 new message
    internal static let oneNewMessage = L10n.tr("Localizable", "accessibility.oneNewMessage", fallback: "1 new message")
    /// Double-tap to review feeds you were invited to
    internal static let pendingFeedsRowHint = L10n.tr("Localizable", "accessibility.pendingFeedsRowHint", fallback: "Double-tap to review feeds you were invited to")
    /// Available feeds: %@ feed invitations
    internal static func pendingFeedsRowPlural(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.pendingFeedsRowPlural", String(describing: p1), fallback: "Available feeds: %@ feed invitations")
    }
    /// Available feed: %@ feed invitation
    internal static func pendingFeedsRowSingular(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.pendingFeedsRowSingular", String(describing: p1), fallback: "Available feed: %@ feed invitation")
    }
    /// Accept invitation
    internal static let pendingRequestsListAcceptInvitation = L10n.tr("Localizable", "accessibility.pendingRequestsListAcceptInvitation", fallback: "Accept invitation")
    /// Block invitation sender
    internal static let pendingRequestsListBlockUser = L10n.tr("Localizable", "accessibility.pendingRequestsListBlockUser", fallback: "Block invitation sender")
    /// Dismiss feed invitation
    internal static let pendingRequestsListDismissFeed = L10n.tr("Localizable", "accessibility.pendingRequestsListDismissFeed", fallback: "Dismiss feed invitation")
    /// Decline invitation
    internal static let pendingRequestsListRejectInvitation = L10n.tr("Localizable", "accessibility.pendingRequestsListRejectInvitation", fallback: "Decline invitation")
    /// Subscribe to feed
    internal static let pendingRequestsListSubscribeFeed = L10n.tr("Localizable", "accessibility.pendingRequestsListSubscribeFeed", fallback: "Subscribe to feed")
    /// Double-tap to review and reply to invitations you received
    internal static let pendingRequestsRowHint = L10n.tr("Localizable", "accessibility.pendingRequestsRowHint", fallback: "Double-tap to review and reply to invitations you received")
    /// Invitations received: %@ pending invitations
    internal static func pendingRequestsRowPlural(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.pendingRequestsRowPlural", String(describing: p1), fallback: "Invitations received: %@ pending invitations")
    }
    /// Invitation received: %@ pending invitation
    internal static func pendingRequestsRowSingular(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.pendingRequestsRowSingular", String(describing: p1), fallback: "Invitation received: %@ pending invitation")
    }
    /// Profile picture
    internal static let profilePicturePicker = L10n.tr("Localizable", "accessibility.profilePicturePicker", fallback: "Profile picture")
    /// Double-tap to take a picture or select a picture from the library
    internal static let profilePicturePickerHint = L10n.tr("Localizable", "accessibility.profilePicturePickerHint", fallback: "Double-tap to take a picture or select a picture from the library")
    /// Remove %@
    internal static func removeReaction(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.removeReaction", String(describing: p1), fallback: "Remove %@")
    }
    /// Scroll to latest message
    internal static let scrollToLatestMessage = L10n.tr("Localizable", "accessibility.scrollToLatestMessage", fallback: "Scroll to latest message")
    /// Show original message
    internal static let showReplyTarget = L10n.tr("Localizable", "accessibility.showReplyTarget", fallback: "Show original message")
    /// Add account
    internal static let smartListAddAccount = L10n.tr("Localizable", "accessibility.smartListAddAccount", fallback: "Add account")
    /// The current account is %@
    internal static func smartListConnectedAs(_ p1: Any) -> String {
      return L10n.tr("Localizable", "accessibility.smartListConnectedAs", String(describing: p1), fallback: "The current account is %@")
    }
    /// Switch account
    internal static let smartListSwitchAccounts = L10n.tr("Localizable", "accessibility.smartListSwitchAccounts", fallback: "Switch account")
    /// Group picture
    internal static let swarmPicturePicker = L10n.tr("Localizable", "accessibility.swarmPicturePicker", fallback: "Group picture")
    /// Empty text message received. This might not have been sent correctly.
    internal static let textEmpty = L10n.tr("Localizable", "accessibility.textEmpty", fallback: "Empty text message received. This might not have been sent correctly.")
    /// Available
    internal static let userPresenceAvailable = L10n.tr("Localizable", "accessibility.userPresenceAvailable", fallback: "Available")
    /// Online
    internal static let userPresenceOnline = L10n.tr("Localizable", "accessibility.userPresenceOnline", fallback: "Online")
    /// Recording deleted
    internal static let voiceMessageDeleted = L10n.tr("Localizable", "accessibility.voiceMessageDeleted", fallback: "Recording deleted")
    /// Recording
    internal static let voiceMessageRecording = L10n.tr("Localizable", "accessibility.voiceMessageRecording", fallback: "Recording")
    /// Send voice message
    internal static let voiceMessageSend = L10n.tr("Localizable", "accessibility.voiceMessageSend", fallback: "Send voice message")
    /// Stop recording
    internal static let voiceMessageStop = L10n.tr("Localizable", "accessibility.voiceMessageStop", fallback: "Stop recording")
    /// Welcome to Jami
    internal static let welcomeToJamiTitle = L10n.tr("Localizable", "accessibility.welcomeToJamiTitle", fallback: "Welcome to Jami")
    internal enum Account {
      /// Token QR code
      internal static let tokenQRcode = L10n.tr("Localizable", "accessibility.account.tokenQRcode", fallback: "Token QR code")
    }
    internal enum Call {
      /// Lasted %@
      internal static func lasted(_ p1: Any) -> String {
        return L10n.tr("Localizable", "accessibility.call.lasted", String(describing: p1), fallback: "Lasted %@")
      }
    }
    internal enum Calls {
      internal enum Alter {
        /// Add participant
        internal static let addParticipant = L10n.tr("Localizable", "accessibility.calls.alter.addParticipant", fallback: "Add participant")
        /// End call
        internal static let endCall = L10n.tr("Localizable", "accessibility.calls.alter.endCall", fallback: "End call")
        /// Open conversation
        internal static let openConversation = L10n.tr("Localizable", "accessibility.calls.alter.openConversation", fallback: "Open conversation")
        /// Resume call
        internal static let pauseCall = L10n.tr("Localizable", "accessibility.calls.alter.pauseCall", fallback: "Resume call")
        /// Lower hand
        internal static let raiseHand = L10n.tr("Localizable", "accessibility.calls.alter.raiseHand", fallback: "Lower hand")
        /// Show dialpad
        internal static let showDialpad = L10n.tr("Localizable", "accessibility.calls.alter.showDialpad", fallback: "Show dialpad")
        /// Switch camera
        internal static let switchCamera = L10n.tr("Localizable", "accessibility.calls.alter.switchCamera", fallback: "Switch camera")
        /// Unmute microphone
        internal static let toggleAudio = L10n.tr("Localizable", "accessibility.calls.alter.toggleAudio", fallback: "Unmute microphone")
        /// Turn off speaker
        internal static let toggleSpeaker = L10n.tr("Localizable", "accessibility.calls.alter.toggleSpeaker", fallback: "Turn off speaker")
        /// Stop camera
        internal static let toggleVideo = L10n.tr("Localizable", "accessibility.calls.alter.toggleVideo", fallback: "Stop camera")
      }
      internal enum Default {
        /// Add participant
        internal static let addParticipant = L10n.tr("Localizable", "accessibility.calls.default.addParticipant", fallback: "Add participant")
        /// End call
        internal static let endCall = L10n.tr("Localizable", "accessibility.calls.default.endCall", fallback: "End call")
        /// Open conversation
        internal static let openConversation = L10n.tr("Localizable", "accessibility.calls.default.openConversation", fallback: "Open conversation")
        /// Pause call
        internal static let pauseCall = L10n.tr("Localizable", "accessibility.calls.default.pauseCall", fallback: "Pause call")
        /// Raise hand
        internal static let raiseHand = L10n.tr("Localizable", "accessibility.calls.default.raiseHand", fallback: "Raise hand")
        /// Show dialpad
        internal static let showDialpad = L10n.tr("Localizable", "accessibility.calls.default.showDialpad", fallback: "Show dialpad")
        /// Switch camera
        internal static let switchCamera = L10n.tr("Localizable", "accessibility.calls.default.switchCamera", fallback: "Switch camera")
        /// Mute microphone
        internal static let toggleAudio = L10n.tr("Localizable", "accessibility.calls.default.toggleAudio", fallback: "Mute microphone")
        /// Turn on speaker
        internal static let toggleSpeaker = L10n.tr("Localizable", "accessibility.calls.default.toggleSpeaker", fallback: "Turn on speaker")
        /// Start camera
        internal static let toggleVideo = L10n.tr("Localizable", "accessibility.calls.default.toggleVideo", fallback: "Start camera")
      }
    }
    internal enum Conference {
      /// Camera off
      internal static let cameraOff = L10n.tr("Localizable", "accessibility.conference.cameraOff", fallback: "Camera off")
      /// Crop video
      internal static let cropVideo = L10n.tr("Localizable", "accessibility.conference.cropVideo", fallback: "Crop video")
      /// End call
      internal static let endCall = L10n.tr("Localizable", "accessibility.conference.endCall", fallback: "End call")
      /// Hand raised
      internal static let handRaised = L10n.tr("Localizable", "accessibility.conference.handRaised", fallback: "Hand raised")
      /// Hide your video
      internal static let hideLocalPreview = L10n.tr("Localizable", "accessibility.conference.hideLocalPreview", fallback: "Hide your video")
      /// Your video
      internal static let localPreview = L10n.tr("Localizable", "accessibility.conference.localPreview", fallback: "Your video")
      /// Lower hand
      internal static let lowerHand = L10n.tr("Localizable", "accessibility.conference.lowerHand", fallback: "Lower hand")
      /// Maximize
      internal static let maximize = L10n.tr("Localizable", "accessibility.conference.maximize", fallback: "Maximize")
      /// Microphone muted
      internal static let microphoneMuted = L10n.tr("Localizable", "accessibility.conference.microphoneMuted", fallback: "Microphone muted")
      /// Minimize
      internal static let minimize = L10n.tr("Localizable", "accessibility.conference.minimize", fallback: "Minimize")
      /// Moderator
      internal static let moderator = L10n.tr("Localizable", "accessibility.conference.moderator", fallback: "Moderator")
      /// Mute audio
      internal static let muteAudio = L10n.tr("Localizable", "accessibility.conference.muteAudio", fallback: "Mute audio")
      /// Recording
      internal static let recording = L10n.tr("Localizable", "accessibility.conference.recording", fallback: "Recording")
      /// Set moderator
      internal static let setModerator = L10n.tr("Localizable", "accessibility.conference.setModerator", fallback: "Set moderator")
      /// Show full video
      internal static let showFullVideo = L10n.tr("Localizable", "accessibility.conference.showFullVideo", fallback: "Show full video")
      /// Show your video
      internal static let showLocalPreview = L10n.tr("Localizable", "accessibility.conference.showLocalPreview", fallback: "Show your video")
      /// Show participants
      internal static let showParticipants = L10n.tr("Localizable", "accessibility.conference.showParticipants", fallback: "Show participants")
      /// Speaking
      internal static let speaking = L10n.tr("Localizable", "accessibility.conference.speaking", fallback: "Speaking")
      /// Unmute audio
      internal static let unmuteAudio = L10n.tr("Localizable", "accessibility.conference.unmuteAudio", fallback: "Unmute audio")
      /// Unset moderator
      internal static let unsetModerator = L10n.tr("Localizable", "accessibility.conference.unsetModerator", fallback: "Unset moderator")
    }
    internal enum FileTransfer {
      /// File: %@, received
      internal static func received(_ p1: Any) -> String {
        return L10n.tr("Localizable", "accessibility.fileTransfer.received", String(describing: p1), fallback: "File: %@, received")
      }
      /// File: %@, sent
      internal static func sent(_ p1: Any) -> String {
        return L10n.tr("Localizable", "accessibility.fileTransfer.sent", String(describing: p1), fallback: "File: %@, sent")
      }
    }
    internal enum Text {
      /// %@, message received
      internal static func received(_ p1: Any) -> String {
        return L10n.tr("Localizable", "accessibility.text.received", String(describing: p1), fallback: "%@, message received")
      }
      /// %@, message sent
      internal static func sent(_ p1: Any) -> String {
        return L10n.tr("Localizable", "accessibility.text.sent", String(describing: p1), fallback: "%@, message sent")
      }
    }
  }
  internal enum Account {
    /// Account Status
    internal static let accountStatus = L10n.tr("Localizable", "account.accountStatus", fallback: "Account Status")
    /// Advanced Features
    internal static let advancedFeatures = L10n.tr("Localizable", "account.advancedFeatures", fallback: "Advanced Features")
    /// Configure
    internal static let configure = L10n.tr("Localizable", "account.configure", fallback: "Configure")
    /// Configure SIP Account
    internal static let createSipAccount = L10n.tr("Localizable", "account.createSipAccount", fallback: "Configure SIP Account")
    /// Enable Account
    internal static let enableAccount = L10n.tr("Localizable", "account.enableAccount", fallback: "Enable Account")
    /// Me
    internal static let me = L10n.tr("Localizable", "account.me", fallback: "Me")
    /// Account requires migration.
    internal static let needMigration = L10n.tr("Localizable", "account.needMigration", fallback: "Account requires migration.")
    /// Port
    internal static let port = L10n.tr("Localizable", "account.port", fallback: "Port")
    /// Enter Port Number
    internal static let portLabel = L10n.tr("Localizable", "account.portLabel", fallback: "Enter Port Number")
    /// Proxy
    internal static let proxyServer = L10n.tr("Localizable", "account.proxyServer", fallback: "Proxy")
    /// Enter Address
    internal static let serverLabel = L10n.tr("Localizable", "account.serverLabel", fallback: "Enter Address")
    /// SIP Account
    internal static let sipAccount = L10n.tr("Localizable", "account.sipAccount", fallback: "SIP Account")
    /// Server
    internal static let sipServer = L10n.tr("Localizable", "account.sipServer", fallback: "Server")
    /// Connecting
    internal static let statusConnecting = L10n.tr("Localizable", "account.statusConnecting", fallback: "Connecting")
    /// Connection Error
    internal static let statusConnectionerror = L10n.tr("Localizable", "account.statusConnectionerror", fallback: "Connection Error")
    /// Offline
    internal static let statusOffline = L10n.tr("Localizable", "account.statusOffline", fallback: "Offline")
    /// Online
    internal static let statusOnline = L10n.tr("Localizable", "account.statusOnline", fallback: "Online")
    /// Unknown
    internal static let statusUnknown = L10n.tr("Localizable", "account.statusUnknown", fallback: "Unknown")
  }
  internal enum AccountPage {
    /// Account
    internal static let accountHeader = L10n.tr("Localizable", "accountPage.accountHeader", fallback: "Account")
    /// Account identity
    internal static let accountIdentity = L10n.tr("Localizable", "accountPage.accountIdentity", fallback: "Account identity")
    /// These settings will only apply to this account.
    internal static let accountSettingsExplanation = L10n.tr("Localizable", "accountPage.accountSettingsExplanation", fallback: "These settings will only apply to this account.")
    /// Allow IP auto rewrite
    internal static let allowIPAutoRewrite = L10n.tr("Localizable", "accountPage.allowIPAutoRewrite", fallback: "Allow IP auto rewrite")
    /// App settings
    internal static let appSettings = L10n.tr("Localizable", "accountPage.appSettings", fallback: "App settings")
    /// These settings will apply to the entire application.
    internal static let appSettingsExplanation = L10n.tr("Localizable", "accountPage.appSettingsExplanation", fallback: "These settings will apply to the entire application.")
    /// Auto register after expiration
    internal static let autoRegistration = L10n.tr("Localizable", "accountPage.autoRegistration", fallback: "Auto register after expiration")
    /// Blocked contacts
    internal static let blockedContacts = L10n.tr("Localizable", "accountPage.blockedContacts", fallback: "Blocked contacts")
    /// After enabling booth mode, all the conversations will be removed.
    internal static let boothModeAlertMessage = L10n.tr("Localizable", "accountPage.boothModeAlertMessage", fallback: "After enabling booth mode, all the conversations will be removed.")
    /// In booth mode conversation history not saved and jami functionality limited by making outgoing calls. When you enable booth mode all your conversations will be removed.
    internal static let boothModeExplanation = L10n.tr("Localizable", "accountPage.boothModeExplanation", fallback: "In booth mode conversation history not saved and jami functionality limited by making outgoing calls. When you enable booth mode all your conversations will be removed.")
    /// Bootstrap
    internal static let bootstrap = L10n.tr("Localizable", "accountPage.bootstrap", fallback: "Bootstrap")
    /// Allow calls from unknown contacts.
    internal static let callsFromUnknownContacts = L10n.tr("Localizable", "accountPage.callsFromUnknownContacts", fallback: "Allow calls from unknown contacts.")
    /// Change password
    internal static let changePassword = L10n.tr("Localizable", "accountPage.changePassword", fallback: "Change password")
    /// Incorrect password
    internal static let changePasswordError = L10n.tr("Localizable", "accountPage.changePasswordError", fallback: "Incorrect password")
    /// Chats
    internal static let chats = L10n.tr("Localizable", "accountPage.chats", fallback: "Chats")
    /// Connectivity and configurations
    internal static let connectivityAndConfiguration = L10n.tr("Localizable", "accountPage.connectivityAndConfiguration", fallback: "Connectivity and configurations")
    /// Connectivity
    internal static let connectivityHeader = L10n.tr("Localizable", "accountPage.connectivityHeader", fallback: "Connectivity")
    /// Contact me using “%s” on the Jami distributed communication platform: https://jami.net
    internal static func contactMeOnJamiContant(_ p1: UnsafePointer<CChar>) -> String {
      return L10n.tr("Localizable", "accountPage.contactMeOnJamiContant", p1, fallback: "Contact me using “%s” on the Jami distributed communication platform: https://jami.net")
    }
    /// Contact me on Jami!
    internal static let contactMeOnJamiTitle = L10n.tr("Localizable", "accountPage.contactMeOnJamiTitle", fallback: "Contact me on Jami!")
    /// Set password
    internal static let createPassword = L10n.tr("Localizable", "accountPage.createPassword", fallback: "Set password")
    /// Enter current password
    internal static let currentPasswordPlaceholder = L10n.tr("Localizable", "accountPage.currentPasswordPlaceholder", fallback: "Enter current password")
    /// Current proxy
    internal static let currentProxy = L10n.tr("Localizable", "accountPage.currentProxy", fallback: "Current proxy")
    /// Device revocation error
    internal static let deviceRevocationError = L10n.tr("Localizable", "accountPage.deviceRevocationError", fallback: "Device revocation error")
    /// Removing…
    internal static let deviceRevocationProgress = L10n.tr("Localizable", "accountPage.deviceRevocationProgress", fallback: "Removing…")
    /// Device removed
    internal static let deviceRevocationSuccess = L10n.tr("Localizable", "accountPage.deviceRevocationSuccess", fallback: "Device removed")
    /// Try again
    internal static let deviceRevocationTryAgain = L10n.tr("Localizable", "accountPage.deviceRevocationTryAgain", fallback: "Try again")
    /// Unknown device
    internal static let deviceRevocationUnknownDevice = L10n.tr("Localizable", "accountPage.deviceRevocationUnknownDevice", fallback: "Unknown device")
    /// Incorrect password
    internal static let deviceRevocationWrongPassword = L10n.tr("Localizable", "accountPage.deviceRevocationWrongPassword", fallback: "Incorrect password")
    /// Device revocation completed
    internal static let deviceRevoked = L10n.tr("Localizable", "accountPage.deviceRevoked", fallback: "Device revocation completed")
    /// Devices
    internal static let devicesListHeader = L10n.tr("Localizable", "accountPage.devicesListHeader", fallback: "Devices")
    /// OpenDHT configuration
    internal static let dhtConfiguration = L10n.tr("Localizable", "accountPage.dhtConfiguration", fallback: "OpenDHT configuration")
    /// Disable Booth Mode
    internal static let disableBoothMode = L10n.tr("Localizable", "accountPage.disableBoothMode", fallback: "Disable Booth Mode")
    /// Please provide the account password
    internal static let disableBoothModeExplanation = L10n.tr("Localizable", "accountPage.disableBoothModeExplanation", fallback: "Please provide the account password")
    /// Edit Profile
    internal static let editProfile = L10n.tr("Localizable", "accountPage.editProfile", fallback: "Edit Profile")
    /// Expiration time
    internal static let editSipExpirationTime = L10n.tr("Localizable", "accountPage.editSipExpirationTime", fallback: "Expiration time")
    /// Enable Booth Mode
    internal static let enableBoothMode = L10n.tr("Localizable", "accountPage.enableBoothMode", fallback: "Enable Booth Mode")
    /// Enable notifications
    internal static let enableNotifications = L10n.tr("Localizable", "accountPage.enableNotifications", fallback: "Enable notifications")
    /// Enable SDES key exchange
    internal static let enableSRTP = L10n.tr("Localizable", "accountPage.enableSRTP", fallback: "Enable SDES key exchange")
    /// Password
    internal static let encryptAccount = L10n.tr("Localizable", "accountPage.encryptAccount", fallback: "Password")
    /// Encrypt negotiation (TLS)
    internal static let encryptNegotiation = L10n.tr("Localizable", "accountPage.encryptNegotiation", fallback: "Encrypt negotiation (TLS)")
    /// Generating PIN code…
    internal static let generatingPin = L10n.tr("Localizable", "accountPage.generatingPin", fallback: "Generating PIN code…")
    /// Enter a valid address
    internal static let invalidAddress = L10n.tr("Localizable", "accountPage.invalidAddress", fallback: "Enter a valid address")
    /// Enter a value between 0 and 65535
    internal static let invalidPort = L10n.tr("Localizable", "accountPage.invalidPort", fallback: "Enter a value between 0 and 65535")
    /// Enter a value between 60 and 604800 seconds
    internal static let invalidSipExpirationTime = L10n.tr("Localizable", "accountPage.invalidSipExpirationTime", fallback: "Enter a value between 60 and 604800 seconds")
    /// Invite friends
    internal static let inviteFriends = L10n.tr("Localizable", "accountPage.inviteFriends", fallback: "Invite friends")
    /// Link another device
    internal static let linkDeviceTitle = L10n.tr("Localizable", "accountPage.linkDeviceTitle", fallback: "Link another device")
    /// Linked devices
    internal static let linkedDevices = L10n.tr("Localizable", "accountPage.linkedDevices", fallback: "Linked devices")
    /// Manage account
    internal static let manageAccount = L10n.tr("Localizable", "accountPage.manageAccount", fallback: "Manage account")
    /// Name server
    internal static let nameServer = L10n.tr("Localizable", "accountPage.nameServer", fallback: "Name server")
    /// Confirm new password
    internal static let newPasswordConfirmPlaceholder = L10n.tr("Localizable", "accountPage.newPasswordConfirmPlaceholder", fallback: "Confirm new password")
    /// Enter new password
    internal static let newPasswordPlaceholder = L10n.tr("Localizable", "accountPage.newPasswordPlaceholder", fallback: "Enter new password")
    /// To enable Booth mode, password protect the account first.
    internal static let noBoothMode = L10n.tr("Localizable", "accountPage.noBoothMode", fallback: "To enable Booth mode, password protect the account first.")
    /// Unable to receive notifications when proxy is disabled.
    internal static let noProxyExplanationLabel = L10n.tr("Localizable", "accountPage.noProxyExplanationLabel", fallback: "Unable to receive notifications when proxy is disabled.")
    /// Notifications for Jami are disabled. Enable it in device settings in order to use this feature.
    internal static let notificationError = L10n.tr("Localizable", "accountPage.notificationError", fallback: "Notifications for Jami are disabled. Enable it in device settings in order to use this feature.")
    /// Notifications
    internal static let notificationsHeader = L10n.tr("Localizable", "accountPage.notificationsHeader", fallback: "Notifications")
    /// Notifications
    internal static let notificationTitle = L10n.tr("Localizable", "accountPage.notificationTitle", fallback: "Notifications")
    /// Other
    internal static let other = L10n.tr("Localizable", "accountPage.other", fallback: "Other")
    /// Other linked devices
    internal static let otherDevices = L10n.tr("Localizable", "accountPage.otherDevices", fallback: "Other linked devices")
    /// Password set
    internal static let passwordCreated = L10n.tr("Localizable", "accountPage.passwordCreated", fallback: "Password set")
    /// Your Jami account is registered only on this device as an archive containing the keys of your account. Access to this archive can be protected with a password.
    internal static let passwordExplanation = L10n.tr("Localizable", "accountPage.passwordExplanation", fallback: "Your Jami account is registered only on this device as an archive containing the keys of your account. Access to this archive can be protected with a password.")
    /// The account is password protected. Enter the password to generate a PIN code.
    internal static let passwordForPin = L10n.tr("Localizable", "accountPage.passwordForPin", fallback: "The account is password protected. Enter the password to generate a PIN code.")
    /// Enter account password
    internal static let passwordPlaceholder = L10n.tr("Localizable", "accountPage.passwordPlaceholder", fallback: "Enter account password")
    /// Passwords do not match.
    internal static let passwordsDoNotMatch = L10n.tr("Localizable", "accountPage.passwordsDoNotMatch", fallback: "Passwords do not match.")
    /// Password updated
    internal static let passwordUpdated = L10n.tr("Localizable", "accountPage.passwordUpdated", fallback: "Password updated")
    /// Enable local peer discovery
    internal static let peerDiscovery = L10n.tr("Localizable", "accountPage.peerDiscovery", fallback: "Enable local peer discovery")
    /// Connect to other DHT nodes advertising on our local network
    internal static let peerDiscoveryExplanation = L10n.tr("Localizable", "accountPage.peerDiscoveryExplanation", fallback: "Connect to other DHT nodes advertising on our local network")
    /// An error occurred while generating the PIN code.
    internal static let pinError = L10n.tr("Localizable", "accountPage.pinError", fallback: "An error occurred while generating the PIN code.")
    /// Install and launch Jami. Select “Import from another device,” and scan the QR code. Alternatively, enter the PIN code manually.
    internal static let pinExplanationMessage = L10n.tr("Localizable", "accountPage.pinExplanationMessage", fallback: "Install and launch Jami. Select “Import from another device,” and scan the QR code. Alternatively, enter the PIN code manually.")
    /// On another device
    internal static let pinExplanationTitle = L10n.tr("Localizable", "accountPage.pinExplanationTitle", fallback: "On another device")
    /// Profile
    internal static let profileHeader = L10n.tr("Localizable", "accountPage.profileHeader", fallback: "Profile")
    /// Profile name
    internal static let profileName = L10n.tr("Localizable", "accountPage.profileName", fallback: "Profile name")
    /// Name not selected
    internal static let profileNameNotSelected = L10n.tr("Localizable", "accountPage.profileNameNotSelected", fallback: "Name not selected")
    /// Enter profile name
    internal static let profileNamePlaceholder = L10n.tr("Localizable", "accountPage.profileNamePlaceholder", fallback: "Enter profile name")
    /// Provide proxy address
    internal static let proxyAddressAlert = L10n.tr("Localizable", "accountPage.proxyAddressAlert", fallback: "Provide proxy address")
    /// In order to receive notifications, please enable proxy
    internal static let proxyDisabledAlertBody = L10n.tr("Localizable", "accountPage.proxyDisabledAlertBody", fallback: "In order to receive notifications, please enable proxy")
    /// Proxy Server Disabled
    internal static let proxyDisabledAlertTitle = L10n.tr("Localizable", "accountPage.proxyDisabledAlertTitle", fallback: "Proxy Server Disabled")
    /// Notifications are routed through a proxy. You can either use the default proxy, enter a custom proxy address, or provide a URL with a list of proxies.
    internal static let proxyExplanation = L10n.tr("Localizable", "accountPage.proxyExplanation", fallback: "Notifications are routed through a proxy. You can either use the default proxy, enter a custom proxy address, or provide a URL with a list of proxies.")
    /// Proxy
    internal static let proxyHeader = L10n.tr("Localizable", "accountPage.proxyHeader", fallback: "Proxy")
    /// Proxy list URL
    internal static let proxyListURL = L10n.tr("Localizable", "accountPage.proxyListURL", fallback: "Proxy list URL")
    /// Proxy address
    internal static let proxyPaceholder = L10n.tr("Localizable", "accountPage.proxyPaceholder", fallback: "Proxy address")
    /// Public address
    internal static let publicAddressHeader = L10n.tr("Localizable", "accountPage.publicAddressHeader", fallback: "Public address")
    /// Address
    internal static let publishedAddress = L10n.tr("Localizable", "accountPage.publishedAddress", fallback: "Address")
    /// Port
    internal static let publishedPort = L10n.tr("Localizable", "accountPage.publishedPort", fallback: "Port")
    /// Published same as local
    internal static let publishedSameAsLocal = L10n.tr("Localizable", "accountPage.publishedSameAsLocal", fallback: "Published same as local")
    /// The username is unavailable.
    internal static let registerNameErrorMessage = L10n.tr("Localizable", "accountPage.registerNameErrorMessage", fallback: "The username is unavailable.")
    /// Register a username to help others more easily find and reach you on Jami.
    internal static let registerNameExplanation = L10n.tr("Localizable", "accountPage.registerNameExplanation", fallback: "Register a username to help others more easily find and reach you on Jami.")
    /// If the account has not been backed up or added to another device, the account and registered username will be IRREVOCABLY LOST.
    internal static let removeAccountMessage = L10n.tr("Localizable", "accountPage.removeAccountMessage", fallback: "If the account has not been backed up or added to another device, the account and registered username will be IRREVOCABLY LOST.")
    /// Remove device
    internal static let removeDeviceTitle = L10n.tr("Localizable", "accountPage.removeDeviceTitle", fallback: "Remove device")
    /// Revoke
    internal static let revokeDeviceButton = L10n.tr("Localizable", "accountPage.revokeDeviceButton", fallback: "Revoke")
    /// Do you want to remove this device? This action cannot be undone.
    internal static let revokeDeviceMessage = L10n.tr("Localizable", "accountPage.revokeDeviceMessage", fallback: "Do you want to remove this device? This action cannot be undone.")
    /// Enter account password
    internal static let revokeDevicePlaceholder = L10n.tr("Localizable", "accountPage.revokeDevicePlaceholder", fallback: "Enter account password")
    /// Security
    internal static let security = L10n.tr("Localizable", "accountPage.security", fallback: "Security")
    /// Set time (in seconds) for registration expiration
    internal static let selectSipExpirationTime = L10n.tr("Localizable", "accountPage.selectSipExpirationTime", fallback: "Set time (in seconds) for registration expiration")
    /// Settings
    internal static let settingsHeader = L10n.tr("Localizable", "accountPage.settingsHeader", fallback: "Settings")
    /// Registration expiration time (seconds)
    internal static let sipExpirationTime = L10n.tr("Localizable", "accountPage.sipExpirationTime", fallback: "Registration expiration time (seconds)")
    /// Use STUN
    internal static let stunEnabled = L10n.tr("Localizable", "accountPage.stunEnabled", fallback: "Use STUN")
    /// STUN address
    internal static let stunServer = L10n.tr("Localizable", "accountPage.stunServer", fallback: "STUN address")
    /// This device
    internal static let thisDevice = L10n.tr("Localizable", "accountPage.thisDevice", fallback: "This device")
    /// Threaded view
    internal static let threadedView = L10n.tr("Localizable", "accountPage.threadedView", fallback: "Threaded view")
    /// Show replies in threads. Open a thread to read it and reply to it.
    internal static let threadedViewExplanation = L10n.tr("Localizable", "accountPage.threadedViewExplanation", fallback: "Show replies in threads. Open a thread to read it and reply to it.")
    /// Disable secure dialog check for incoming TLS data
    internal static let tlsDisableSecureDlgCheck = L10n.tr("Localizable", "accountPage.tlsDisableSecureDlgCheck", fallback: "Disable secure dialog check for incoming TLS data")
    /// Require a certificate for incoming TLS connections
    internal static let tlsRequireTlsCertificate = L10n.tr("Localizable", "accountPage.tlsRequireTlsCertificate", fallback: "Require a certificate for incoming TLS connections")
    /// Verify client TLS certificates
    internal static let tlsVerifyClientCertificates = L10n.tr("Localizable", "accountPage.tlsVerifyClientCertificates", fallback: "Verify client TLS certificates")
    /// Verify server TLS certificates
    internal static let tlsVerifyServerCertificates = L10n.tr("Localizable", "accountPage.tlsVerifyServerCertificates", fallback: "Verify server TLS certificates")
    /// Enable TURN
    internal static let turnEnabled = L10n.tr("Localizable", "accountPage.turnEnabled", fallback: "Enable TURN")
    /// TURN password
    internal static let turnPassword = L10n.tr("Localizable", "accountPage.turnPassword", fallback: "TURN password")
    /// TURN realm
    internal static let turnRealm = L10n.tr("Localizable", "accountPage.turnRealm", fallback: "TURN realm")
    /// TURN address
    internal static let turnServer = L10n.tr("Localizable", "accountPage.turnServer", fallback: "TURN address")
    /// TURN username
    internal static let turnUsername = L10n.tr("Localizable", "accountPage.turnUsername", fallback: "TURN username")
    /// Typing indicator
    internal static let typingIndicator = L10n.tr("Localizable", "accountPage.typingIndicator", fallback: "Typing indicator")
    /// Indicate when messages are being typed.
    internal static let typingIndicatorExplanation = L10n.tr("Localizable", "accountPage.typingIndicatorExplanation", fallback: "Indicate when messages are being typed.")
    /// Unblock
    internal static let unblockContact = L10n.tr("Localizable", "accountPage.unblockContact", fallback: "Unblock")
    /// Unlink
    internal static let unlink = L10n.tr("Localizable", "accountPage.unlink", fallback: "Unlink")
    /// Use UPnP
    internal static let upnpEnabled = L10n.tr("Localizable", "accountPage.upnpEnabled", fallback: "Use UPnP")
    /// Use proxy list
    internal static let useProxyList = L10n.tr("Localizable", "accountPage.useProxyList", fallback: "Use proxy list")
    /// Enter desired username
    internal static let usernamePlaceholder = L10n.tr("Localizable", "accountPage.usernamePlaceholder", fallback: "Enter desired username")
    /// Register
    internal static let usernameRegisterAction = L10n.tr("Localizable", "accountPage.usernameRegisterAction", fallback: "Register")
    /// Registering
    internal static let usernameRegistering = L10n.tr("Localizable", "accountPage.usernameRegistering", fallback: "Registering")
    /// Please check the account password.
    internal static let usernameRegistrationFailed = L10n.tr("Localizable", "accountPage.usernameRegistrationFailed", fallback: "Please check the account password.")
    /// Registration failed
    internal static let usernameRegistrationFailedTitle = L10n.tr("Localizable", "accountPage.usernameRegistrationFailedTitle", fallback: "Registration failed")
  }
  internal enum Actions {
    /// Back
    internal static let backAction = L10n.tr("Localizable", "actions.backAction", fallback: "Back")
    /// Delete
    internal static let deleteAction = L10n.tr("Localizable", "actions.deleteAction", fallback: "Delete")
    /// Done
    internal static let doneAction = L10n.tr("Localizable", "actions.doneAction", fallback: "Done")
    /// Go to Settings
    internal static let goToSettings = L10n.tr("Localizable", "actions.goToSettings", fallback: "Go to Settings")
    /// Stop sharing
    internal static let stopLocationSharing = L10n.tr("Localizable", "actions.stopLocationSharing", fallback: "Stop sharing")
  }
  internal enum Alerts {
    /// Account added
    internal static let accountAddedTitle = L10n.tr("Localizable", "alerts.accountAddedTitle", fallback: "Account added")
    /// Unable to find account on the Jami network. Make sure it was exported on Jami from an existing device, and that provided credentials are correct.
    internal static let accountCannotBeFoundMessage = L10n.tr("Localizable", "alerts.accountCannotBeFoundMessage", fallback: "Unable to find account on the Jami network. Make sure it was exported on Jami from an existing device, and that provided credentials are correct.")
    /// Account error
    internal static let accountCannotBeFoundTitle = L10n.tr("Localizable", "alerts.accountCannotBeFoundTitle", fallback: "Account error")
    /// An error occurred while creating the account.
    internal static let accountDefaultErrorMessage = L10n.tr("Localizable", "alerts.accountDefaultErrorMessage", fallback: "An error occurred while creating the account.")
    /// Account error
    internal static let accountDefaultErrorTitle = L10n.tr("Localizable", "alerts.accountDefaultErrorTitle", fallback: "Account error")
    /// Linking account
    internal static let accountLinkedTitle = L10n.tr("Localizable", "alerts.accountLinkedTitle", fallback: "Linking account")
    /// A connectivity error occurred while adding Jami account to the distributed network. Please try again. If the problem persists, contact your system administrator.
    internal static let accountNoNetworkMessage = L10n.tr("Localizable", "alerts.accountNoNetworkMessage", fallback: "A connectivity error occurred while adding Jami account to the distributed network. Please try again. If the problem persists, contact your system administrator.")
    /// Network error
    internal static let accountNoNetworkTitle = L10n.tr("Localizable", "alerts.accountNoNetworkTitle", fallback: "Network error")
    /// Already sharing location with this user
    internal static let alreadylocationSharing = L10n.tr("Localizable", "alerts.alreadylocationSharing", fallback: "Already sharing location with this user")
    /// Do you want to remove this contact? The existing history will be deleted.
    internal static let confimRemoveContact = L10n.tr("Localizable", "alerts.confimRemoveContact", fallback: "Do you want to remove this contact? The existing history will be deleted.")
    /// Do you want to block this contact? The conversation history with this contact will also be deleted permanently.
    internal static let confirmBlockContact = L10n.tr("Localizable", "alerts.confirmBlockContact", fallback: "Do you want to block this contact? The conversation history with this contact will also be deleted permanently.")
    /// Do you want to remove this conversation permanently?
    internal static let confirmDeleteConversation = L10n.tr("Localizable", "alerts.confirmDeleteConversation", fallback: "Do you want to remove this conversation permanently?")
    /// Do you want to delete the conversation with this contact?
    internal static let confirmDeleteConversationFromContact = L10n.tr("Localizable", "alerts.confirmDeleteConversationFromContact", fallback: "Do you want to delete the conversation with this contact?")
    /// Delete conversation
    internal static let confirmDeleteConversationTitle = L10n.tr("Localizable", "alerts.confirmDeleteConversationTitle", fallback: "Delete conversation")
    /// Do you want to leave this conversation?
    internal static let confirmLeaveConversation = L10n.tr("Localizable", "alerts.confirmLeaveConversation", fallback: "Do you want to leave this conversation?")
    /// Do you want to remove this feed permanently? You will no longer be able to post in it.
    internal static let confirmRemoveFeed = L10n.tr("Localizable", "alerts.confirmRemoveFeed", fallback: "Do you want to remove this feed permanently? You will no longer be able to post in it.")
    /// Do you want to remove this conversation? The existing history will be deleted. A new conversation may be started if you do not have other conversations with this contact.
    internal static let confirmRemoveOneToOneConversation = L10n.tr("Localizable", "alerts.confirmRemoveOneToOneConversation", fallback: "Do you want to remove this conversation? The existing history will be deleted. A new conversation may be started if you do not have other conversations with this contact.")
    /// Do you want to unsubscribe from this feed?
    internal static let confirmUnsubscribe = L10n.tr("Localizable", "alerts.confirmUnsubscribe", fallback: "Do you want to unsubscribe from this feed?")
    /// Please close application and try to open it again
    internal static let dbFailedMessage = L10n.tr("Localizable", "alerts.dbFailedMessage", fallback: "Please close application and try to open it again")
    /// An error happened when launching Jami
    internal static let dbFailedTitle = L10n.tr("Localizable", "alerts.dbFailedTitle", fallback: "An error happened when launching Jami")
    /// An error occurred while connecting to the management server. Please try again. If the problem persists, contact your system administrator.
    internal static let errorWrongCredentials = L10n.tr("Localizable", "alerts.errorWrongCredentials", fallback: "An error occurred while connecting to the management server. Please try again. If the problem persists, contact your system administrator.")
    /// Turn on “Location Services” to allow “Jami” to determine device location.
    internal static let locationServiceIsDisabled = L10n.tr("Localizable", "alerts.locationServiceIsDisabled", fallback: "Turn on “Location Services” to allow “Jami” to determine device location.")
    /// Share my location
    internal static let locationSharing = L10n.tr("Localizable", "alerts.locationSharing", fallback: "Share my location")
    /// 10 min
    internal static let locationSharingDuration10min = L10n.tr("Localizable", "alerts.locationSharingDuration10min", fallback: "10 min")
    /// 1 hour
    internal static let locationSharingDuration1hour = L10n.tr("Localizable", "alerts.locationSharingDuration1hour", fallback: "1 hour")
    /// How long should the location sharing be?
    internal static let locationSharingDurationTitle = L10n.tr("Localizable", "alerts.locationSharingDurationTitle", fallback: "How long should the location sharing be?")
    /// Map information
    internal static let mapInformation = L10n.tr("Localizable", "alerts.mapInformation", fallback: "Map information")
    /// Access to photo library not granted
    internal static let noLibraryPermissionsTitle = L10n.tr("Localizable", "alerts.noLibraryPermissionsTitle", fallback: "Access to photo library not granted")
    /// Access to location not granted
    internal static let noLocationPermissionsTitle = L10n.tr("Localizable", "alerts.noLocationPermissionsTitle", fallback: "Access to location not granted")
    /// Media permission not granted
    internal static let noMediaPermissionsTitle = L10n.tr("Localizable", "alerts.noMediaPermissionsTitle", fallback: "Media permission not granted")
    /// © OpenStreetMap contributors
    internal static let openStreetMapCopyright = L10n.tr("Localizable", "alerts.openStreetMapCopyright", fallback: "© OpenStreetMap contributors")
    /// Learn more
    internal static let openStreetMapCopyrightMoreInfo = L10n.tr("Localizable", "alerts.openStreetMapCopyrightMoreInfo", fallback: "Learn more")
    /// Take photo
    internal static let profileTakePhoto = L10n.tr("Localizable", "alerts.profileTakePhoto", fallback: "Take photo")
    /// Upload photo
    internal static let profileUploadPhoto = L10n.tr("Localizable", "alerts.profileUploadPhoto", fallback: "Upload photo")
    /// Record audio message
    internal static let recordAudioMessage = L10n.tr("Localizable", "alerts.recordAudioMessage", fallback: "Record audio message")
    /// Record video message
    internal static let recordVideoMessage = L10n.tr("Localizable", "alerts.recordVideoMessage", fallback: "Record video message")
    /// Send photo
    internal static let sendPhoto = L10n.tr("Localizable", "alerts.sendPhoto", fallback: "Send photo")
    /// Send file
    internal static let uploadFile = L10n.tr("Localizable", "alerts.uploadFile", fallback: "Send file")
    /// Open gallery
    internal static let uploadPhoto = L10n.tr("Localizable", "alerts.uploadPhoto", fallback: "Open gallery")
  }
  internal enum BackupAccount {
    /// Select a name for the archive.
    internal static let archiveName = L10n.tr("Localizable", "backupAccount.archiveName", fallback: "Select a name for the archive.")
    /// Archive name
    internal static let archiveNamePlaceholder = L10n.tr("Localizable", "backupAccount.archiveNamePlaceholder", fallback: "Archive name")
    /// Backup
    internal static let backupButton = L10n.tr("Localizable", "backupAccount.backupButton", fallback: "Backup")
    /// Creating backup
    internal static let creating = L10n.tr("Localizable", "backupAccount.creating", fallback: "Creating backup")
    /// Open backup location
    internal static let documentPickerButton = L10n.tr("Localizable", "backupAccount.documentPickerButton", fallback: "Open backup location")
    /// Access to the selected location was denied.
    internal static let errorAccessDenied = L10n.tr("Localizable", "backupAccount.errorAccessDenied", fallback: "Access to the selected location was denied.")
    /// An error occurred while exporting the account.
    internal static let errorFailed = L10n.tr("Localizable", "backupAccount.errorFailed", fallback: "An error occurred while exporting the account.")
    /// The selected file path is invalid. Please choose a different location.
    internal static let errorWrongLocation = L10n.tr("Localizable", "backupAccount.errorWrongLocation", fallback: "The selected file path is invalid. Please choose a different location.")
    /// This Jami account exists only on this device. The account will be lost if this device is lost or if the application is uninstalled. It is recommended to make a backup of this account.
    internal static let explanation = L10n.tr("Localizable", "backupAccount.explanation", fallback: "This Jami account exists only on this device. The account will be lost if this device is lost or if the application is uninstalled. It is recommended to make a backup of this account.")
    /// Backup created
    internal static let exportSuccess = L10n.tr("Localizable", "backupAccount.exportSuccess", fallback: "Backup created")
    /// Enter the account password.
    internal static let passwordRequest = L10n.tr("Localizable", "backupAccount.passwordRequest", fallback: "Enter the account password.")
    /// Backup account
    internal static let title = L10n.tr("Localizable", "backupAccount.title", fallback: "Backup account")
  }
  internal enum BlockListPage {
    /// No blocked contacts
    internal static let noBlockedContacts = L10n.tr("Localizable", "blockListPage.noBlockedContacts", fallback: "No blocked contacts")
  }
  internal enum Calls {
    /// Accept with audio
    internal static let acceptWithAudio = L10n.tr("Localizable", "calls.acceptWithAudio", fallback: "Accept with audio")
    /// Accept with video
    internal static let acceptWithVideo = L10n.tr("Localizable", "calls.acceptWithVideo", fallback: "Accept with video")
    /// A call is in progress. Do you want to join the call?
    internal static let activeCallInConversation = L10n.tr("Localizable", "calls.activeCallInConversation", fallback: "A call is in progress. Do you want to join the call?")
    /// A call is in progress. Do you want to join the call? You can also join the call later from the conversation.
    internal static let activeCallLabel = L10n.tr("Localizable", "calls.activeCallLabel", fallback: "A call is in progress. Do you want to join the call? You can also join the call later from the conversation.")
    /// Audio output
    internal static let audioOutput = L10n.tr("Localizable", "calls.audioOutput", fallback: "Audio output")
    /// Call finished
    internal static let callFinished = L10n.tr("Localizable", "calls.callFinished", fallback: "Call finished")
    /// Calling
    internal static let calling = L10n.tr("Localizable", "calls.calling", fallback: "Calling")
    /// Calling (%@)
    internal static func callingParticipants(_ p1: Any) -> String {
      return L10n.tr("Localizable", "calls.callingParticipants", String(describing: p1), fallback: "Calling (%@)")
    }
    /// Connecting
    internal static let connecting = L10n.tr("Localizable", "calls.connecting", fallback: "Connecting")
    /// Call with 
    internal static let currentCallWith = L10n.tr("Localizable", "calls.currentCallWith", fallback: "Call with ")
    /// Grid view
    internal static let gridLayout = L10n.tr("Localizable", "calls.gridLayout", fallback: "Grid view")
    /// Headphones
    internal static let headphones = L10n.tr("Localizable", "calls.headphones", fallback: "Headphones")
    /// Hold
    internal static let hold = L10n.tr("Localizable", "calls.hold", fallback: "Hold")
    /// In this call (%@)
    internal static func inThisCall(_ p1: Any) -> String {
      return L10n.tr("Localizable", "calls.inThisCall", String(describing: p1), fallback: "In this call (%@)")
    }
    /// Inviting…
    internal static let inviting = L10n.tr("Localizable", "calls.inviting", fallback: "Inviting…")
    /// Lower hand
    internal static let lowerHand = L10n.tr("Localizable", "calls.lowerHand", fallback: "Lower hand")
    /// Maximize
    internal static let maximize = L10n.tr("Localizable", "calls.maximize", fallback: "Maximize")
    /// Minimize
    internal static let minimize = L10n.tr("Localizable", "calls.minimize", fallback: "Minimize")
    /// More options
    internal static let moreOptions = L10n.tr("Localizable", "calls.moreOptions", fallback: "More options")
    /// Mute microphone
    internal static let muteAudio = L10n.tr("Localizable", "calls.muteAudio", fallback: "Mute microphone")
    /// Options for %@
    internal static func participantOptions(_ p1: Any) -> String {
      return L10n.tr("Localizable", "calls.participantOptions", String(describing: p1), fallback: "Options for %@")
    }
    /// %@ in call
    internal static func participantsInCall(_ p1: Any) -> String {
      return L10n.tr("Localizable", "calls.participantsInCall", String(describing: p1), fallback: "%@ in call")
    }
    /// Recording
    internal static let peerRecording = L10n.tr("Localizable", "calls.peerRecording", fallback: "Recording")
    /// Raise hand
    internal static let raiseHand = L10n.tr("Localizable", "calls.raiseHand", fallback: "Raise hand")
    /// Unset moderator
    internal static let removeModerator = L10n.tr("Localizable", "calls.removeModerator", fallback: "Unset moderator")
    /// Return to call
    internal static let returnToCall = L10n.tr("Localizable", "calls.returnToCall", fallback: "Return to call")
    /// Calling
    internal static let ringing = L10n.tr("Localizable", "calls.ringing", fallback: "Calling")
    /// Set moderator
    internal static let setModerator = L10n.tr("Localizable", "calls.setModerator", fallback: "Set moderator")
    /// Show full video
    internal static let showFullVideo = L10n.tr("Localizable", "calls.showFullVideo", fallback: "Show full video")
    /// Speaker
    internal static let speaker = L10n.tr("Localizable", "calls.speaker", fallback: "Speaker")
    /// Start Picture in Picture
    internal static let startPictureInPicture = L10n.tr("Localizable", "calls.startPictureInPicture", fallback: "Start Picture in Picture")
    /// Stop calling %@
    internal static func stopCalling(_ p1: Any) -> String {
      return L10n.tr("Localizable", "calls.stopCalling", String(describing: p1), fallback: "Stop calling %@")
    }
    /// Unmute microphone
    internal static let unmuteAudio = L10n.tr("Localizable", "calls.unmuteAudio", fallback: "Unmute microphone")
  }
  internal enum Collab {
    /// Center
    internal static let alignCenter = L10n.tr("Localizable", "collab.alignCenter", fallback: "Center")
    /// Justify
    internal static let alignJustify = L10n.tr("Localizable", "collab.alignJustify", fallback: "Justify")
    /// Align left
    internal static let alignLeft = L10n.tr("Localizable", "collab.alignLeft", fallback: "Align left")
    /// Paragraph alignment
    internal static let alignment = L10n.tr("Localizable", "collab.alignment", fallback: "Paragraph alignment")
    /// Align right
    internal static let alignRight = L10n.tr("Localizable", "collab.alignRight", fallback: "Align right")
    /// Bold
    internal static let bold = L10n.tr("Localizable", "collab.bold", fallback: "Bold")
    /// Bulleted list
    internal static let bulletList = L10n.tr("Localizable", "collab.bulletList", fallback: "Bulleted list")
    /// Clear formatting
    internal static let clearFormat = L10n.tr("Localizable", "collab.clearFormat", fallback: "Clear formatting")
    /// Create
    internal static let create = L10n.tr("Localizable", "collab.create", fallback: "Create")
    /// Created by %@
    internal static func createdBy(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.createdBy", String(describing: p1), fallback: "Created by %@")
    }
    /// Created by %@, not downloaded
    internal static func createdByNotDownloaded(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.createdByNotDownloaded", String(describing: p1), fallback: "Created by %@, not downloaded")
    }
    /// This document could not be created.
    internal static let createError = L10n.tr("Localizable", "collab.createError", fallback: "This document could not be created.")
    /// Default font
    internal static let defaultFont = L10n.tr("Localizable", "collab.defaultFont", fallback: "Default font")
    /// Default size
    internal static let defaultSize = L10n.tr("Localizable", "collab.defaultSize", fallback: "Default size")
    /// Document name
    internal static let documentNameHint = L10n.tr("Localizable", "collab.documentNameHint", fallback: "Document name")
    /// Document removed
    internal static let documentRemoved = L10n.tr("Localizable", "collab.documentRemoved", fallback: "Document removed")
    /// Document removed from this device
    internal static let documentRemovedLocally = L10n.tr("Localizable", "collab.documentRemovedLocally", fallback: "Document removed from this device")
    /// "%@" is no longer on this device. Opening it again downloads it back.
    internal static func documentRemovedLocallyMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.documentRemovedLocallyMessage", String(describing: p1), fallback: "\"%@\" is no longer on this device. Opening it again downloads it back.")
    }
    /// "%@" was removed by its author.
    internal static func documentRemovedMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.documentRemovedMessage", String(describing: p1), fallback: "\"%@\" was removed by its author.")
    }
    /// Documents
    internal static let documents = L10n.tr("Localizable", "collab.documents", fallback: "Documents")
    /// New document: %@
    internal static func documentShared(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.documentShared", String(describing: p1), fallback: "New document: %@")
    }
    /// Download and open
    internal static let downloadAndOpen = L10n.tr("Localizable", "collab.downloadAndOpen", fallback: "Download and open")
    /// Editable document
    internal static let editableDocument = L10n.tr("Localizable", "collab.editableDocument", fallback: "Editable document")
    /// Only you are editing
    internal static let editingAlone = L10n.tr("Localizable", "collab.editingAlone", fallback: "Only you are editing")
    /// 1 other person is editing
    internal static let editingOneOther = L10n.tr("Localizable", "collab.editingOneOther", fallback: "1 other person is editing")
    /// %d other people are editing
    internal static func editingOthers(_ p1: Int) -> String {
      return L10n.tr("Localizable", "collab.editingOthers", p1, fallback: "%d other people are editing")
    }
    /// Export a local copy
    internal static let export = L10n.tr("Localizable", "collab.export", fallback: "Export a local copy")
    /// Export anyway
    internal static let exportAnyway = L10n.tr("Localizable", "collab.exportAnyway", fallback: "Export anyway")
    /// This document could not be exported.
    internal static let exportError = L10n.tr("Localizable", "collab.exportError", fallback: "This document could not be exported.")
    /// Export to HTML
    internal static let exportHtml = L10n.tr("Localizable", "collab.exportHtml", fallback: "Export to HTML")
    /// Export to Markdown
    internal static let exportMarkdown = L10n.tr("Localizable", "collab.exportMarkdown", fallback: "Export to Markdown")
    /// %d picture(s) in this document have not arrived yet, and will be left out of the exported file.
    internal static func exportMissingImages(_ p1: Int) -> String {
      return L10n.tr("Localizable", "collab.exportMissingImages", p1, fallback: "%d picture(s) in this document have not arrived yet, and will be left out of the exported file.")
    }
    /// Export to PDF
    internal static let exportPdf = L10n.tr("Localizable", "collab.exportPdf", fallback: "Export to PDF")
    /// Export to plain text
    internal static let exportText = L10n.tr("Localizable", "collab.exportText", fallback: "Export to plain text")
    /// Font
    internal static let font = L10n.tr("Localizable", "collab.font", fallback: "Font")
    /// Size
    internal static let fontSize = L10n.tr("Localizable", "collab.fontSize", fallback: "Size")
    /// Heading %d
    internal static func heading(_ p1: Int) -> String {
      return L10n.tr("Localizable", "collab.heading", p1, fallback: "Heading %d")
    }
    /// Version history
    internal static let history = L10n.tr("Localizable", "collab.history", fallback: "Version history")
    /// This image could not be added.
    internal static let imageError = L10n.tr("Localizable", "collab.imageError", fallback: "This image could not be added.")
    /// This image is too large to be added to a document.
    internal static let imageTooLarge = L10n.tr("Localizable", "collab.imageTooLarge", fallback: "This image is too large to be added to a document.")
    /// Insert image
    internal static let insertImage = L10n.tr("Localizable", "collab.insertImage", fallback: "Insert image")
    /// Italic
    internal static let italic = L10n.tr("Localizable", "collab.italic", fallback: "Italic")
    /// Add
    internal static let linkAdd = L10n.tr("Localizable", "collab.linkAdd", fallback: "Add")
    /// Address
    internal static let linkHint = L10n.tr("Localizable", "collab.linkHint", fallback: "Address")
    /// Remove
    internal static let linkRemove = L10n.tr("Localizable", "collab.linkRemove", fallback: "Remove")
    /// Link
    internal static let linkTitle = L10n.tr("Localizable", "collab.linkTitle", fallback: "Link")
    /// Document actions
    internal static let menu = L10n.tr("Localizable", "collab.menu", fallback: "Document actions")
    /// New document
    internal static let newDocument = L10n.tr("Localizable", "collab.newDocument", fallback: "New document")
    /// No document has been written in this conversation yet.
    internal static let noDocuments = L10n.tr("Localizable", "collab.noDocuments", fallback: "No document has been written in this conversation yet.")
    /// This document has no saved version yet.
    internal static let noHistory = L10n.tr("Localizable", "collab.noHistory", fallback: "This document has no saved version yet.")
    /// Normal text
    internal static let normalText = L10n.tr("Localizable", "collab.normalText", fallback: "Normal text")
    /// Not downloaded
    internal static let notDownloaded = L10n.tr("Localizable", "collab.notDownloaded", fallback: "Not downloaded")
    /// Open
    internal static let `open` = L10n.tr("Localizable", "collab.open", fallback: "Open")
    /// This document could not be opened.
    internal static let openError = L10n.tr("Localizable", "collab.openError", fallback: "This document could not be opened.")
    /// Numbered list
    internal static let orderedList = L10n.tr("Localizable", "collab.orderedList", fallback: "Numbered list")
    /// Style
    internal static let paragraphStyle = L10n.tr("Localizable", "collab.paragraphStyle", fallback: "Style")
    /// Redo
    internal static let redo = L10n.tr("Localizable", "collab.redo", fallback: "Redo")
    /// Remove
    internal static let remove = L10n.tr("Localizable", "collab.remove", fallback: "Remove")
    /// This document could not be removed.
    internal static let removeError = L10n.tr("Localizable", "collab.removeError", fallback: "This document could not be removed.")
    /// Remove
    internal static let removeEverywhereAction = L10n.tr("Localizable", "collab.removeEverywhereAction", fallback: "Remove")
    /// Remove for everyone
    internal static let removeEverywhereMenu = L10n.tr("Localizable", "collab.removeEverywhereMenu", fallback: "Remove for everyone")
    /// Offload
    internal static let removeLocallyAction = L10n.tr("Localizable", "collab.removeLocallyAction", fallback: "Offload")
    /// This document could not be removed from this device.
    internal static let removeLocallyError = L10n.tr("Localizable", "collab.removeLocallyError", fallback: "This document could not be removed from this device.")
    /// Remove from this device
    internal static let removeLocallyMenu = L10n.tr("Localizable", "collab.removeLocallyMenu", fallback: "Remove from this device")
    /// "%@" will be removed from this device only. The other members keep it, and opening it again downloads it back.
    internal static func removeLocallyMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.removeLocallyMessage", String(describing: p1), fallback: "\"%@\" will be removed from this device only. The other members keep it, and opening it again downloads it back.")
    }
    /// Remove from this device
    internal static let removeLocallyTitle = L10n.tr("Localizable", "collab.removeLocallyTitle", fallback: "Remove from this device")
    /// "%@" will be removed for every member of this conversation. This cannot be undone.
    internal static func removeMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.removeMessage", String(describing: p1), fallback: "\"%@\" will be removed for every member of this conversation. This cannot be undone.")
    }
    /// Remove document
    internal static let removeTitle = L10n.tr("Localizable", "collab.removeTitle", fallback: "Remove document")
    /// Rename
    internal static let rename = L10n.tr("Localizable", "collab.rename", fallback: "Rename")
    /// Your changes could not be sent.
    internal static let sendError = L10n.tr("Localizable", "collab.sendError", fallback: "Your changes could not be sent.")
    /// Strikethrough
    internal static let strikethrough = L10n.tr("Localizable", "collab.strikethrough", fallback: "Strikethrough")
    /// Text format
    internal static let textFormat = L10n.tr("Localizable", "collab.textFormat", fallback: "Text format")
    /// Unavailable font
    internal static let unavailableFont = L10n.tr("Localizable", "collab.unavailableFont", fallback: "Unavailable font")
    /// Underline
    internal static let underline = L10n.tr("Localizable", "collab.underline", fallback: "Underline")
    /// Undo
    internal static let undo = L10n.tr("Localizable", "collab.undo", fallback: "Undo")
    /// Untitled document
    internal static let untitled = L10n.tr("Localizable", "collab.untitled", fallback: "Untitled document")
    /// %1$@ — %2$@
    internal static func versionBy(_ p1: Any, _ p2: Any) -> String {
      return L10n.tr("Localizable", "collab.versionBy", String(describing: p1), String(describing: p2), fallback: "%1$@ — %2$@")
    }
    /// %1$@ — %2$@, %3$d change(s)
    internal static func versionDeltas(_ p1: Any, _ p2: Any, _ p3: Int) -> String {
      return L10n.tr("Localizable", "collab.versionDeltas", String(describing: p1), String(describing: p2), p3, fallback: "%1$@ — %2$@, %3$d change(s)")
    }
    /// Back to the current version
    internal static let versionLeave = L10n.tr("Localizable", "collab.versionLeave", fallback: "Back to the current version")
    /// Restore
    internal static let versionRestore = L10n.tr("Localizable", "collab.versionRestore", fallback: "Restore")
    /// The document was restored to this version.
    internal static let versionRestored = L10n.tr("Localizable", "collab.versionRestored", fallback: "The document was restored to this version.")
    /// This version could not be restored.
    internal static let versionRestoreError = L10n.tr("Localizable", "collab.versionRestoreError", fallback: "This version could not be restored.")
    /// Version of %@
    internal static func versionShown(_ p1: Any) -> String {
      return L10n.tr("Localizable", "collab.versionShown", String(describing: p1), fallback: "Version of %@")
    }
    /// This version is the document you already have.
    internal static let versionUnchanged = L10n.tr("Localizable", "collab.versionUnchanged", fallback: "This version is the document you already have.")
  }
  internal enum ContactPage {
    /// Leave conversation
    internal static let leaveConversation = L10n.tr("Localizable", "contactPage.leaveConversation", fallback: "Leave conversation")
    /// Send
    internal static let send = L10n.tr("Localizable", "contactPage.send", fallback: "Send")
    /// Start audio call
    internal static let startAudioCall = L10n.tr("Localizable", "contactPage.startAudioCall", fallback: "Start audio call")
    /// Start video call
    internal static let startVideoCall = L10n.tr("Localizable", "contactPage.startVideoCall", fallback: "Start video call")
  }
  internal enum ContactPicker {
    /// Calls
    internal static let calls = L10n.tr("Localizable", "contactPicker.calls", fallback: "Calls")
    /// Contacts
    internal static let contacts = L10n.tr("Localizable", "contactPicker.contacts", fallback: "Contacts")
  }
  internal enum Conversation {
    /// Add to Contacts
    internal static let addToContactsButton = L10n.tr("Localizable", "conversation.addToContactsButton", fallback: "Add to Contacts")
    /// Add to contacts?
    internal static let addToContactsLabel = L10n.tr("Localizable", "conversation.addToContactsLabel", fallback: "Add to contacts?")
    /// Contact blocked
    internal static let contactBlocked = L10n.tr("Localizable", "conversation.contactBlocked", fallback: "Contact blocked")
    /// %@ deleted a message
    internal static func deletedMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "conversation.deletedMessage", String(describing: p1), fallback: "%@ deleted a message")
    }
    /// +%d
    internal static func draftAttachmentsMore(_ p1: Int) -> String {
      return L10n.tr("Localizable", "conversation.draftAttachmentsMore", p1, fallback: "+%d")
    }
    /// Attachments
    internal static let draftAttachmentsTitle = L10n.tr("Localizable", "conversation.draftAttachmentsTitle", fallback: "Attachments")
    /// Edited
    internal static let edited = L10n.tr("Localizable", "conversation.edited", fallback: "Edited")
    /// Edit history
    internal static let editHistory = L10n.tr("Localizable", "conversation.editHistory", fallback: "Edit history")
    /// Current
    internal static let editHistoryCurrent = L10n.tr("Localizable", "conversation.editHistoryCurrent", fallback: "Current")
    /// Edit %d
    internal static func editHistoryEdit(_ p1: Int) -> String {
      return L10n.tr("Localizable", "conversation.editHistoryEdit", p1, fallback: "Edit %d")
    }
    /// Original
    internal static let editHistoryOriginal = L10n.tr("Localizable", "conversation.editHistoryOriginal", fallback: "Original")
    /// Could not save image
    internal static let errorSavingImage = L10n.tr("Localizable", "conversation.errorSavingImage", fallback: "Could not save image")
    /// An error occurred while saving the image to the photo library.
    internal static let errorSavingImageMessage = L10n.tr("Localizable", "conversation.errorSavingImageMessage", fallback: "An error occurred while saving the image to the photo library.")
    /// Saved
    internal static let imageSaved = L10n.tr("Localizable", "conversation.imageSaved", fallback: "Saved")
    /// sent you a conversation invitation.
    internal static let incomingRequest = L10n.tr("Localizable", "conversation.incomingRequest", fallback: "sent you a conversation invitation.")
    /// In reply to
    internal static let inReplyTo = L10n.tr("Localizable", "conversation.inReplyTo", fallback: "In reply to")
    /// (deleted message)
    internal static let lastMessageDeleted = L10n.tr("Localizable", "conversation.lastMessageDeleted", fallback: "(deleted message)")
    /// Write to
    internal static let messagePlaceholder = L10n.tr("Localizable", "conversation.messagePlaceholder", fallback: "Write to")
    /// %@ is not in the contact list
    internal static func notContactLabel(_ p1: Any) -> String {
      return L10n.tr("Localizable", "conversation.notContactLabel", String(describing: p1), fallback: "%@ is not in the contact list")
    }
    /// Jami needs access to your photo library to save images. You can enable this in Settings.
    internal static let photoAccessRequiredMessage = L10n.tr("Localizable", "conversation.photoAccessRequiredMessage", fallback: "Jami needs access to your photo library to save images. You can enable this in Settings.")
    /// %@ sent you a conversation invitation.
    internal static func receivedRequest(_ p1: Any) -> String {
      return L10n.tr("Localizable", "conversation.receivedRequest", String(describing: p1), fallback: "%@ sent you a conversation invitation.")
    }
    /// Audio
    internal static let replyQuoteAudio = L10n.tr("Localizable", "conversation.replyQuoteAudio", fallback: "Audio")
    /// Photo
    internal static let replyQuotePhoto = L10n.tr("Localizable", "conversation.replyQuotePhoto", fallback: "Photo")
    /// Message not loaded
    internal static let replyQuoteUnavailable = L10n.tr("Localizable", "conversation.replyQuoteUnavailable", fallback: "Message not loaded")
    /// Hello,
    /// Do you want to join the conversation?
    internal static let requestMessage = L10n.tr("Localizable", "conversation.requestMessage", fallback: "Hello,\nDo you want to join the conversation?")
    /// Send Invitation
    internal static let sendInvitationButton = L10n.tr("Localizable", "conversation.sendInvitationButton", fallback: "Send Invitation")
    /// Send them an invitation to be able converse.
    internal static let sendRequest = L10n.tr("Localizable", "conversation.sendRequest", fallback: "Send them an invitation to be able converse.")
    /// Send conversation invitation
    internal static let sendRequestTitle = L10n.tr("Localizable", "conversation.sendRequestTitle", fallback: "Send conversation invitation")
    /// Waiting for %@ to connect to synchronize the conversation…
    internal static func synchronizationMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "conversation.synchronizationMessage", String(describing: p1), fallback: "Waiting for %@ to connect to synchronize the conversation…")
    }
    /// You have accepted the conversation invitation.
    internal static let synchronizationTitle = L10n.tr("Localizable", "conversation.synchronizationTitle", fallback: "You have accepted the conversation invitation.")
    /// Syncing conversation
    internal static let syncingTitle = L10n.tr("Localizable", "conversation.syncingTitle", fallback: "Syncing conversation")
    /// 1 reply
    internal static let threadOneReply = L10n.tr("Localizable", "conversation.threadOneReply", fallback: "1 reply")
    /// Opens the thread
    internal static let threadOpenHint = L10n.tr("Localizable", "conversation.threadOpenHint", fallback: "Opens the thread")
    /// %d replies
    internal static func threadReplies(_ p1: Int) -> String {
      return L10n.tr("Localizable", "conversation.threadReplies", p1, fallback: "%d replies")
    }
    /// Reply in thread
    internal static let threadReplyPlaceholder = L10n.tr("Localizable", "conversation.threadReplyPlaceholder", fallback: "Reply in thread")
    /// Thread
    internal static let threadTitle = L10n.tr("Localizable", "conversation.threadTitle", fallback: "Thread")
    /// %@ is typing
    internal static func typingIndicatorOneUser(_ p1: Any) -> String {
      return L10n.tr("Localizable", "conversation.typingIndicatorOneUser", String(describing: p1), fallback: "%@ is typing")
    }
    /// %1@, %2@ and %3@ others are typing
    internal static func typingIndicatorOthersUsers(_ p1: Any, _ p2: Any, _ p3: Any) -> String {
      return L10n.tr("Localizable", "conversation.typingIndicatorOthersUsers", String(describing: p1), String(describing: p2), String(describing: p3), fallback: "%1@, %2@ and %3@ others are typing")
    }
    /// %1@, %2@ and %3@ other are typing
    internal static func typingIndicatorOtherUsers(_ p1: Any, _ p2: Any, _ p3: Any) -> String {
      return L10n.tr("Localizable", "conversation.typingIndicatorOtherUsers", String(describing: p1), String(describing: p2), String(describing: p3), fallback: "%1@, %2@ and %3@ other are typing")
    }
    /// %1@ and %2@ are typing
    internal static func typingIndicatorTwoUsers(_ p1: Any, _ p2: Any) -> String {
      return L10n.tr("Localizable", "conversation.typingIndicatorTwoUsers", String(describing: p1), String(describing: p2), fallback: "%1@ and %2@ are typing")
    }
    /// Voice messages are unavailable during a call
    internal static let voiceMessageUnavailableInCall = L10n.tr("Localizable", "conversation.voiceMessageUnavailableInCall", fallback: "Voice messages are unavailable during a call")
    /// You
    internal static let yourself = L10n.tr("Localizable", "conversation.yourself", fallback: "You")
  }
  internal enum CreateAccount {
    /// Join Jami
    internal static let createAccountFormTitle = L10n.tr("Localizable", "createAccount.createAccountFormTitle", fallback: "Join Jami")
    /// Creating account
    internal static let creatingAccount = L10n.tr("Localizable", "createAccount.creatingAccount", fallback: "Creating account")
    /// Customize
    internal static let customize = L10n.tr("Localizable", "createAccount.customize", fallback: "Customize")
    /// Password protect
    internal static let encrypt = L10n.tr("Localizable", "createAccount.encrypt", fallback: "Password protect")
    /// A Jami account is created and stored locally only on this device as an archive containing its account keys. Access to the archive can optionally be protected with a password.
    internal static let encryptExplanation = L10n.tr("Localizable", "createAccount.encryptExplanation", fallback: "A Jami account is created and stored locally only on this device as an archive containing its account keys. Access to the archive can optionally be protected with a password.")
    /// Password protection enabled
    internal static let encryptionEnabled = L10n.tr("Localizable", "createAccount.encryptionEnabled", fallback: "Password protection enabled")
    /// Password protect account
    internal static let encryptTitle = L10n.tr("Localizable", "createAccount.encryptTitle", fallback: "Password protect account")
    /// Invalid username. Please enter the correct username.
    internal static let invalidUsername = L10n.tr("Localizable", "createAccount.invalidUsername", fallback: "Invalid username. Please enter the correct username.")
    /// Checking username availability…
    internal static let lookingForUsernameAvailability = L10n.tr("Localizable", "createAccount.lookingForUsernameAvailability", fallback: "Checking username availability…")
    /// You can choose a username to help others more easily find and reach you on Jami.
    internal static let nameExplanation = L10n.tr("Localizable", "createAccount.nameExplanation", fallback: "You can choose a username to help others more easily find and reach you on Jami.")
    /// New account
    internal static let newAccount = L10n.tr("Localizable", "createAccount.newAccount", fallback: "New account")
    /// Configure existing SIP account
    internal static let sipConfigure = L10n.tr("Localizable", "createAccount.sipConfigure", fallback: "Configure existing SIP account")
    /// Username registration is in progress. Please wait…
    internal static let timeoutMessage = L10n.tr("Localizable", "createAccount.timeoutMessage", fallback: "Username registration is in progress. Please wait…")
    /// Account Created
    internal static let timeoutTitle = L10n.tr("Localizable", "createAccount.timeoutTitle", fallback: "Account Created")
    /// Username already taken
    internal static let usernameAlreadyTaken = L10n.tr("Localizable", "createAccount.usernameAlreadyTaken", fallback: "Username already taken")
    /// Account was created but username was not registered
    internal static let usernameNotRegisteredMessage = L10n.tr("Localizable", "createAccount.UsernameNotRegisteredMessage", fallback: "Account was created but username was not registered")
    /// Network error
    internal static let usernameNotRegisteredTitle = L10n.tr("Localizable", "createAccount.UsernameNotRegisteredTitle", fallback: "Network error")
    /// The username is available.
    internal static let usernameValid = L10n.tr("Localizable", "createAccount.usernameValid", fallback: "The username is available.")
  }
  internal enum CreateProfile {
    /// Create profile picture
    internal static let createProfilePicture = L10n.tr("Localizable", "createProfile.createProfilePicture", fallback: "Create profile picture")
    /// Enter a display name
    internal static let enterNameLabel = L10n.tr("Localizable", "createProfile.enterNameLabel", fallback: "Enter a display name")
    /// Enter name
    internal static let enterNamePlaceholder = L10n.tr("Localizable", "createProfile.enterNamePlaceholder", fallback: "Enter name")
    /// Next
    internal static let profileCreated = L10n.tr("Localizable", "createProfile.profileCreated", fallback: "Next")
    /// Skip
    internal static let skipCreateProfile = L10n.tr("Localizable", "createProfile.skipCreateProfile", fallback: "Skip")
    /// Your profile is only shared with your contacts. The profile can be changed at any time.
    internal static let subtitle = L10n.tr("Localizable", "createProfile.subtitle", fallback: "Your profile is only shared with your contacts. The profile can be changed at any time.")
    /// Personalize your profile
    internal static let title = L10n.tr("Localizable", "createProfile.title", fallback: "Personalize your profile")
  }
  internal enum DataTransfer {
    /// Accept
    internal static let readableStatusAccept = L10n.tr("Localizable", "dataTransfer.readableStatusAccept", fallback: "Accept")
    /// Pending…
    internal static let readableStatusAwaiting = L10n.tr("Localizable", "dataTransfer.readableStatusAwaiting", fallback: "Pending…")
    /// Canceled
    internal static let readableStatusCanceled = L10n.tr("Localizable", "dataTransfer.readableStatusCanceled", fallback: "Canceled")
    /// Initializing…
    internal static let readableStatusCreated = L10n.tr("Localizable", "dataTransfer.readableStatusCreated", fallback: "Initializing…")
    /// Decline
    internal static let readableStatusDecline = L10n.tr("Localizable", "dataTransfer.readableStatusDecline", fallback: "Decline")
    /// Error
    internal static let readableStatusError = L10n.tr("Localizable", "dataTransfer.readableStatusError", fallback: "Error")
    /// Transferring
    internal static let readableStatusOngoing = L10n.tr("Localizable", "dataTransfer.readableStatusOngoing", fallback: "Transferring")
    /// Complete
    internal static let readableStatusSuccess = L10n.tr("Localizable", "dataTransfer.readableStatusSuccess", fallback: "Complete")
    /// Recording video while multitasking with multiple apps may result in lower quality videos. For best results, record when not multitasking
    internal static let recordInBackgroundWarning = L10n.tr("Localizable", "dataTransfer.recordInBackgroundWarning", fallback: "Recording video while multitasking with multiple apps may result in lower quality videos. For best results, record when not multitasking")
    /// Retake
    internal static let retake = L10n.tr("Localizable", "dataTransfer.retake", fallback: "Retake")
    /// An error occurred while sending.
    internal static let sendingFailed = L10n.tr("Localizable", "dataTransfer.sendingFailed", fallback: "An error occurred while sending.")
    /// Send
    internal static let sendMessage = L10n.tr("Localizable", "dataTransfer.sendMessage", fallback: "Send")
  }
  internal enum Feed {
    /// Comment
    internal static let comment = L10n.tr("Localizable", "feed.comment", fallback: "Comment")
    /// %d comments
    internal static func comments(_ p1: Int) -> String {
      return L10n.tr("Localizable", "feed.comments", p1, fallback: "%d comments")
    }
    /// There are no posts in this feed yet.
    internal static let noPosts = L10n.tr("Localizable", "feed.noPosts", fallback: "There are no posts in this feed yet.")
    /// There are no posts in this feed yet. Write your first post below.
    internal static let noPostsWriteFirst = L10n.tr("Localizable", "feed.noPostsWriteFirst", fallback: "There are no posts in this feed yet. Write your first post below.")
    /// 1 comment
    internal static let oneComment = L10n.tr("Localizable", "feed.oneComment", fallback: "1 comment")
    /// Post
    internal static let postTitle = L10n.tr("Localizable", "feed.postTitle", fallback: "Post")
    /// React
    internal static let react = L10n.tr("Localizable", "feed.react", fallback: "React")
    /// Replying to %@
    internal static func replyingTo(_ p1: Any) -> String {
      return L10n.tr("Localizable", "feed.replyingTo", String(describing: p1), fallback: "Replying to %@")
    }
    /// Posts from %@ will appear when synchronization completes.
    internal static func syncingMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "feed.syncingMessage", String(describing: p1), fallback: "Posts from %@ will appear when synchronization completes.")
    }
    /// Syncing feed
    internal static let syncingTitle = L10n.tr("Localizable", "feed.syncingTitle", fallback: "Syncing feed")
    /// Write a comment
    internal static let writeComment = L10n.tr("Localizable", "feed.writeComment", fallback: "Write a comment")
    /// Write a post
    internal static let writePost = L10n.tr("Localizable", "feed.writePost", fallback: "Write a post")
  }
  internal enum FeedCreation {
    /// All my contacts
    internal static let audienceAllContacts = L10n.tr("Localizable", "feedCreation.audienceAllContacts", fallback: "All my contacts")
    /// Includes contacts you add later.
    internal static let audienceAllContactsDetail = L10n.tr("Localizable", "feedCreation.audienceAllContactsDetail", fallback: "Includes contacts you add later.")
    /// Nobody joins until they choose to subscribe.
    internal static let audienceFooter = L10n.tr("Localizable", "feedCreation.audienceFooter", fallback: "Nobody joins until they choose to subscribe.")
    /// Who gets an invitation
    internal static let audienceHeader = L10n.tr("Localizable", "feedCreation.audienceHeader", fallback: "Who gets an invitation")
    /// Only people I share with
    internal static let audienceSharedOnly = L10n.tr("Localizable", "feedCreation.audienceSharedOnly", fallback: "Only people I share with")
    /// Start quietly and share the feed yourself.
    internal static let audienceSharedOnlyDetail = L10n.tr("Localizable", "feedCreation.audienceSharedOnlyDetail", fallback: "Start quietly and share the feed yourself.")
    /// The feed could not be created. Please try again.
    internal static let error = L10n.tr("Localizable", "feedCreation.error", fallback: "The feed could not be created. Please try again.")
    /// Only you can post in a feed. Followers can reply and react.
    internal static let explanation = L10n.tr("Localizable", "feedCreation.explanation", fallback: "Only you can post in a feed. Followers can reply and react.")
    /// Feed name
    internal static let namePlaceholder = L10n.tr("Localizable", "feedCreation.namePlaceholder", fallback: "Feed name")
    /// New feed
    internal static let title = L10n.tr("Localizable", "feedCreation.title", fallback: "New feed")
  }
  internal enum GeneralSettings {
    /// Maximum automatic download size
    internal static let acceptTransferLimit = L10n.tr("Localizable", "generalSettings.acceptTransferLimit", fallback: "Maximum automatic download size")
    /// (MB, 0 = unlimited)
    internal static let acceptTransferLimitDescription = L10n.tr("Localizable", "generalSettings.acceptTransferLimitDescription", fallback: "(MB, 0 = unlimited)")
    /// Automatically accept incoming files
    internal static let automaticAcceptIncomingFiles = L10n.tr("Localizable", "generalSettings.automaticAcceptIncomingFiles", fallback: "Automatically accept incoming files")
    /// Donation campaign
    internal static let donationCampaign = L10n.tr("Localizable", "generalSettings.donationCampaign", fallback: "Donation campaign")
    /// Enable donation campaign
    internal static let enableDonationCampaign = L10n.tr("Localizable", "generalSettings.enableDonationCampaign", fallback: "Enable donation campaign")
    /// File transfer
    internal static let fileTransfer = L10n.tr("Localizable", "generalSettings.fileTransfer", fallback: "File transfer")
    /// Limit the duration of location sharing
    internal static let limitLocationSharingDuration = L10n.tr("Localizable", "generalSettings.limitLocationSharingDuration", fallback: "Limit the duration of location sharing")
    /// Location sharing
    internal static let locationSharing = L10n.tr("Localizable", "generalSettings.locationSharing", fallback: "Location sharing")
    /// Position share duration
    internal static let locationSharingDuration = L10n.tr("Localizable", "generalSettings.locationSharingDuration", fallback: "Position share duration")
    /// Enable video acceleration
    internal static let videoAcceleration = L10n.tr("Localizable", "generalSettings.videoAcceleration", fallback: "Enable video acceleration")
    /// Resolution
    internal static let videoResolution = L10n.tr("Localizable", "generalSettings.videoResolution", fallback: "Resolution")
    /// 1080p Full HD
    internal static let videoResolution1080p = L10n.tr("Localizable", "generalSettings.videoResolution1080p", fallback: "1080p Full HD")
    /// 720p HD
    internal static let videoResolution720p = L10n.tr("Localizable", "generalSettings.videoResolution720p", fallback: "720p HD")
    /// %@ (default)
    internal static func videoResolutionDefault(_ p1: Any) -> String {
      return L10n.tr("Localizable", "generalSettings.videoResolutionDefault", String(describing: p1), fallback: "%@ (default)")
    }
    /// Higher resolutions use more data and battery. Calls lower the resolution automatically on slow connections.
    internal static let videoResolutionExplanation = L10n.tr("Localizable", "generalSettings.videoResolutionExplanation", fallback: "Higher resolutions use more data and battery. Calls lower the resolution automatically on slow connections.")
    /// %1$d by %2$d
    internal static func videoResolutionSize(_ p1: Int, _ p2: Int) -> String {
      return L10n.tr("Localizable", "generalSettings.videoResolutionSize", p1, p2, fallback: "%1$d by %2$d")
    }
    /// Video settings
    internal static let videoSettings = L10n.tr("Localizable", "generalSettings.videoSettings", fallback: "Video settings")
  }
  internal enum GeneratedMessage {
    /// Invitation received
    internal static let contactAdded = L10n.tr("Localizable", "generatedMessage.contactAdded", fallback: "Invitation received")
    /// %@ was blocked from the conversation.
    internal static func contactBlocked(_ p1: Any) -> String {
      return L10n.tr("Localizable", "generatedMessage.contactBlocked", String(describing: p1), fallback: "%@ was blocked from the conversation.")
    }
    /// %@ has left the conversation.
    internal static func contactLeftConversation(_ p1: Any) -> String {
      return L10n.tr("Localizable", "generatedMessage.contactLeftConversation", String(describing: p1), fallback: "%@ has left the conversation.")
    }
    /// %@ was unblocked from the conversation.
    internal static func contactUnblocked(_ p1: Any) -> String {
      return L10n.tr("Localizable", "generatedMessage.contactUnblocked", String(describing: p1), fallback: "%@ was unblocked from the conversation.")
    }
    /// %@ has joined the conversation.
    internal static func invitationAccepted(_ p1: Any) -> String {
      return L10n.tr("Localizable", "generatedMessage.invitationAccepted", String(describing: p1), fallback: "%@ has joined the conversation.")
    }
    /// %@ was invited to join the conversation.
    internal static func invitationReceived(_ p1: Any) -> String {
      return L10n.tr("Localizable", "generatedMessage.invitationReceived", String(describing: p1), fallback: "%@ was invited to join the conversation.")
    }
    /// Live location sharing
    internal static let liveLocationSharing = L10n.tr("Localizable", "generatedMessage.liveLocationSharing", fallback: "Live location sharing")
    /// Missed incoming call
    internal static let missedIncomingCall = L10n.tr("Localizable", "generatedMessage.missedIncomingCall", fallback: "Missed incoming call")
    /// Missed outgoing call
    internal static let missedOutgoingCall = L10n.tr("Localizable", "generatedMessage.missedOutgoingCall", fallback: "Missed outgoing call")
    /// Your invitation was accepted.
    internal static let nonSwarmInvitationAccepted = L10n.tr("Localizable", "generatedMessage.nonSwarmInvitationAccepted", fallback: "Your invitation was accepted.")
    /// You sent an invitation.
    internal static let nonSwarmInvitationReceived = L10n.tr("Localizable", "generatedMessage.nonSwarmInvitationReceived", fallback: "You sent an invitation.")
    /// Outgoing call
    internal static let outgoingCall = L10n.tr("Localizable", "generatedMessage.outgoingCall", fallback: "Outgoing call")
    /// Conversation created
    internal static let swarmCreated = L10n.tr("Localizable", "generatedMessage.swarmCreated", fallback: "Conversation created")
    /// You joined the conversation.
    internal static let youJoined = L10n.tr("Localizable", "generatedMessage.youJoined", fallback: "You joined the conversation.")
  }
  internal enum Global {
    /// Accept
    internal static let accept = L10n.tr("Localizable", "global.accept", fallback: "Accept")
    /// * Copyright (C) 2017-2025 Savoir-faire Linux Inc.
    ///  *
    ///  * This program is free software; you can redistribute it and/or modify
    ///  * it under the terms of the GNU General Public License as published by
    ///  * the Free Software Foundation; either version 3 of the License, or
    ///  * (at your option) any later version.
    ///  *
    ///  * This program is distributed in the hope that it will be useful,
    ///  * but WITHOUT ANY WARRANTY; without even the implied warranty of
    ///  * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    ///  * GNU General Public License for more details.
    ///  *
    ///  * You should have received a copy of the GNU General Public License
    ///  * along with this program; if not, write to the Free Software
    ///  * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
    internal static let accountSettings = L10n.tr("Localizable", "global.accountSettings", fallback: "Account Settings")
    /// Block
    internal static let block = L10n.tr("Localizable", "global.block", fallback: "Block")
    /// Block contact
    internal static let blockContact = L10n.tr("Localizable", "global.blockContact", fallback: "Block contact")
    /// Call
    internal static let call = L10n.tr("Localizable", "global.call", fallback: "Call")
    /// Camera access is disabled. Enable it in device settings in order to use this feature.
    internal static let cameraDisabled = L10n.tr("Localizable", "global.cameraDisabled", fallback: "Camera access is disabled. Enable it in device settings in order to use this feature.")
    /// Cancel
    internal static let cancel = L10n.tr("Localizable", "global.cancel", fallback: "Cancel")
    /// Close
    internal static let close = L10n.tr("Localizable", "global.close", fallback: "Close")
    /// Confirm
    internal static let confirm = L10n.tr("Localizable", "global.confirm", fallback: "Confirm")
    /// Confirm password
    internal static let confirmPassword = L10n.tr("Localizable", "global.confirmPassword", fallback: "Confirm password")
    /// Connect
    internal static let connect = L10n.tr("Localizable", "global.connect", fallback: "Connect")
    /// Copy
    internal static let copy = L10n.tr("Localizable", "global.copy", fallback: "Copy")
    /// Create
    internal static let create = L10n.tr("Localizable", "global.create", fallback: "Create")
    /// Decline
    internal static let decline = L10n.tr("Localizable", "global.decline", fallback: "Decline")
    /// Delete file from device
    internal static let deleteFile = L10n.tr("Localizable", "global.deleteFile", fallback: "Delete file from device")
    /// Delete message
    internal static let deleteMessage = L10n.tr("Localizable", "global.deleteMessage", fallback: "Delete message")
    /// Edit
    internal static let edit = L10n.tr("Localizable", "global.edit", fallback: "Edit")
    /// Editing
    internal static let editing = L10n.tr("Localizable", "global.editing", fallback: "Editing")
    /// Edit message
    internal static let editMessage = L10n.tr("Localizable", "global.editMessage", fallback: "Edit message")
    /// Edit password
    internal static let editPassword = L10n.tr("Localizable", "global.editPassword", fallback: "Edit password")
    /// Enter password
    internal static let enterPassword = L10n.tr("Localizable", "global.enterPassword", fallback: "Enter password")
    /// Enter username
    internal static let enterUsername = L10n.tr("Localizable", "global.enterUsername", fallback: "Enter username")
    /// Forward
    internal static let forward = L10n.tr("Localizable", "global.forward", fallback: "Forward")
    /// Incoming call
    internal static let incomingCall = L10n.tr("Localizable", "global.incomingCall", fallback: "Incoming call")
    /// Leave
    internal static let leave = L10n.tr("Localizable", "global.leave", fallback: "Leave")
    /// Name
    internal static let name = L10n.tr("Localizable", "global.name", fallback: "Name")
    /// OK
    internal static let ok = L10n.tr("Localizable", "global.ok", fallback: "OK")
    /// Password
    internal static let password = L10n.tr("Localizable", "global.password", fallback: "Password")
    /// Preview
    internal static let preview = L10n.tr("Localizable", "global.preview", fallback: "Preview")
    /// Recommended
    internal static let recommended = L10n.tr("Localizable", "global.recommended", fallback: "Recommended")
    /// Register username
    internal static let registerAUsername = L10n.tr("Localizable", "global.registerAUsername", fallback: "Register username")
    /// Remove
    internal static let remove = L10n.tr("Localizable", "global.remove", fallback: "Remove")
    /// Remove account
    internal static let removeAccount = L10n.tr("Localizable", "global.removeAccount", fallback: "Remove account")
    /// Reply
    internal static let reply = L10n.tr("Localizable", "global.reply", fallback: "Reply")
    /// Resend
    internal static let resend = L10n.tr("Localizable", "global.resend", fallback: "Resend")
    /// Save
    internal static let save = L10n.tr("Localizable", "global.save", fallback: "Save")
    /// Searching…
    internal static let search = L10n.tr("Localizable", "global.search", fallback: "Searching…")
    /// Share
    internal static let share = L10n.tr("Localizable", "global.share", fallback: "Share")
    /// Support Jami project
    internal static let supportJami = L10n.tr("Localizable", "global.supportJami", fallback: "Support Jami project")
    /// Time
    internal static let time = L10n.tr("Localizable", "global.time", fallback: "Time")
    /// Username
    internal static let username = L10n.tr("Localizable", "global.username", fallback: "Username")
    /// Video
    internal static let video = L10n.tr("Localizable", "global.video", fallback: "Video")
  }
  internal enum ImportFromArchive {
    /// Import
    internal static let buttonTitle = L10n.tr("Localizable", "importFromArchive.buttonTitle", fallback: "Import")
    /// Import Jami account from local archive file.
    internal static let explanation = L10n.tr("Localizable", "importFromArchive.explanation", fallback: "Import Jami account from local archive file.")
    /// If the account is password protected, please fill the following field.
    internal static let passwordExplanation = L10n.tr("Localizable", "importFromArchive.passwordExplanation", fallback: "If the account is password protected, please fill the following field.")
    /// Select archive file
    internal static let selectArchiveButton = L10n.tr("Localizable", "importFromArchive.selectArchiveButton", fallback: "Select archive file")
    /// Import from archive
    internal static let title = L10n.tr("Localizable", "importFromArchive.title", fallback: "Import from archive")
  }
  internal enum Invitations {
    /// Accepted
    internal static let accepted = L10n.tr("Localizable", "invitations.accepted", fallback: "Accepted")
    /// Blocked
    internal static let blocked = L10n.tr("Localizable", "invitations.blocked", fallback: "Blocked")
    /// Declined
    internal static let declined = L10n.tr("Localizable", "invitations.declined", fallback: "Declined")
    /// Dismissed
    internal static let dismissed = L10n.tr("Localizable", "invitations.dismissed", fallback: "Dismissed")
    /// Invitations received
    internal static let list = L10n.tr("Localizable", "invitations.list", fallback: "Invitations received")
    /// No invitations
    internal static let noInvitations = L10n.tr("Localizable", "invitations.noInvitations", fallback: "No invitations")
    /// Subscribed
    internal static let subscribed = L10n.tr("Localizable", "invitations.subscribed", fallback: "Subscribed")
  }
  internal enum LinkDevice {
    /// New device found at the following IP address. Is that you? To continue the export account operation, tap Confirm.
    internal static let authenticationInfo = L10n.tr("Localizable", "linkDevice.authenticationInfo", fallback: "New device found at the following IP address. Is that you? To continue the export account operation, tap Confirm.")
    /// code
    internal static let code = L10n.tr("Localizable", "linkDevice.code", fallback: "code")
    /// The account was imported successfully on the new device.
    internal static let completed = L10n.tr("Localizable", "linkDevice.completed", fallback: "The account was imported successfully on the new device.")
    /// Connecting to your new device…
    internal static let connecting = L10n.tr("Localizable", "linkDevice.connecting", fallback: "Connecting to your new device…")
    /// An error occurred while generating the code. Please try again.
    internal static let errorCode = L10n.tr("Localizable", "linkDevice.errorCode", fallback: "An error occurred while generating the code. Please try again.")
    /// A network error occurred while linking the account. Please verify your connection and try again.
    internal static let errorNetwork = L10n.tr("Localizable", "linkDevice.errorNetwork", fallback: "A network error occurred while linking the account. Please verify your connection and try again.")
    /// The operation timed out. Please try again.
    internal static let errorTimeout = L10n.tr("Localizable", "linkDevice.errorTimeout", fallback: "The operation timed out. Please try again.")
    /// An error occurred while exporting the account. Please try again.
    internal static let errorWrongData = L10n.tr("Localizable", "linkDevice.errorWrongData", fallback: "An error occurred while exporting the account. Please try again.")
    /// An authentication error occurred while linking the device. Please check credentials and try again.
    internal static let errorWrongPassword = L10n.tr("Localizable", "linkDevice.errorWrongPassword", fallback: "An authentication error occurred while linking the device. Please check credentials and try again.")
    /// The export account operation to the new device is in progress. Please confirm import on the new device.
    internal static let exportInProgress = L10n.tr("Localizable", "linkDevice.exportInProgress", fallback: "The export account operation to the new device is in progress. Please confirm import on the new device.")
    /// Select Add Account → Connect from another device.
    internal static let infoAddAccount = L10n.tr("Localizable", "linkDevice.infoAddAccount", fallback: "Select Add Account → Connect from another device.")
    /// When ready, enter the code and tap Connect.
    internal static let infoCode = L10n.tr("Localizable", "linkDevice.infoCode", fallback: "When ready, enter the code and tap Connect.")
    /// When ready, scan the QR code.
    internal static let infoQRCode = L10n.tr("Localizable", "linkDevice.infoQRCode", fallback: "When ready, scan the QR code.")
    /// On the new device, initiate a new account.
    internal static let initialInfo = L10n.tr("Localizable", "linkDevice.initialInfo", fallback: "On the new device, initiate a new account.")
    /// A network error occurred while exporting the account.
    internal static let networkError = L10n.tr("Localizable", "linkDevice.networkError", fallback: "A network error occurred while exporting the account.")
    /// New device IP address: %1@
    internal static func newDeviceIP(_ p1: Any) -> String {
      return L10n.tr("Localizable", "linkDevice.newDeviceIP", String(describing: p1), fallback: "New device IP address: %1@")
    }
    /// Link new device
    internal static let title = L10n.tr("Localizable", "linkDevice.title", fallback: "Link new device")
    /// Unrecognized new device identifier. Please follow the instructions above.
    internal static let wrongEntry = L10n.tr("Localizable", "linkDevice.wrongEntry", fallback: "Unrecognized new device identifier. Please follow the instructions above.")
  }
  internal enum LinkToAccount {
    /// The account is password protected. To continue, enter the account password.
    internal static let accountLockedWithPassword = L10n.tr("Localizable", "linkToAccount.accountLockedWithPassword", fallback: "The account is password protected. To continue, enter the account password.")
    /// Action required.
    /// Please confirm account on the source device.
    internal static let actionRequired = L10n.tr("Localizable", "linkToAccount.actionRequired", fallback: "Action required.\nPlease confirm account on the source device.")
    /// Stopping will cancel the import account operation.
    internal static let alertMessage = L10n.tr("Localizable", "linkToAccount.alertMessage", fallback: "Stopping will cancel the import account operation.")
    /// Do you want to stop linking the account?
    internal static let alertTile = L10n.tr("Localizable", "linkToAccount.alertTile", fallback: "Do you want to stop linking the account?")
    /// The account was imported successfully.
    internal static let allSet = L10n.tr("Localizable", "linkToAccount.allSet", fallback: "The account was imported successfully.")
    /// When ready, enter the authentication code.
    internal static let enterProvidedCode = L10n.tr("Localizable", "linkToAccount.enterProvidedCode", fallback: "When ready, enter the authentication code.")
    /// Exit
    internal static let exit = L10n.tr("Localizable", "linkToAccount.exit", fallback: "Exit")
    /// On the source device, initiate the exportation.
    internal static let exportInstructions = L10n.tr("Localizable", "linkToAccount.exportInstructions", fallback: "On the source device, initiate the exportation.")
    /// Select Account → Account Settings → Link new device.
    internal static let exportInstructionsPath = L10n.tr("Localizable", "linkToAccount.exportInstructionsPath", fallback: "Select Account → Account Settings → Link new device.")
    /// Go to imported account
    internal static let goToAccounts = L10n.tr("Localizable", "linkToAccount.goToAccounts", fallback: "Go to imported account")
    /// Import account
    internal static let importAccount = L10n.tr("Localizable", "linkToAccount.importAccount", fallback: "Import account")
    /// When ready, scan the QR code.
    internal static let scanQrCode = L10n.tr("Localizable", "linkToAccount.scanQrCode", fallback: "When ready, scan the QR code.")
    /// Your code is: %@
    internal static func shareMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "linkToAccount.shareMessage", String(describing: p1), fallback: "Your code is: %@")
    }
    /// Authentication code
    internal static let showPinCode = L10n.tr("Localizable", "linkToAccount.showPinCode", fallback: "Authentication code")
    /// QR code
    internal static let showQrCode = L10n.tr("Localizable", "linkToAccount.showQrCode", fallback: "QR code")
  }
  internal enum LinkToAccountManager {
    /// Enter the management server URL
    internal static let accountManagerLabel = L10n.tr("Localizable", "linkToAccountManager.accountManagerLabel", fallback: "Enter the management server URL")
    /// Management server URL
    internal static let accountManagerPlaceholder = L10n.tr("Localizable", "linkToAccountManager.accountManagerPlaceholder", fallback: "Management server URL")
    /// Enter the management server credentials
    internal static let enterCredentials = L10n.tr("Localizable", "linkToAccountManager.enterCredentials", fallback: "Enter the management server credentials")
    /// Enter the management server URL
    internal static let jamsExplanation = L10n.tr("Localizable", "linkToAccountManager.jamsExplanation", fallback: "Enter the management server URL")
    /// Sign in
    internal static let signIn = L10n.tr("Localizable", "linkToAccountManager.signIn", fallback: "Sign in")
    /// Management server account
    internal static let title = L10n.tr("Localizable", "linkToAccountManager.title", fallback: "Management server account")
  }
  internal enum LogView {
    /// Open diagnostic log settings
    internal static let description = L10n.tr("Localizable", "logView.description", fallback: "Open diagnostic log settings")
    /// An error occurred while saving the file.
    internal static let saveError = L10n.tr("Localizable", "logView.saveError", fallback: "An error occurred while saving the file.")
    /// An error occurred while sharing the file.
    internal static let shareError = L10n.tr("Localizable", "logView.shareError", fallback: "An error occurred while sharing the file.")
    /// Start logging
    internal static let startLogging = L10n.tr("Localizable", "logView.startLogging", fallback: "Start logging")
    /// Stop logging
    internal static let stopLogging = L10n.tr("Localizable", "logView.stopLogging", fallback: "Stop logging")
    /// Diagnostics
    internal static let title = L10n.tr("Localizable", "logView.title", fallback: "Diagnostics")
  }
  internal enum MediaPreview {
    /// %1$@, %2$@
    internal static func dateTime(_ p1: Any, _ p2: Any) -> String {
      return L10n.tr("Localizable", "mediaPreview.dateTime", String(describing: p1), String(describing: p2), fallback: "%1$@, %2$@")
    }
    /// File
    internal static let file = L10n.tr("Localizable", "mediaPreview.file", fallback: "File")
    /// Live Text
    internal static let liveText = L10n.tr("Localizable", "mediaPreview.liveText", fallback: "Live Text")
    /// Message
    internal static let message = L10n.tr("Localizable", "mediaPreview.message", fallback: "Message")
    /// More
    internal static let moreActions = L10n.tr("Localizable", "mediaPreview.moreActions", fallback: "More")
    /// More emoji
    internal static let moreEmoji = L10n.tr("Localizable", "mediaPreview.moreEmoji", fallback: "More emoji")
    /// No text found
    internal static let noTextFound = L10n.tr("Localizable", "mediaPreview.noTextFound", fallback: "No text found")
    /// Photos
    internal static let photos = L10n.tr("Localizable", "mediaPreview.photos", fallback: "Photos")
    /// React
    internal static let react = L10n.tr("Localizable", "mediaPreview.react", fallback: "React")
    /// Reply to %@
    internal static func replyTo(_ p1: Any) -> String {
      return L10n.tr("Localizable", "mediaPreview.replyTo", String(describing: p1), fallback: "Reply to %@")
    }
    /// Video
    internal static let video = L10n.tr("Localizable", "mediaPreview.video", fallback: "Video")
    /// Voice
    internal static let voice = L10n.tr("Localizable", "mediaPreview.voice", fallback: "Voice")
  }
  internal enum MigrateAccount {
    /// An error occurred while migrating the account. Retry or delete the account.
    internal static let error = L10n.tr("Localizable", "migrateAccount.error", fallback: "An error occurred while migrating the account. Retry or delete the account.")
    /// Account migration required.
    internal static let explanation = L10n.tr("Localizable", "migrateAccount.explanation", fallback: "Account migration required.")
    /// Migrate Another Account
    internal static let migrateAnother = L10n.tr("Localizable", "migrateAccount.migrateAnother", fallback: "Migrate Another Account")
    /// Migrate Account
    internal static let migrateButton = L10n.tr("Localizable", "migrateAccount.migrateButton", fallback: "Migrate Account")
    /// Migrating…
    internal static let migrating = L10n.tr("Localizable", "migrateAccount.migrating", fallback: "Migrating…")
    /// To continue with the account migration, enter the account password.
    internal static let passwordExplanation = L10n.tr("Localizable", "migrateAccount.passwordExplanation", fallback: "To continue with the account migration, enter the account password.")
    /// Account migration
    internal static let title = L10n.tr("Localizable", "migrateAccount.title", fallback: "Account migration")
  }
  internal enum Notifications {
    /// Accepted your contact request
    internal static let contactRequestAccepted = L10n.tr("Localizable", "notifications.contactRequestAccepted", fallback: "Accepted your contact request")
    /// Incoming location sharing started
    internal static let locationSharingStarted = L10n.tr("Localizable", "notifications.locationSharingStarted", fallback: "Incoming location sharing started")
    /// Incoming location sharing stopped
    internal static let locationSharingStopped = L10n.tr("Localizable", "notifications.locationSharingStopped", fallback: "Incoming location sharing stopped")
    /// Missed Call
    internal static let missedCall = L10n.tr("Localizable", "notifications.missedCall", fallback: "Missed Call")
    /// New file
    internal static let newFile = L10n.tr("Localizable", "notifications.newFile", fallback: "New file")
    /// Replied: %@
    internal static func reply(_ p1: Any) -> String {
      return L10n.tr("Localizable", "notifications.reply", String(describing: p1), fallback: "Replied: %@")
    }
  }
  internal enum PeerServices {
    /// Done
    internal static let done = L10n.tr("Localizable", "peerServices.done", fallback: "Done")
    /// No shared services available
    internal static let empty = L10n.tr("Localizable", "peerServices.empty", fallback: "No shared services available")
    /// Contact is offline
    internal static let errorOffline = L10n.tr("Localizable", "peerServices.errorOffline", fallback: "Contact is offline")
    /// Request timed out
    internal static let errorTimeout = L10n.tr("Localizable", "peerServices.errorTimeout", fallback: "Request timed out")
    /// Could not retrieve services
    internal static let errorUnknown = L10n.tr("Localizable", "peerServices.errorUnknown", fallback: "Could not retrieve services")
    /// Contact is unreachable
    internal static let errorUnreachable = L10n.tr("Localizable", "peerServices.errorUnreachable", fallback: "Contact is unreachable")
    /// Not supported
    internal static let notSupported = L10n.tr("Localizable", "peerServices.notSupported", fallback: "Not supported")
    /// Open
    internal static let `open` = L10n.tr("Localizable", "peerServices.open", fallback: "Open")
    /// Refresh services
    internal static let refresh = L10n.tr("Localizable", "peerServices.refresh", fallback: "Refresh services")
    /// Shared Services
    internal static let title = L10n.tr("Localizable", "peerServices.title", fallback: "Shared Services")
  }
  internal enum ProfileEditor {
    /// Change picture
    internal static let changePicture = L10n.tr("Localizable", "profileEditor.changePicture", fallback: "Change picture")
    /// Choose a new picture from the camera or photo library
    internal static let changePictureHint = L10n.tr("Localizable", "profileEditor.changePictureHint", fallback: "Choose a new picture from the camera or photo library")
    /// Enter a name
    internal static let contactNamePlaceholder = L10n.tr("Localizable", "profileEditor.contactNamePlaceholder", fallback: "Enter a name")
    /// Description
    internal static let description = L10n.tr("Localizable", "profileEditor.description", fallback: "Description")
    /// Enter a description
    internal static let descriptionPlaceholder = L10n.tr("Localizable", "profileEditor.descriptionPlaceholder", fallback: "Enter a description")
    /// Discard
    internal static let discard = L10n.tr("Localizable", "profileEditor.discard", fallback: "Discard")
    /// Your unsaved changes will be lost.
    internal static let discardMessage = L10n.tr("Localizable", "profileEditor.discardMessage", fallback: "Your unsaved changes will be lost.")
    /// Discard changes?
    internal static let discardTitle = L10n.tr("Localizable", "profileEditor.discardTitle", fallback: "Discard changes?")
    /// Edit contact
    internal static let editContact = L10n.tr("Localizable", "profileEditor.editContact", fallback: "Edit contact")
    /// Opens the contact editor
    internal static let editContactHint = L10n.tr("Localizable", "profileEditor.editContactHint", fallback: "Opens the contact editor")
    /// Edit feed
    internal static let editFeed = L10n.tr("Localizable", "profileEditor.editFeed", fallback: "Edit feed")
    /// Opens the feed editor
    internal static let editFeedHint = L10n.tr("Localizable", "profileEditor.editFeedHint", fallback: "Opens the feed editor")
    /// Edit group
    internal static let editGroup = L10n.tr("Localizable", "profileEditor.editGroup", fallback: "Edit group")
    /// Opens the group editor
    internal static let editGroupHint = L10n.tr("Localizable", "profileEditor.editGroupHint", fallback: "Opens the group editor")
    /// Enter a group name
    internal static let groupNamePlaceholder = L10n.tr("Localizable", "profileEditor.groupNamePlaceholder", fallback: "Enter a group name")
    /// This name and picture are visible only on this device.
    internal static let localChangesFooter = L10n.tr("Localizable", "profileEditor.localChangesFooter", fallback: "This name and picture are visible only on this device.")
    /// Name
    internal static let name = L10n.tr("Localizable", "profileEditor.name", fallback: "Name")
    /// No picture
    internal static let noPicture = L10n.tr("Localizable", "profileEditor.noPicture", fallback: "No picture")
    /// Picture selected
    internal static let pictureSelected = L10n.tr("Localizable", "profileEditor.pictureSelected", fallback: "Picture selected")
    /// Remove picture
    internal static let removePicture = L10n.tr("Localizable", "profileEditor.removePicture", fallback: "Remove picture")
    /// Use original name and picture
    internal static let resetOriginal = L10n.tr("Localizable", "profileEditor.resetOriginal", fallback: "Use original name and picture")
    /// Restores the name and picture this contact set for themselves
    internal static let resetOriginalHint = L10n.tr("Localizable", "profileEditor.resetOriginalHint", fallback: "Restores the name and picture this contact set for themselves")
    /// Use original picture
    internal static let resetPicture = L10n.tr("Localizable", "profileEditor.resetPicture", fallback: "Use original picture")
    /// The changes could not be saved. Please try again.
    internal static let saveError = L10n.tr("Localizable", "profileEditor.saveError", fallback: "The changes could not be saved. Please try again.")
  }
  internal enum Scan {
    /// Bad QR code
    internal static let badQrCode = L10n.tr("Localizable", "scan.badQrCode", fallback: "Bad QR code")
  }
  internal enum ShareExtension {
    /// Double-tap to select this account
    internal static let accessibilitySelectAccount = L10n.tr("Localizable", "shareExtension.accessibilitySelectAccount", fallback: "Double-tap to select this account")
    /// Double-tap to select this conversation
    internal static let accessibilitySelectConversation = L10n.tr("Localizable", "shareExtension.accessibilitySelectConversation", fallback: "Double-tap to select this conversation")
    /// Selected account: %@. Double-tap to change account.
    internal static func accessibilitySelectedAccount(_ p1: Any) -> String {
      return L10n.tr("Localizable", "shareExtension.accessibilitySelectedAccount", String(describing: p1), fallback: "Selected account: %@. Double-tap to change account.")
    }
    /// Double-tap to send to selected conversations
    internal static let accessibilitySendButton = L10n.tr("Localizable", "shareExtension.accessibilitySendButton", fallback: "Double-tap to send to selected conversations")
    /// No conversations match your search
    internal static let noSearchResults = L10n.tr("Localizable", "shareExtension.noSearchResults", fallback: "No conversations match your search")
    /// Search conversations
    internal static let searchConversations = L10n.tr("Localizable", "shareExtension.searchConversations", fallback: "Search conversations")
    /// Select account
    internal static let selectAccountTitle = L10n.tr("Localizable", "shareExtension.selectAccountTitle", fallback: "Select account")
    /// Sending…
    internal static let sending = L10n.tr("Localizable", "shareExtension.sending", fallback: "Sending…")
    /// Send to %d conversation
    internal static func sendToConversation(_ p1: Int) -> String {
      return L10n.tr("Localizable", "shareExtension.sendToConversation", p1, fallback: "Send to %d conversation")
    }
    /// Send to %d conversations
    internal static func sendToConversationsPlural(_ p1: Int) -> String {
      return L10n.tr("Localizable", "shareExtension.sendToConversationsPlural", p1, fallback: "Send to %d conversations")
    }
    /// Try a different filter
    internal static let tryDifferentFilter = L10n.tr("Localizable", "shareExtension.tryDifferentFilter", fallback: "Try a different filter")
    internal enum NoAccount {
      /// To continue, create an account in the main application.
      internal static let description = L10n.tr("Localizable", "shareExtension.noAccount.description", fallback: "To continue, create an account in the main application.")
      /// Account not found
      internal static let title = L10n.tr("Localizable", "shareExtension.noAccount.title", fallback: "Account not found")
    }
    internal enum UnsupportedType {
      /// The sharing of the selected content is currently unsupported.
      internal static let description = L10n.tr("Localizable", "shareExtension.unsupportedType.description", fallback: "The sharing of the selected content is currently unsupported.")
      /// Unsupported content
      internal static let title = L10n.tr("Localizable", "shareExtension.unsupportedType.title", fallback: "Unsupported content")
    }
  }
  internal enum Smartlist {
    /// About Jami
    internal static let aboutJami = L10n.tr("Localizable", "smartlist.aboutJami", fallback: "About Jami")
    /// Your accounts
    internal static let accounts = L10n.tr("Localizable", "smartlist.accounts", fallback: "Your accounts")
    /// Accounts
    internal static let accountsTitle = L10n.tr("Localizable", "smartlist.accountsTitle", fallback: "Accounts")
    /// + Add account
    internal static let addAccountButton = L10n.tr("Localizable", "smartlist.addAccountButton", fallback: "+ Add account")
    /// Add contact
    internal static let addContact = L10n.tr("Localizable", "smartlist.addContact", fallback: "Add contact")
    /// Available feeds
    internal static let availableFeeds = L10n.tr("Localizable", "smartlist.availableFeeds", fallback: "Available feeds")
    /// All
    internal static let categoryAll = L10n.tr("Localizable", "smartlist.categoryAll", fallback: "All")
    /// Contacts
    internal static let categoryContacts = L10n.tr("Localizable", "smartlist.categoryContacts", fallback: "Contacts")
    /// Feeds
    internal static let categoryFeeds = L10n.tr("Localizable", "smartlist.categoryFeeds", fallback: "Feeds")
    /// Groups
    internal static let categoryGroups = L10n.tr("Localizable", "smartlist.categoryGroups", fallback: "Groups")
    /// Unread conversations
    internal static let categoryHasUnread = L10n.tr("Localizable", "smartlist.categoryHasUnread", fallback: "Unread conversations")
    /// Ensure cellular access is granted in the settings.
    internal static let cellularAccess = L10n.tr("Localizable", "smartlist.cellularAccess", fallback: "Ensure cellular access is granted in the settings.")
    /// Conversations
    internal static let conversations = L10n.tr("Localizable", "smartlist.conversations", fallback: "Conversations")
    /// You don't have any conversations yet.
    internal static let conversationsSearchHint = L10n.tr("Localizable", "smartlist.conversationsSearchHint", fallback: "You don't have any conversations yet.")
    /// Keypad
    internal static let dialpad = L10n.tr("Localizable", "smartlist.dialpad", fallback: "Keypad")
    /// Not now
    internal static let disableDonation = L10n.tr("Localizable", "smartlist.disableDonation", fallback: "Not now")
    /// If you enjoy using Jami and believe in our mission, do you want to make a donation?
    internal static let donationExplanation = L10n.tr("Localizable", "smartlist.donationExplanation", fallback: "If you enjoy using Jami and believe in our mission, do you want to make a donation?")
    /// Syncing…
    internal static let inSynchronization = L10n.tr("Localizable", "smartlist.inSynchronization", fallback: "Syncing…")
    /// Invitations received
    internal static let invitationReceived = L10n.tr("Localizable", "smartlist.invitationReceived", fallback: "Invitations received")
    /// Invitations
    internal static let invitations = L10n.tr("Localizable", "smartlist.invitations", fallback: "Invitations")
    /// Invite friends
    internal static let inviteFriends = L10n.tr("Localizable", "smartlist.inviteFriends", fallback: "Invite friends")
    /// People in your organization outside your contacts.
    internal static let jamsDirectoryHint = L10n.tr("Localizable", "smartlist.jamsDirectoryHint", fallback: "People in your organization outside your contacts.")
    /// Organization search
    internal static let jamsResults = L10n.tr("Localizable", "smartlist.jamsResults", fallback: "Organization search")
    /// New contact
    internal static let newContact = L10n.tr("Localizable", "smartlist.newContact", fallback: "New contact")
    /// New conversation
    internal static let newConversation = L10n.tr("Localizable", "smartlist.newConversation", fallback: "New conversation")
    /// New feed
    internal static let newFeed = L10n.tr("Localizable", "smartlist.newFeed", fallback: "New feed")
    /// New group
    internal static let newGroup = L10n.tr("Localizable", "smartlist.newGroup", fallback: "New group")
    /// No conversations
    internal static let noConversation = L10n.tr("Localizable", "smartlist.noConversation", fallback: "No conversations")
    /// No conversations yet
    internal static let noConversations = L10n.tr("Localizable", "smartlist.noConversations", fallback: "No conversations yet")
    /// No conversation selected
    internal static let noConversationSelected = L10n.tr("Localizable", "smartlist.noConversationSelected", fallback: "No conversation selected")
    /// No conversations match the search.
    internal static let noConversationsFound = L10n.tr("Localizable", "smartlist.noConversationsFound", fallback: "No conversations match the search.")
    /// Find someone to start a conversation, or share your Jami ID.
    internal static let noConversationsSubtitle = L10n.tr("Localizable", "smartlist.noConversationsSubtitle", fallback: "Find someone to start a conversation, or share your Jami ID.")
    /// Find a number to start a conversation.
    internal static let noConversationsSubtitleSip = L10n.tr("Localizable", "smartlist.noConversationsSubtitleSip", fallback: "Find a number to start a conversation.")
    /// No feeds yet
    internal static let noFeedConversations = L10n.tr("Localizable", "smartlist.noFeedConversations", fallback: "No feeds yet")
    /// Create a feed to share announcements, or subscribe to one.
    internal static let noFeedConversationsSubtitle = L10n.tr("Localizable", "smartlist.noFeedConversationsSubtitle", fallback: "Create a feed to share announcements, or subscribe to one.")
    /// No groups yet
    internal static let noGroupConversations = L10n.tr("Localizable", "smartlist.noGroupConversations", fallback: "No groups yet")
    /// Create a group to chat with several people at once.
    internal static let noGroupConversationsSubtitle = L10n.tr("Localizable", "smartlist.noGroupConversationsSubtitle", fallback: "Create a group to chat with several people at once.")
    /// No network connectivity
    internal static let noNetworkConnectivity = L10n.tr("Localizable", "smartlist.noNetworkConnectivity", fallback: "No network connectivity")
    /// Selected contact does not have any number
    internal static let noNumber = L10n.tr("Localizable", "smartlist.noNumber", fallback: "Selected contact does not have any number")
    /// No results
    internal static let noResults = L10n.tr("Localizable", "smartlist.noResults", fallback: "No results")
    /// People on Jami outside your contacts.
    internal static let publicDirectoryHint = L10n.tr("Localizable", "smartlist.publicDirectoryHint", fallback: "People on Jami outside your contacts.")
    /// Jami search
    internal static let results = L10n.tr("Localizable", "smartlist.results", fallback: "Jami search")
    /// Search
    internal static let searchBar = L10n.tr("Localizable", "smartlist.searchBar", fallback: "Search")
    /// Enter name…
    internal static let searchBarPlaceholder = L10n.tr("Localizable", "smartlist.searchBarPlaceholder", fallback: "Enter name…")
    /// Select one of the numbers
    internal static let selectOneNumber = L10n.tr("Localizable", "smartlist.selectOneNumber", fallback: "Select one of the numbers")
    /// Share your Jami ID
    internal static let shareJamiId = L10n.tr("Localizable", "smartlist.shareJamiId", fallback: "Share your Jami ID")
  }
  internal enum Sounds {
    /// Choose different sounds for this account. Otherwise, the app sounds are used.
    internal static let accountExplanation = L10n.tr("Localizable", "sounds.accountExplanation", fallback: "Choose different sounds for this account. Otherwise, the app sounds are used.")
    /// Can't add this sound
    internal static let addFailed = L10n.tr("Localizable", "sounds.addFailed", fallback: "Can't add this sound")
    /// Choose sound
    internal static let chooseSound = L10n.tr("Localizable", "sounds.chooseSound", fallback: "Choose sound")
    /// The sound must be shorter than 30 seconds. It is only saved on this device.
    internal static let customFooter = L10n.tr("Localizable", "sounds.customFooter", fallback: "The sound must be shorter than 30 seconds. It is only saved on this device.")
    /// This file can't be used as a sound.
    internal static let fileNotSound = L10n.tr("Localizable", "sounds.fileNotSound", fallback: "This file can't be used as a sound.")
    /// This file is too big.
    internal static let fileTooBig = L10n.tr("Localizable", "sounds.fileTooBig", fallback: "This file is too big.")
    /// Message sound
    internal static let messageSound = L10n.tr("Localizable", "sounds.messageSound", fallback: "Message sound")
    /// None
    internal static let `none` = L10n.tr("Localizable", "sounds.none", fallback: "None")
    /// Replace sound
    internal static let replaceSound = L10n.tr("Localizable", "sounds.replaceSound", fallback: "Replace sound")
    /// Ringtone
    internal static let ringtone = L10n.tr("Localizable", "sounds.ringtone", fallback: "Ringtone")
    /// Same as app
    internal static let sameAsApp = L10n.tr("Localizable", "sounds.sameAsApp", fallback: "Same as app")
    /// Couldn't save the sound. Check that your device has free storage.
    internal static let saveFailed = L10n.tr("Localizable", "sounds.saveFailed", fallback: "Couldn't save the sound. Check that your device has free storage.")
    /// Choose a sound shorter than 30 seconds.
    internal static let soundTooLong = L10n.tr("Localizable", "sounds.soundTooLong", fallback: "Choose a sound shorter than 30 seconds.")
    /// Default
    internal static let systemDefault = L10n.tr("Localizable", "sounds.systemDefault", fallback: "Default")
    /// Sounds
    internal static let title = L10n.tr("Localizable", "sounds.title", fallback: "Sounds")
  }
  internal enum Swarm {
    /// Conversation color picker
    internal static let accessibilityColorPicker = L10n.tr("Localizable", "swarm.accessibilityColorPicker", fallback: "Conversation color picker")
    /// Show contact QR code
    internal static let accessibilityContactQRCode = L10n.tr("Localizable", "swarm.accessibilityContactQRCode", fallback: "Show contact QR code")
    /// Opens a screen with contact's QR code
    internal static let accessibilityContactQRCodeHint = L10n.tr("Localizable", "swarm.accessibilityContactQRCodeHint", fallback: "Opens a screen with contact's QR code")
    /// Opens sharing options for contact information
    internal static let accessibilityContactShareHint = L10n.tr("Localizable", "swarm.accessibilityContactShareHint", fallback: "Opens sharing options for contact information")
    /// Administrator
    internal static let admin = L10n.tr("Localizable", "swarm.admin", fallback: "Administrator")
    /// Private group (restricted invites)
    internal static let adminInvitesOnly = L10n.tr("Localizable", "swarm.adminInvitesOnly", fallback: "Private group (restricted invites)")
    /// Blocked
    internal static let blocked = L10n.tr("Localizable", "swarm.blocked", fallback: "Blocked")
    /// Change group picture
    internal static let changePicture = L10n.tr("Localizable", "swarm.changePicture", fallback: "Change group picture")
    /// Conversation color
    internal static let chooseColor = L10n.tr("Localizable", "swarm.chooseColor", fallback: "Conversation color")
    /// Do you want to leave this conversation?
    internal static let confirmLeaveConversation = L10n.tr("Localizable", "swarm.confirmLeaveConversation", fallback: "Do you want to leave this conversation?")
    /// Contact
    internal static let contactHeader = L10n.tr("Localizable", "swarm.contactHeader", fallback: "Contact")
    /// Conversation ended
    internal static let conversationEnded = L10n.tr("Localizable", "swarm.conversationEnded", fallback: "Conversation ended")
    /// You can no longer send messages in this conversation.
    internal static let conversationEndedMessage = L10n.tr("Localizable", "swarm.conversationEndedMessage", fallback: "You can no longer send messages in this conversation.")
    /// Conversation
    internal static let conversationHeader = L10n.tr("Localizable", "swarm.conversationHeader", fallback: "Conversation")
    /// Conversation ID
    internal static let conversationId = L10n.tr("Localizable", "swarm.conversationId", fallback: "Conversation ID")
    /// Customize group
    internal static let customize = L10n.tr("Localizable", "swarm.customize", fallback: "Customize group")
    /// Customize group profile
    internal static let customizeProfile = L10n.tr("Localizable", "swarm.customizeProfile", fallback: "Customize group profile")
    /// Members can be invited at any time after the group has been created.
    internal static let explanationText = L10n.tr("Localizable", "swarm.explanationText", fallback: "Members can be invited at any time after the group has been created.")
    /// Feed
    internal static let feed = L10n.tr("Localizable", "swarm.feed", fallback: "Feed")
    /// Identifier
    internal static let identifier = L10n.tr("Localizable", "swarm.identifier", fallback: "Identifier")
    /// Invite
    internal static let invite = L10n.tr("Localizable", "swarm.invite", fallback: "Invite")
    /// Invited
    internal static let invited = L10n.tr("Localizable", "swarm.invited", fallback: "Invited")
    /// Invite %d members
    internal static func inviteMemberCount(_ p1: Int) -> String {
      return L10n.tr("Localizable", "swarm.inviteMemberCount", p1, fallback: "Invite %d members")
    }
    /// Invite members
    internal static let inviteMembers = L10n.tr("Localizable", "swarm.inviteMembers", fallback: "Invite members")
    /// Not selected
    internal static let inviteMembersNotSelected = L10n.tr("Localizable", "swarm.inviteMembersNotSelected", fallback: "Not selected")
    /// Selected
    internal static let inviteMembersSelected = L10n.tr("Localizable", "swarm.inviteMembersSelected", fallback: "Selected")
    /// Invite 1 member
    internal static let inviteOneMember = L10n.tr("Localizable", "swarm.inviteOneMember", fallback: "Invite 1 member")
    /// Invite selected contacts
    internal static let inviteSelectedMembers = L10n.tr("Localizable", "swarm.inviteSelectedMembers", fallback: "Invite selected contacts")
    /// Private group
    internal static let invitesOnly = L10n.tr("Localizable", "swarm.invitesOnly", fallback: "Private group")
    /// Leave
    internal static let leave = L10n.tr("Localizable", "swarm.Leave", fallback: "Leave")
    /// Leave conversation
    internal static let leaveConversation = L10n.tr("Localizable", "swarm.leaveConversation", fallback: "Leave conversation")
    /// Left
    internal static let `left` = L10n.tr("Localizable", "swarm.left", fallback: "Left")
    /// Member
    internal static let member = L10n.tr("Localizable", "swarm.member", fallback: "Member")
    /// Members
    internal static let members = L10n.tr("Localizable", "swarm.members", fallback: "Members")
    /// Mute conversation
    internal static let muteConversation = L10n.tr("Localizable", "swarm.muteConversation", fallback: "Mute conversation")
    /// Group name
    internal static let namePlaceholder = L10n.tr("Localizable", "swarm.namePlaceholder", fallback: "Group name")
    /// Create new feed
    internal static let newFeed = L10n.tr("Localizable", "swarm.newFeed", fallback: "Create new feed")
    /// Create new group
    internal static let newGroup = L10n.tr("Localizable", "swarm.newGroup", fallback: "Create new group")
    /// Private
    internal static let oneToOne = L10n.tr("Localizable", "swarm.oneToOne", fallback: "Private")
    /// Others
    internal static let others = L10n.tr("Localizable", "swarm.others", fallback: "Others")
    /// Public group
    internal static let publicChat = L10n.tr("Localizable", "swarm.publicChat", fallback: "Public group")
    /// Quick send emoji
    internal static let quickSendEmoji = L10n.tr("Localizable", "swarm.quickSendEmoji", fallback: "Quick send emoji")
    /// Remove contact
    internal static let removeContact = L10n.tr("Localizable", "swarm.removeContact", fallback: "Remove contact")
    /// Remove conversation
    internal static let removeConversation = L10n.tr("Localizable", "swarm.removeConversation", fallback: "Remove conversation")
    /// Remove feed
    internal static let removeFeed = L10n.tr("Localizable", "swarm.removeFeed", fallback: "Remove feed")
    /// Restart conversation
    internal static let restartConversation = L10n.tr("Localizable", "swarm.restartConversation", fallback: "Restart conversation")
    /// Select contacts
    internal static let selectContacts = L10n.tr("Localizable", "swarm.selectContacts", fallback: "Select contacts")
    /// Settings
    internal static let settings = L10n.tr("Localizable", "swarm.settings", fallback: "Settings")
    /// Share contact information
    internal static let shareContactInfo = L10n.tr("Localizable", "swarm.shareContactInfo", fallback: "Share contact information")
    /// You can add this contact, %1@, on the Jami distributed communication platform: https://jami.net
    internal static func shareContactMessage(_ p1: Any) -> String {
      return L10n.tr("Localizable", "swarm.shareContactMessage", String(describing: p1), fallback: "You can add this contact, %1@, on the Jami distributed communication platform: https://jami.net")
    }
    /// Show contact QR code
    internal static let showContactQRCode = L10n.tr("Localizable", "swarm.showContactQRCode", fallback: "Show contact QR code")
    /// Conversation type
    internal static let typeOfSwarm = L10n.tr("Localizable", "swarm.typeOfSwarm", fallback: "Conversation type")
    /// Unknown
    internal static let unknown = L10n.tr("Localizable", "swarm.unknown", fallback: "Unknown")
    /// Unsubscribe
    internal static let unsubscribe = L10n.tr("Localizable", "swarm.unsubscribe", fallback: "Unsubscribe")
  }
  internal enum SwarmColors {
    /// Amber
    internal static let amber = L10n.tr("Localizable", "swarmColors.amber", fallback: "Amber")
    /// Bright orange
    internal static let brightOrange = L10n.tr("Localizable", "swarmColors.brightOrange", fallback: "Bright orange")
    /// Brown
    internal static let brown = L10n.tr("Localizable", "swarmColors.brown", fallback: "Brown")
    /// Cyan
    internal static let cyan = L10n.tr("Localizable", "swarmColors.cyan", fallback: "Cyan")
    /// Green
    internal static let green = L10n.tr("Localizable", "swarmColors.green", fallback: "Green")
    /// Indigo blue
    internal static let indigoBlue = L10n.tr("Localizable", "swarmColors.indigoBlue", fallback: "Indigo blue")
    /// Lime green
    internal static let limeGreen = L10n.tr("Localizable", "swarmColors.limeGreen", fallback: "Lime green")
    /// Medium gray
    internal static let mediumGray = L10n.tr("Localizable", "swarmColors.mediumGray", fallback: "Medium gray")
    /// Purple
    internal static let purple = L10n.tr("Localizable", "swarmColors.purple", fallback: "Purple")
    /// Sky blue
    internal static let skyBlue = L10n.tr("Localizable", "swarmColors.skyBlue", fallback: "Sky blue")
    /// Steel blue
    internal static let steelBlue = L10n.tr("Localizable", "swarmColors.steelBlue", fallback: "Steel blue")
    /// Teal
    internal static let teal = L10n.tr("Localizable", "swarmColors.teal", fallback: "Teal")
    /// Vibrant pink
    internal static let vibrantPink = L10n.tr("Localizable", "swarmColors.vibrantPink", fallback: "Vibrant pink")
    /// Violet
    internal static let violet = L10n.tr("Localizable", "swarmColors.violet", fallback: "Violet")
    /// Yellow-green
    internal static let yellowGreen = L10n.tr("Localizable", "swarmColors.yellowGreen", fallback: "Yellow-green")
  }
  internal enum Swarmcreation {
    /// Add description
    internal static let addDescription = L10n.tr("Localizable", "swarmcreation.addDescription", fallback: "Add description")
    /// Search for contact…
    internal static let searchBar = L10n.tr("Localizable", "swarmcreation.searchBar", fallback: "Search for contact…")
  }
  internal enum Welcome {
    /// Connect to a management server
    internal static let connectToJAMS = L10n.tr("Localizable", "welcome.connectToJAMS", fallback: "Connect to a management server")
    /// Create Jami account
    internal static let createAccount = L10n.tr("Localizable", "welcome.createAccount", fallback: "Create Jami account")
    /// I already have an account
    internal static let haveAccount = L10n.tr("Localizable", "welcome.haveAccount", fallback: "I already have an account")
    /// Import from archive backup
    internal static let linkBackup = L10n.tr("Localizable", "welcome.linkBackup", fallback: "Import from archive backup")
    /// Import from another device
    internal static let linkDevice = L10n.tr("Localizable", "welcome.linkDevice", fallback: "Import from another device")
    /// Jami is a free and universal communication platform which preserves the users' privacy and freedoms
    internal static let text = L10n.tr("Localizable", "welcome.text", fallback: "Jami is a free and universal communication platform which preserves the users' privacy and freedoms")
    /// Share, freely and privately with Jami
    internal static let title = L10n.tr("Localizable", "welcome.title", fallback: "Share, freely and privately with Jami")
  }
}
// swiftlint:enable explicit_type_interface function_parameter_count identifier_name line_length
// swiftlint:enable nesting type_body_length type_name vertical_whitespace_opening_braces

// MARK: - Implementation Details

extension L10n {
  private static func tr(_ table: String, _ key: String, _ args: CVarArg..., fallback value: String) -> String {
    let format = BundleToken.bundle.localizedString(forKey: key, value: value, table: table)
    return String(format: format, locale: Locale.current, arguments: args)
  }
}

// swiftlint:disable convenience_type
private final class BundleToken {
  static let bundle: Bundle = {
    #if SWIFT_PACKAGE
    return Bundle.module
    #else
    return Bundle(for: BundleToken.self)
    #endif
  }()
}
// swiftlint:enable convenience_type
