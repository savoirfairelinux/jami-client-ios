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

struct AudioOutputState: Equatable, Sendable {
    var available: [AudioOutput]
    var current: AudioOutput?
    /// Whether `current` is where the call goes without the user's choice.
    var isDefault: Bool

    static let idle = AudioOutputState(available: [], current: nil, isDefault: true)
}

/// Call audio routing. libjami owns the audio session and lists the
/// outputs by name.
final class AudioService {

    private let audio: LibJamiAudioAPI
    private let hasReceiver: Bool
    private let bluetoothName: (String) -> String?
    private let headsetConnected: () -> Bool
    private let queue: DispatchQueue
    private var eventSource: AudioEventSource?
    private let stateSubject = CurrentValueSubject<AudioOutputState, Never>(.idle)

    // Confined to `queue`.
    private var inCall = false
    private var callHasVideo = false

    /// Emits on an unspecified queue; receive on main before binding to the UI.
    var outputState: AnyPublisher<AudioOutputState, Never> {
        stateSubject.removeDuplicates().eraseToAnyPublisher()
    }

    /// Emits on an unspecified queue; receive on main before binding to the UI.
    var speakerActive: AnyPublisher<Bool, Never> {
        stateSubject.map { $0.current == .speaker }.removeDuplicates().eraseToAnyPublisher()
    }

    convenience init(audioAdapter: AudioAdapter = AudioAdapter()) {
        self.init(audio: LibJamiAudioClient(adapter: audioAdapter))
        let source = AudioEventSource { [weak self] in self?.outputsChanged() }
        eventSource = source
        source.attachToAdapter()
    }

    convenience init(audio: LibJamiAudioAPI) {
        self.init(audio: audio,
                  hasReceiver: UIDevice.current.userInterfaceIdiom == .phone,
                  bluetoothName: AudioService.systemBluetoothName,
                  headsetConnected: AudioService.systemHeadsetConnected)
    }

    init(audio: LibJamiAudioAPI,
         hasReceiver: Bool,
         bluetoothName: @escaping (String) -> String?,
         headsetConnected: @escaping () -> Bool,
         queue: DispatchQueue = DispatchQueue(label: "com.savoirfairelinux.jami.audio.route")) {
        self.audio = audio
        self.hasReceiver = hasReceiver
        self.bluetoothName = bluetoothName
        self.headsetConnected = headsetConnected
        self.queue = queue
    }

    /// Called before call audio starts. Video calls start on the speaker
    /// unless a headset is connected; otherwise iOS picks the route,
    /// honoring connected headsets and the Call Audio Routing setting.
    func prepareForCall(hasVideo: Bool) {
        queue.sync {
            guard !inCall else { return }
            callHasVideo = hasVideo
            audio.setCallAudioRoute(hasVideo && !headsetConnected() ? AudioOutput.speaker.daemonName : nil)
        }
    }

    func callKitActivated(callHasVideo: Bool) {
        queue.async { [self] in
            inCall = true
            self.callHasVideo = callHasVideo
            refresh()
        }
    }

    func callKitDeactivated() {
        queue.async { [self] in
            inCall = false
            audio.setCallAudioRoute(nil)
            stateSubject.send(.idle)
        }
    }

    /// Speaker on, or back to where the call would go without it: a
    /// connected headset first, otherwise the earpiece.
    func toggleSpeaker() {
        queue.async { [self] in
            let state = currentState()
            let target: AudioOutput?
            if state.current == .speaker {
                target = state.available.first(where: \.isHeadset)
                    ?? state.available.first { $0 == .iPhone }
            } else {
                target = .speaker
            }
            if let target = target {
                apply(target)
            }
        }
    }

    func select(_ output: AudioOutput) {
        queue.async { [self] in apply(output) }
    }

    /// libjami's outputs or route changed.
    func outputsChanged() {
        queue.async { [self] in refresh() }
    }

    // MARK: - Queue-confined

    private func apply(_ output: AudioOutput) {
        audio.setCallAudioRoute(output.daemonName)
        refresh()
    }

    private func refresh() {
        guard inCall else { return }
        stateSubject.send(currentState())
    }

    private func currentState() -> AudioOutputState {
        let outputs = audio.outputs()
        let all = outputs.names.map { AudioOutput(daemonName: $0, bluetoothName: bluetoothName) }
        let current = outputs.currentIndex.map { all[$0] }
        // libjami lists the earpiece on devices without one too.
        let available = all.filter { hasReceiver || $0 != .iPhone }
        let isDefault = current.map {
            AudioOutputs.isDefault($0, among: available, callHasVideo: callHasVideo)
        } ?? true
        return AudioOutputState(available: available, current: current, isDefault: isDefault)
    }

    /// libjami names a Bluetooth headset by the UID of its input.
    static func systemBluetoothName(id: String) -> String? {
        let session = AVAudioSession.sharedInstance()
        let ports = (session.availableInputs ?? []) + session.currentRoute.inputs
        return ports.first { $0.uid == id }?.portName
    }

    /// libjami lists Bluetooth headsets only once the session is set up for
    /// calls; the current route shows a connected headset in any category.
    static func systemHeadsetConnected() -> Bool {
        let headsets: [AVAudioSession.Port] = [.headphones, .usbAudio, .bluetoothA2DP,
                                               .bluetoothHFP, .bluetoothLE, .carAudio]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains {
            headsets.contains($0.portType)
        }
    }
}
