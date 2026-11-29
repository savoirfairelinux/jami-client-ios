/*
 * Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

import XCTest
import Combine
@testable import Ring

final class AudioRoutePolicyTests: XCTestCase {

    func testConnectedHeadsetsTakePriorityOverSpeakerPreference() {
        XCTAssertEqual(AudioRoutePolicy.route(bluetoothConnected: true,
                                              headphonesConnected: false,
                                              prefersSpeaker: true), .system)
        XCTAssertEqual(AudioRoutePolicy.route(bluetoothConnected: false,
                                              headphonesConnected: true,
                                              prefersSpeaker: true), .system)
    }

    func testSpeakerPreferenceAppliesWithoutHeadset() {
        XCTAssertEqual(AudioRoutePolicy.route(bluetoothConnected: false,
                                              headphonesConnected: false,
                                              prefersSpeaker: true), .builtinSpeaker)
        XCTAssertEqual(AudioRoutePolicy.route(bluetoothConnected: false,
                                              headphonesConnected: false,
                                              prefersSpeaker: false), .system)
    }

    func testLibJamiRouteNamesAreStable() {
        XCTAssertEqual(AudioRoute.builtinSpeaker.rawValue, "speaker")
        XCTAssertEqual(AudioRoute.system.rawValue, "")
    }
}

final class AudioServiceTests: XCTestCase {

    private final class FakeAudioAPI: LibJamiAudioAPI {
        var outputDevices: [String] = []
        var session: [String] = []
        var names: [String] = []
        var currentIndex: Int?

        func outputs() -> LibJamiAudioOutputs {
            LibJamiAudioOutputs(names: names, currentIndex: currentIndex)
        }

        func setCallAudioRoute(_ output: String) {
            outputDevices.append(output)
        }

        func setCallAudioSessionManaged(_ managed: Bool) {
            session.append(managed ? "managed" : "unmanaged")
        }

        func setCallAudioSessionActive(_ active: Bool) {
            session.append(active ? "active" : "inactive")
        }

        func setAudioInputDevice(_ index: Int) {}
    }

    private final class Route {
        var state = AudioRouteState(speakerActive: false,
                                    bluetoothConnected: false,
                                    headphonesConnected: false, callAudio: true)
    }

    private let api = FakeAudioAPI()
    private let route = Route()
    private let queue = DispatchQueue(label: "AudioServiceTests")
    private var service: AudioService!
    private var state = AudioOutputState.idle
    private var cancellable: AnyCancellable?

    override func setUp() {
        super.setUp()
        makeService(hasReceiver: true)
    }

    private func makeService(hasReceiver: Bool) {
        let route = self.route
        service = AudioService(audio: api, currentRoute: { route.state }, hasReceiver: hasReceiver,
                               bluetoothName: { $0 == "aa" ? "AirPods" : nil }, routeQueue: queue)
        cancellable = service.outputState.sink { [weak self] in self?.state = $0 }
    }

    private func routeChanged() {
        service.audioDevicesChanged()
        queue.sync {}
    }

    private func startCall() {
        service.prepareForCall()
        service.callKitActivated()
    }

    func testManagedSessionLifecycle() {
        service.prepareForCall()
        startCall()
        service.callKitActivated()
        service.callKitDeactivated()
        service.callKitActivated()
        service.callsEnded()
        service.callsEnded()

        XCTAssertEqual(api.session, ["managed", "active", "inactive", "active", "inactive", "unmanaged"])
    }

    func testEndBeforeActivation() {
        service.prepareForCall()
        service.callVideoChanged(true)
        service.callsEnded()
        service.callKitActivated()
        routeChanged()

        XCTAssertEqual(api.session, ["managed", "unmanaged"])
        XCTAssertTrue(api.outputDevices.isEmpty)
        XCTAssertEqual(state, .idle)
    }

    func testOutputsAreListedAsLibJamiReportsThem() {
        api.names = ["receiver", "speaker", "usb", "bluetooth:aa"]
        api.currentIndex = 3
        makeService(hasReceiver: false)

        startCall()

        let airPods = AudioOutput.bluetooth(id: "aa", name: "AirPods")
        XCTAssertEqual(state.available, [.speaker, airPods],
                       "no earpiece without a receiver, and no output of an unknown kind")
        XCTAssertEqual(state.current, airPods)
    }

    func testSelectingAnOutputSendsItsLibJamiName() {
        startCall()
        service.select(.speaker)
        service.select(.bluetooth(id: "aa", name: "AirPods"))

        XCTAssertEqual(api.outputDevices, ["speaker", "bluetooth:aa"])
    }

    func testAudioCallLeavesTheRouteToTheSystem() {
        startCall()

        XCTAssertEqual(api.outputDevices, [],
                       "iOS settings such as Call Audio Routing must not be overridden")
    }

    func testInterruptionKeepsTheSelectedHeadset() {
        startCall()
        service.select(.bluetooth(id: "aa", name: "AirPods"))
        service.callKitDeactivated()
        XCTAssertEqual(state, .idle)
        service.callKitActivated()

        XCTAssertEqual(api.outputDevices, ["bluetooth:aa"])
        XCTAssertFalse(state.isDefault)
    }

    func testRedialAfterBluetoothDoesNotReuseTheHeadset() {
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)
        startCall()
        service.select(.bluetooth(id: "aa", name: "AirPods"))
        service.callsEnded()

        // No route notification while the app was suspended.
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: true)
        startCall()

        XCTAssertEqual(api.outputDevices, ["bluetooth:aa", AudioRoute.system.rawValue])
        XCTAssertTrue(state.isDefault)
    }

    func testVideoCallKeepsConnectedHeadset() {
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)

        service.callVideoChanged(true)
        startCall()

        XCTAssertEqual(api.outputDevices, [])
    }

    func testVideoCallWithoutHeadsetUsesSpeakerUntilTheCallEnds() {
        service.callVideoChanged(true)
        startCall()
        service.callKitDeactivated()
        service.callsEnded()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.system.rawValue],
                       "the route is cleared when the call ends")
    }

    func testVideoCallMovesToSpeakerWhenHeadsetDisconnects() {
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)
        service.callVideoChanged(true)
        startCall()

        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue])
    }

    func testVideoEndingReturnsToSystemRoute() {
        service.callVideoChanged(true)
        startCall()

        service.callVideoChanged(false)

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.system.rawValue])
    }

    func testOutputsAreOfferedOnlyWhileCallAudioRuns() {
        api.names = ["receiver", "speaker"]
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: false)
        startCall()
        XCTAssertEqual(state, .idle, "the ringback's session does not list the call's outputs")

        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()
        XCTAssertEqual(state.available, [.iPhone, .speaker])

        service.callKitDeactivated()
        XCTAssertEqual(state, .idle, "an ended call's outputs are not shown on the next call")
    }

    func testUserChoiceIsKeptUntilADeviceChanges() {
        service.callVideoChanged(true)
        startCall()
        service.select(.iPhone)

        routeChanged()
        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue, "receiver"])
        XCTAssertFalse(state.isDefault)

        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()
        XCTAssertEqual(api.outputDevices.last, AudioRoute.builtinSpeaker.rawValue,
                       "after a device change the call goes back to its default")
        XCTAssertTrue(state.isDefault)
    }
}
