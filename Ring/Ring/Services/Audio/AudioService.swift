/*
 * Copyright (C) 2017-2026 Savoir-faire Linux Inc.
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
import AVFoundation
import Combine

struct AudioRouteState: Sendable, Equatable {
    let speakerActive: Bool
    let bluetoothConnected: Bool
    let headphonesConnected: Bool
    /// Whether the session is set up for call audio. Before that, libjami
    /// plays the ringback through the loudspeaker.
    let callAudio: Bool
}

final class AudioService {

    private let audio: LibJamiAudioAPI
    private let currentRoute: () -> AudioRouteState
    private let speakerActiveSubject = CurrentValueSubject<Bool, Never>(false)
    private let routeQueue: DispatchQueue

    // Confined to `routeQueue`.
    private var inCall = false
    private var callHasVideo = false
    /// The user's speaker choice, kept until a device connects or disconnects.
    private var userRoute: AudioRoute?
    private var sentRoute = AudioRoute.system
    /// The headsets last seen, to tell device changes from other route changes.
    private var headsets: AudioRouteState

    /// Emits on an unspecified queue; receive on main before binding to the UI.
    var speakerActive: AnyPublisher<Bool, Never> {
        speakerActiveSubject.removeDuplicates().eraseToAnyPublisher()
    }

    convenience init(audioAdapter: AudioAdapter = AudioAdapter()) {
        self.init(audio: LibJamiAudioClient(adapter: audioAdapter))
        AudioAdapter.delegate = self
    }

    convenience init(audio: LibJamiAudioAPI) {
        self.init(audio: audio, currentRoute: { AudioService.systemRouteState() })
    }

    init(audio: LibJamiAudioAPI,
         currentRoute: @escaping () -> AudioRouteState,
         routeQueue: DispatchQueue = DispatchQueue(label: "com.savoirfairelinux.jami.audio.route")) {
        self.audio = audio
        self.currentRoute = currentRoute
        self.routeQueue = routeQueue
        headsets = currentRoute()
        publishSpeaker(headsets)
    }

    func callKitActivated() {
        routeQueue.sync {
            inCall = true
            applyDefaultRoute()
        }
    }

    /// libjami keeps the route across calls until it is cleared.
    func callKitDeactivated() {
        routeQueue.sync {
            inCall = false
            userRoute = nil
            select(.system)
        }
    }

    /// Whether the call has video, sent or received.
    func callVideoChanged(_ hasVideo: Bool) {
        routeQueue.sync {
            guard hasVideo != callHasVideo else { return }
            callHasVideo = hasVideo
            applyDefaultRoute()
        }
    }

    func toggleSpeaker() {
        routeQueue.sync {
            // Turning the speaker on overrides a connected headset; turning it
            // off returns to the headset, or to the earpiece without one.
            let route: AudioRoute = speakerActiveSubject.value ? .system : .builtinSpeaker
            userRoute = route
            select(route)
        }
    }

    // MARK: - Route queue

    private func routeChanged() {
        let current = currentRoute()
        // The speaker hides headsets; iOS leaves it when a device comes or goes.
        if !current.speakerActive,
           current.bluetoothConnected != headsets.bluetoothConnected
            || current.headphonesConnected != headsets.headphonesConnected {
            // A device connected or disconnected, or a headset cannot take
            // the call (A2DP only): libjami dropped its route and iOS chose.
            headsets = current
            userRoute = nil
            sentRoute = .system
        }
        publishSpeaker(current)
        applyDefaultRoute()
    }

    /// Calls with video use the speaker unless a headset takes them.
    private func applyDefaultRoute() {
        guard inCall, userRoute == nil else { return }
        let current = currentRoute()
        let route = AudioRoutePolicy.route(bluetoothConnected: current.bluetoothConnected,
                                           headphonesConnected: current.headphonesConnected,
                                           prefersSpeaker: callHasVideo)
        if route != sentRoute {
            select(route)
        }
    }

    /// The actual route only describes the call once call audio runs.
    private func publishSpeaker(_ route: AudioRouteState) {
        speakerActiveSubject.send(route.callAudio ? route.speakerActive : sentRoute == .builtinSpeaker)
    }

    private func select(_ route: AudioRoute) {
        sentRoute = route
        audio.setCallAudioRoute(route.rawValue)
        speakerActiveSubject.send(route == .builtinSpeaker)
    }

    private static func systemRouteState() -> AudioRouteState {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs
        return AudioRouteState(
            speakerActive: outputs.contains { $0.portType == .builtInSpeaker },
            bluetoothConnected: outputs.contains {
                [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .carAudio].contains($0.portType)
            },
            headphonesConnected: outputs.contains {
                [.headphones, .usbAudio].contains($0.portType)
            },
            callAudio: session.category == .playAndRecord
        )
    }
}

extension AudioService: AudioAdapterDelegate {

    /// libjami reports route changes after updating its own route, so a
    /// route sent from here is not dropped by libjami.
    func audioDevicesChanged() {
        routeQueue.async { [self] in routeChanged() }
    }
}
