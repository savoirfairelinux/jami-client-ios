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
import AVFoundation
import Combine
@testable import Ring

/// Lists and routes like libjami's iOS audio layer: the speaker override
/// wins, then the chosen output, then a wired headset, a Bluetooth headset
/// and the earpiece. Choosing the earpiece keeps Bluetooth headsets listed.
private final class FakeCallAudioRoute: CallAudioRoute {
    var hasReceiver = true
    var wiredConnected = false
    var bluetooth: String?
    private(set) var selections: [String?] = []
    private var chosen: String?

    func outputs() -> [String] {
        var outputs: [String] = []
        if hasReceiver && !wiredConnected { outputs.append("receiver") }
        outputs.append("speaker")
        if wiredConnected { outputs.append("headphones") }
        if let bluetooth = bluetooth { outputs.append(bluetooth) }
        return outputs
    }

    func currentOutput() -> String? {
        if chosen == "speaker" { return "speaker" }
        if chosen == "receiver", hasReceiver, !wiredConnected { return "receiver" }
        if let bluetooth = bluetooth, chosen == bluetooth { return bluetooth }
        if wiredConnected { return "headphones" }
        if let bluetooth = bluetooth { return bluetooth }
        return hasReceiver ? "receiver" : "speaker"
    }

    func select(_ output: String?) {
        selections.append(output)
        chosen = output
    }

    private(set) var session: [String] = []
    func setSessionManaged(_ managed: Bool) { session.append(managed ? "managed" : "unmanaged") }
    func setSessionActive(_ active: Bool) { session.append(active ? "active" : "inactive") }
}

final class AudioServiceTests: XCTestCase {

    private var route: FakeCallAudioRoute!
    private var notificationCenter: NotificationCenter!
    private var service: AudioService!
    private var state = AudioOutputState.idle
    private var cancellable: AnyCancellable?
    private let philips = "Philips SHQ6500"
    private let philipsOutput = AudioOutput.bluetooth(name: "Philips SHQ6500")

    override func setUp() {
        super.setUp()
        route = FakeCallAudioRoute()
        notificationCenter = NotificationCenter()
        service = AudioService(route: route, notificationCenter: notificationCenter)
        cancellable = service.outputState.sink { [weak self] in self?.state = $0 }
    }

    override func tearDown() {
        cancellable = nil
        service = nil
        super.tearDown()
    }

    private func startCall(video: Bool) {
        service.prepareForCall(hasVideo: video)
        service.callKitActivated(callHasVideo: video)
        service.waitUntilIdle()
    }

    private func perform(_ action: (AudioService) -> Void) {
        action(service)
        service.waitUntilIdle()
    }

    func testCallsStartOnTheirDefaultOutput() {
        startCall(video: false)
        XCTAssertEqual(state.current, .iPhone)
        XCTAssertTrue(state.isDefault)

        perform { $0.callKitDeactivated() }
        startCall(video: true)
        XCTAssertEqual(state.current, .speaker)
        XCTAssertTrue(state.isDefault)
    }

    func testSpeakerCanReturnToConnectedHeadset() {
        route.bluetooth = philips
        startCall(video: false)
        XCTAssertEqual(state.current, philipsOutput)

        perform { $0.select(.speaker) }
        XCTAssertEqual(state.current, .speaker)
        XCTAssertFalse(state.isDefault)

        perform { $0.select(philipsOutput) }
        XCTAssertEqual(state.current, philipsOutput)
    }

    func testEarpieceWithBluetoothKeepsHeadsetOffered() {
        route.bluetooth = philips
        startCall(video: false)

        perform { $0.select(.iPhone) }
        XCTAssertEqual(state.current, .iPhone)
        XCTAssertEqual(state.available, [.iPhone, .speaker, philipsOutput])
        XCTAssertFalse(state.isDefault)

        perform { $0.select(philipsOutput) }
        XCTAssertEqual(state.current, philipsOutput)
    }

    func testVideoCallCanUseEarpieceAndSpeaker() {
        startCall(video: true)

        perform { $0.select(.iPhone) }
        XCTAssertEqual(state.current, .iPhone)
        XCTAssertFalse(state.isDefault)

        perform { $0.select(.speaker) }
        XCTAssertEqual(state.current, .speaker)
        XCTAssertTrue(state.isDefault)
    }

    func testCameraOnMovesAudioCallFromEarpieceOnce() {
        startCall(video: false)

        perform { $0.cameraTurnedOn() }
        XCTAssertEqual(state.current, .speaker)
        XCTAssertTrue(state.isDefault)

        perform { $0.select(.iPhone) }
        perform { $0.cameraTurnedOn() }
        XCTAssertEqual(state.current, .iPhone, "a later choice is kept")
    }

    func testVideoCallKeepsConnectedHeadset() {
        route.bluetooth = philips
        startCall(video: true)

        XCTAssertEqual(state.current, philipsOutput)
        XCTAssertTrue(state.isDefault)
    }

    func testCameraOnKeepsHeadset() {
        route.bluetooth = philips
        startCall(video: false)

        perform { $0.cameraTurnedOn() }

        XCTAssertEqual(state.current, philipsOutput)
    }

    func testRouteChangesOutsideTheAppAreFollowed() {
        route.bluetooth = philips
        startCall(video: false)

        route.bluetooth = nil
        notificationCenter.post(name: AVAudioSession.routeChangeNotification, object: nil)
        service.waitUntilIdle()

        XCTAssertEqual(state.current, .iPhone)
        XCTAssertEqual(state.available, [.iPhone, .speaker])
    }

    func testSecondCallKeepsCurrentRouting() {
        startCall(video: false)
        perform { $0.select(.speaker) }

        service.prepareForCall(hasVideo: true)

        XCTAssertEqual(route.selections, [nil, "speaker"])
        XCTAssertEqual(state.current, .speaker)
    }

    func testCallKitDrivesTheSessionUntilCallsEnd() {
        startCall(video: false)
        perform { $0.callKitDeactivated() }
        perform { $0.callsEnded() }

        XCTAssertEqual(route.session, ["managed", "active", "inactive", "unmanaged"])
    }

    func testEndingTheCallDropsTheChoice() {
        startCall(video: false)
        perform { $0.select(.speaker) }

        perform { $0.callKitDeactivated() }

        XCTAssertEqual(route.selections.last, .some(nil))
        XCTAssertEqual(state, .idle)
    }
}
