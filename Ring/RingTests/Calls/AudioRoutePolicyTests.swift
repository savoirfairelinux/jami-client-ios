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

        func setCallAudioRoute(_ output: String) {
            outputDevices.append(output)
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

    override func setUp() {
        super.setUp()
        let route = self.route
        service = AudioService(audio: api, currentRoute: { route.state }, routeQueue: queue)
    }

    private func routeChanged() {
        service.audioDevicesChanged()
        queue.sync {}
    }

    func testToggleSpeakerTurnsSpeakerOnThenReturnsToSystemRoute() {
        service.toggleSpeaker()
        service.toggleSpeaker()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.system.rawValue])
    }

    func testToggleSpeakerOverridesConnectedHeadset() {
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)

        service.toggleSpeaker()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue],
                       "an explicit user action must override automatic headset routing")
    }

    func testAudioCallLeavesTheRouteToTheSystem() {
        service.callKitActivated()

        XCTAssertEqual(api.outputDevices, [],
                       "iOS settings such as Call Audio Routing must not be overridden")
    }

    func testVideoCallKeepsConnectedHeadset() {
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)

        service.callVideoChanged(true)
        service.callKitActivated()

        XCTAssertEqual(api.outputDevices, [])
    }

    func testVideoCallWithoutHeadsetUsesSpeakerUntilTheCallEnds() {
        service.callVideoChanged(true)
        service.callKitActivated()
        service.callKitDeactivated()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.system.rawValue],
                       "the route is cleared when the call ends")
    }

    func testVideoCallMovesToSpeakerWhenHeadsetDisconnects() {
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)
        service.callVideoChanged(true)
        service.callKitActivated()

        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue])
    }

    func testVideoEndingReturnsToSystemRoute() {
        service.callVideoChanged(true)
        service.callKitActivated()

        service.callVideoChanged(false)

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.system.rawValue])
    }

    func testSpeakerShowsTheChosenRouteBeforeCallAudioStarts() {
        service.callKitActivated()
        route.state = AudioRouteState(speakerActive: true, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: false)
        routeChanged()

        service.toggleSpeaker()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue],
                       "the ringback's loudspeaker is not the call's route")
    }

    func testHeadsetPluggedInBeforeCallAudioTurnsTheSpeakerOff() {
        route.state = AudioRouteState(speakerActive: true, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: false)
        service.callVideoChanged(true)
        service.callKitActivated()

        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: true, callAudio: false)
        routeChanged()
        service.toggleSpeaker()

        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.builtinSpeaker.rawValue],
                       "the button shows the speaker off once the headset takes the call")
    }

    func testUserChoiceIsKeptUntilADeviceChanges() {
        service.callVideoChanged(true)
        service.callKitActivated()
        service.toggleSpeaker()

        routeChanged()
        XCTAssertEqual(api.outputDevices, [AudioRoute.builtinSpeaker.rawValue,
                                           AudioRoute.system.rawValue])

        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: true,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()
        route.state = AudioRouteState(speakerActive: false, bluetoothConnected: false,
                                      headphonesConnected: false, callAudio: true)
        routeChanged()
        XCTAssertEqual(api.outputDevices.last, AudioRoute.builtinSpeaker.rawValue,
                       "after a device change the call goes back to its default")
    }
}
