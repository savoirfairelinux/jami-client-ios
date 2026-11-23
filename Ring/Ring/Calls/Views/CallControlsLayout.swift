/*
 * Copyright (C) 2019-2026 Savoir-faire Linux Inc.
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

enum CallControlIntent: Hashable {
    case toggleMic
    case toggleCamera
    case hangUp
    case flipCamera
    case audioOutput
    case toggleHold
    case minimize
    case showDialpad
    case toggleRaiseHand
    case addParticipant
    case toggleFullVideo
}

struct CallControlsModel: Equatable {

    let isAudioMuted: Bool
    let isVideoMuted: Bool
    let canToggleMedia: Bool
    let canSwitchCamera: Bool
    let hasNegotiatedVideo: Bool
    let canHold: Bool
    let canResume: Bool
    let showsDialpad: Bool
    let showsRaiseHand: Bool

    init(call: CallState, conference: ConferenceState? = nil, isSipAccount: Bool,
         localJamiId: String, localDeviceId: String) {
        let hostedConference = call.mediaOwningHostedConference(in: conference)
        let media = hostedConference?.media ?? call.media
        let pendingMediaRequest = hostedConference == nil
            ? call.pendingMediaRequest
            : hostedConference?.pendingMediaRequest
        self.isAudioMuted = media.isAudioMuted
        self.isVideoMuted = media.isVideoMuted
        self.canToggleMedia = call.status.allows(.changeMedia)
            && pendingMediaRequest == nil
            && !(conference?.isHost == true && conference?.id == call.conferenceId
                    && conference?.hasAttachedHost == false)
        self.canSwitchCamera = media.hasVideo
        self.hasNegotiatedVideo = media.hasNegotiatedVideo
        if isSipAccount, let conference = conference,
           conference.isHost, conference.id == call.conferenceId {
            self.canHold = conference.lifecycle == .activeAttached
            self.canResume = conference.lifecycle == .activeDetached
                || conference.lifecycle == .hold
        } else {
            let canHoldCall = isSipAccount && call.conferenceId == nil
            self.canHold = canHoldCall && call.status.allows(.hold)
            self.canResume = canHoldCall && call.status.allows(.resume)
        }
        self.showsDialpad = isSipAccount
        self.showsRaiseHand = !isSipAccount && (conference?.participants.contains {
            !$0.isLocalDevice(localJamiId: localJamiId, localDeviceId: localDeviceId,
                              isHostedLocally: conference?.isHost == true)
        } ?? false)
    }

    init(isAudioMuted: Bool, isVideoMuted: Bool, canToggleMedia: Bool,
         canSwitchCamera: Bool, hasNegotiatedVideo: Bool, canHold: Bool, canResume: Bool,
         showsDialpad: Bool, showsRaiseHand: Bool) {
        self.isAudioMuted = isAudioMuted
        self.isVideoMuted = isVideoMuted
        self.canToggleMedia = canToggleMedia
        self.canSwitchCamera = canSwitchCamera
        self.hasNegotiatedVideo = hasNegotiatedVideo
        self.canHold = canHold
        self.canResume = canResume
        self.showsDialpad = showsDialpad
        self.showsRaiseHand = showsRaiseHand
    }
}

struct ControlAction: Identifiable, Equatable {
    enum Style: Equatable {
        case normal
        case active
        case destructive
    }

    let intent: CallControlIntent
    let systemImage: String
    let accessibilityLabel: String
    let accessibilityValue: String?
    let isOn: Bool?
    let style: Style
    let isEnabled: Bool
    /// A tap opens a list of choices instead of acting right away.
    let opensChoices: Bool

    init(intent: CallControlIntent,
         systemImage: String,
         accessibilityLabel: String,
         accessibilityValue: String? = nil,
         isOn: Bool? = nil,
         style: Style = .normal,
         isEnabled: Bool = true,
         opensChoices: Bool = false) {
        self.intent = intent
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityValue = accessibilityValue
        self.isOn = isOn
        self.style = style
        self.isEnabled = isEnabled
        self.opensChoices = opensChoices
    }

    var id: CallControlIntent { intent }
}

enum CallControlsLayout {

    struct Context {
        let model: CallControlsModel
        let canMinimize: Bool
        let canAddParticipant: Bool
        let isHandRaised: Bool
        let showsFullVideo: Bool?
        var audioOutputs: AudioOutputState = .idle
    }

    struct Plan: Equatable {
        let primary: [ControlAction]
        let more: [ControlAction]
        let minimize: ControlAction?
        let raiseHand: ControlAction?
    }

    static func plan(_ context: Context) -> Plan {
        let model = context.model

        let mic = ControlAction(
            intent: .toggleMic,
            systemImage: model.isAudioMuted ? "mic.slash.fill" : "mic.fill",
            accessibilityLabel: model.isAudioMuted
                ? L10n.Calls.unmuteAudio : L10n.Calls.muteAudio,
            style: model.isAudioMuted ? .active : .normal,
            isEnabled: model.canToggleMedia)

        let cameraTurnedOff = model.isVideoMuted && model.hasNegotiatedVideo
        let camera = ControlAction(
            intent: .toggleCamera,
            systemImage: cameraTurnedOff ? "video.slash.fill" : "video.fill",
            accessibilityLabel: model.isVideoMuted
                ? L10n.Accessibility.Calls.Default.toggleVideo
                : L10n.Accessibility.Calls.Alter.toggleVideo,
            style: cameraTurnedOff ? .active : .normal,
            isEnabled: model.canToggleMedia)

        let hangUp = ControlAction(
            intent: .hangUp,
            systemImage: "phone.down.fill",
            accessibilityLabel: L10n.Accessibility.Calls.Default.endCall,
            style: .destructive)

        let minimize: ControlAction? = context.canMinimize
            ? ControlAction(intent: .minimize,
                            systemImage: "arrow.down.right.and.arrow.up.left",
                            accessibilityLabel: L10n.Calls.minimize)
            : nil

        let fullVideo: ControlAction? = context.showsFullVideo.map { showsFullVideo in
            ControlAction(intent: .toggleFullVideo,
                          systemImage: "aspectratio",
                          accessibilityLabel: L10n.Calls.showFullVideo,
                          isOn: showsFullVideo)
        }

        let raiseHand: ControlAction? = model.showsRaiseHand
            ? raiseHandAction(isRaised: context.isHandRaised)
            : nil

        let addParticipant: ControlAction? = context.canAddParticipant
            ? ControlAction(intent: .addParticipant,
                            systemImage: "person.fill.badge.plus",
                            accessibilityLabel: L10n.Accessibility.Calls.Default.addParticipant)
            : nil

        var sip: [ControlAction] = []
        if model.showsDialpad {
            let dialpad = ControlAction(
                intent: .showDialpad,
                systemImage: "circle.grid.3x3.fill",
                accessibilityLabel: L10n.Smartlist.dialpad)
            sip = [holdAction(model), dialpad]
        }

        let more = [fullVideo, addParticipant].compactMap { $0 } + sip
        // Flip is useless while the camera is off, so its slot becomes the
        // audio output shortcut when there is more than one output.
        let outputs = context.audioOutputs
        let slot = model.isVideoMuted && outputs.available.count > 1
            ? audioOutputAction(outputs)
            : flipCameraAction(isEnabled: model.canSwitchCamera)
        let primary = [mic, camera, slot, hangUp]
        return Plan(primary: primary, more: more,
                    minimize: minimize, raiseHand: raiseHand)
    }

    private static func raiseHandAction(isRaised: Bool) -> ControlAction {
        ControlAction(
            intent: .toggleRaiseHand,
            systemImage: isRaised ? "hand.raised.fill" : "hand.raised",
            accessibilityLabel: isRaised
                ? L10n.Accessibility.Calls.Alter.raiseHand
                : L10n.Accessibility.Calls.Default.raiseHand,
            style: isRaised ? .active : .normal)
    }

    private static func audioOutputAction(_ state: AudioOutputState) -> ControlAction {
        let current = state.current ?? .speaker
        return ControlAction(intent: .audioOutput,
                             systemImage: current.buttonSystemImage,
                             accessibilityLabel: L10n.Calls.audioOutput,
                             accessibilityValue: current.displayName,
                             style: state.isDefault ? .normal : .active,
                             opensChoices: state.toggleTarget == nil)
    }

    private static func flipCameraAction(isEnabled: Bool) -> ControlAction {
        ControlAction(intent: .flipCamera,
                      systemImage: "arrow.triangle.2.circlepath",
                      accessibilityLabel: L10n.Accessibility.Calls.Default.switchCamera,
                      isEnabled: isEnabled)
    }

    private static func holdAction(_ model: CallControlsModel) -> ControlAction {
        ControlAction(
            intent: .toggleHold,
            systemImage: "pause.fill",
            accessibilityLabel: L10n.Calls.hold,
            isOn: model.canResume,
            isEnabled: model.canHold || model.canResume)
    }
}

extension AudioOutputState {
    /// With exactly two outputs, the call bar's audio button switches to the other one.
    var toggleTarget: AudioOutput? {
        available.count == 2 ? available.first { $0 != current } : nil
    }
}
