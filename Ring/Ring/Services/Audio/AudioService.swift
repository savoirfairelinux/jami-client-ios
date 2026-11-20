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

struct AudioOutputState: Equatable, Sendable {
    var available: [AudioOutput]
    var current: AudioOutput?
    /// Whether `current` is where the call goes without the user's choice.
    var isDefault: Bool

    static let idle = AudioOutputState(available: [], current: nil, isDefault: true)
}

/// Call routing as libjami exposes it. libjami owns the audio session and
/// lists the outputs by name.
protocol CallAudioRoute: AnyObject {
    func outputs() -> [String]
    /// The output in use during call audio.
    func currentOutput() -> String?
    /// Routes call audio to an output until changed; nil leaves the route
    /// to the system.
    func select(_ output: String?)
}

final class AudioService {

    private let route: CallAudioRoute
    private let notificationCenter: NotificationCenter
    private let queue = DispatchQueue(label: "com.savoirfairelinux.jami.audio.route")
    private let stateSubject = CurrentValueSubject<AudioOutputState, Never>(.idle)
    private var observer: NSObjectProtocol?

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

    convenience init() {
        self.init(route: DaemonCallAudioRoute(), notificationCenter: .default)
    }

    init(route: CallAudioRoute, notificationCenter: NotificationCenter) {
        self.route = route
        self.notificationCenter = notificationCenter
        observer = notificationCenter.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.queue.async { self?.refresh() }
        }
    }

    deinit {
        if let observer = observer {
            notificationCenter.removeObserver(observer)
        }
    }

    /// Called before call audio starts. Video calls start on the speaker
    /// unless a headset is connected; otherwise iOS picks the route,
    /// honoring connected headsets and the Call Audio Routing setting.
    func prepareForCall(hasVideo: Bool) {
        queue.sync {
            guard !inCall else { return }
            callHasVideo = hasVideo
            let headset = route.outputs().contains { AudioOutput(daemonName: $0).isHeadset }
            route.select(hasVideo && !headset ? AudioOutput.speaker.daemonName : nil)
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
            route.select(nil)
            stateSubject.send(.idle)
        }
    }

    /// An audio call turned its camera on: it now defaults to the speaker
    /// and leaves the earpiece once. Headsets and later choices stay.
    func cameraTurnedOn() {
        queue.async { [self] in
            guard inCall, !callHasVideo else { return }
            callHasVideo = true
            if currentState().current == .iPhone {
                apply(.speaker)
            } else {
                refresh()
            }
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

    /// Waits for queued routing work; for tests.
    func waitUntilIdle() {
        queue.sync {}
    }

    // MARK: - Queue-confined

    private func apply(_ output: AudioOutput) {
        route.select(output.daemonName)
        refresh()
    }

    private func refresh() {
        guard inCall else { return }
        stateSubject.send(currentState())
    }

    private func currentState() -> AudioOutputState {
        let available = route.outputs().map(AudioOutput.init(daemonName:))
        let current = route.currentOutput().map(AudioOutput.init(daemonName:))
        let isDefault = current.map {
            AudioOutputs.isDefault($0, among: available, callHasVideo: callHasVideo)
        } ?? true
        return AudioOutputState(available: available, current: current, isDefault: isDefault)
    }
}

final class DaemonCallAudioRoute: CallAudioRoute {

    private let adapter = AudioAdapter()

    func outputs() -> [String] {
        adapter.audioOutputDevices()
    }

    func currentOutput() -> String? {
        let outputs = adapter.audioOutputDevices()
        let index = adapter.currentAudioOutputIndex()
        return outputs.indices.contains(index) ? outputs[index] : nil
    }

    func select(_ output: String?) {
        adapter.setCallAudioRoute(output ?? "")
    }
}
