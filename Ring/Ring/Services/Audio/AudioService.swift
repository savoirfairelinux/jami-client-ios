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
import UIKit

struct AudioRouteState: Sendable, Equatable {
    let speakerActive: Bool
    let bluetoothConnected: Bool
    let headphonesConnected: Bool
    /// Whether the session is set up for call audio. Before that, it only
    /// plays the ringback, and its route is not the call's.
    let callAudio: Bool
}

struct AudioOutputState: Equatable, Sendable {
    var available: [AudioOutput]
    var current: AudioOutput?
    /// Whether audio is where the call put it, not where the user moved it.
    var isDefault = true

    /// With exactly two outputs, a tap switches to the other one.
    var toggleTarget: AudioOutput? {
        available.count == 2 ? available.first { $0 != current } : nil
    }

    static let idle = AudioOutputState(available: [], current: nil)
}

final class AudioService {

    private let audio: LibJamiAudioAPI
    private let currentRoute: () -> AudioRouteState
    private let hasReceiver: Bool
    private let bluetoothName: (String) -> String?
    private let stateSubject = CurrentValueSubject<AudioOutputState, Never>(.idle)
    private let routeQueue: DispatchQueue

    // Confined to `routeQueue`.
    private var inCall = false
    private var callHasVideo = false
    /// The user's choice of output, kept until a device connects or disconnects.
    private var userRoute: String?
    private var sentRoute = AudioRoute.system.rawValue
    /// The headsets last seen, to tell device changes from other route changes.
    private var headsets: AudioRouteState

    /// Emits on an unspecified queue; receive on main before binding to the UI.
    var outputState: AnyPublisher<AudioOutputState, Never> {
        stateSubject.removeDuplicates().eraseToAnyPublisher()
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
         hasReceiver: Bool = UIDevice.current.userInterfaceIdiom == .phone,
         bluetoothName: @escaping (String) -> String? = AudioService.systemBluetoothName,
         routeQueue: DispatchQueue = DispatchQueue(label: "com.savoirfairelinux.jami.audio.route")) {
        self.audio = audio
        self.currentRoute = currentRoute
        self.hasReceiver = hasReceiver
        self.bluetoothName = bluetoothName
        self.routeQueue = routeQueue
        headsets = currentRoute()
    }

    func callKitActivated() {
        routeQueue.sync {
            inCall = true
            applyDefaultRoute()
            publish(currentRoute())
        }
    }

    /// libjami keeps the route across calls until it is cleared.
    func callKitDeactivated() {
        routeQueue.sync {
            inCall = false
            userRoute = nil
            send(AudioRoute.system.rawValue)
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

    func select(_ output: AudioOutput) {
        routeQueue.sync {
            userRoute = output.outputKey
            send(output.outputKey)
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
            sentRoute = AudioRoute.system.rawValue
        }
        publish(current)
        applyDefaultRoute()
    }

    /// Calls with video use the speaker unless a headset takes them.
    private func applyDefaultRoute() {
        guard inCall, userRoute == nil else { return }
        let current = currentRoute()
        let route = AudioRoutePolicy.route(bluetoothConnected: current.bluetoothConnected,
                                           headphonesConnected: current.headphonesConnected,
                                           prefersSpeaker: callHasVideo)
        if route.rawValue != sentRoute {
            send(route.rawValue)
        }
    }

    private func publish(_ route: AudioRouteState) {
        // The ringback's session lists neither the call's headsets nor its route.
        guard inCall, route.callAudio else {
            stateSubject.send(.idle)
            return
        }
        let outputs = audio.outputs()
        let all = outputs.names.map { AudioOutput(outputKey: $0, bluetoothName: bluetoothName) }
        let current = outputs.currentIndex.flatMap { all[$0] }
        // libjami lists the earpiece on devices without one too.
        stateSubject.send(AudioOutputState(available: all.compactMap { $0 }.filter { hasReceiver || $0 != .iPhone },
                                           current: current,
                                           isDefault: userRoute == nil))
    }

    private func send(_ route: String) {
        sentRoute = route
        audio.setCallAudioRoute(route)
        publish(currentRoute())
    }

    /// libjami names a Bluetooth headset by the UID of its input.
    static func systemBluetoothName(id: String) -> String? {
        let session = AVAudioSession.sharedInstance()
        let ports = (session.availableInputs ?? []) + session.currentRoute.inputs
        return ports.first { $0.uid == id }?.portName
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
