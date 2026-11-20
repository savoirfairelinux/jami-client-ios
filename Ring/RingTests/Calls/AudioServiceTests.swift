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
private final class FakeLibJamiAudio: LibJamiAudioAPI {
    var hasReceiver = true
    var wiredConnected = false
    var bluetooth: String?
    private(set) var selections: [String?] = []
    private var chosen: String?

    func outputs() -> LibJamiAudioOutputs {
        let current = currentOutput()
        var names: [String] = []
        if (!wiredConnected && bluetooth == nil) || current == "receiver" {
            names.append("receiver")
        }
        names.append("speaker")
        if wiredConnected { names.append("headphones") }
        if let bluetooth = bluetooth { names.append(bluetooth) }
        return LibJamiAudioOutputs(names: names, currentIndex: current.flatMap { names.firstIndex(of: $0) })
    }

    private func currentOutput() -> String? {
        if chosen == "speaker" { return "speaker" }
        if chosen == "receiver", hasReceiver, !wiredConnected, bluetooth == nil { return "receiver" }
        if let bluetooth = bluetooth, chosen == bluetooth { return bluetooth }
        if wiredConnected { return "headphones" }
        if let bluetooth = bluetooth { return bluetooth }
        return hasReceiver ? "receiver" : "speaker"
    }

    func setCallAudioRoute(_ output: String?) {
        selections.append(output)
        chosen = output
    }

    func setAudioInputDevice(_ index: Int) {}
}

final class AudioServiceTests: XCTestCase {

    private var audio: FakeLibJamiAudio!
    private var service: AudioService!
    private let queue = DispatchQueue(label: "AudioServiceTests")
    private var state = AudioOutputState.idle
    private var cancellable: AnyCancellable?
    private let philips = "bluetooth:philips"
    private let philipsOutput = AudioOutput.bluetooth(id: "philips", name: "Philips SHQ6500")

    override func setUp() {
        super.setUp()
        audio = FakeLibJamiAudio()
        makeService(hasReceiver: true)
    }

    private func makeService(hasReceiver: Bool) {
        let audio = self.audio!
        service = AudioService(audio: audio, hasReceiver: hasReceiver,
                               bluetoothName: { $0 == "philips" ? "Philips SHQ6500" : nil },
                               headsetConnected: { audio.wiredConnected || audio.bluetooth != nil },
                               queue: queue)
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
        queue.sync {}
    }

    private func perform(_ action: (AudioService) -> Void) {
        action(service)
        queue.sync {}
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

    func testSpeakerToggleReturnsToConnectedHeadset() {
        audio.bluetooth = philips
        startCall(video: false)
        XCTAssertEqual(state.current, philipsOutput)

        perform { $0.toggleSpeaker() }
        XCTAssertEqual(state.current, .speaker)
        XCTAssertFalse(state.isDefault)

        perform { $0.toggleSpeaker() }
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

    func testIPadOffersNoEarpiece() {
        audio.hasReceiver = false
        makeService(hasReceiver: false)
        startCall(video: false)

        XCTAssertEqual(state.available, [.speaker])
        XCTAssertEqual(state.current, .speaker)
    }

    func testRouteChangesOutsideTheAppAreFollowed() {
        audio.bluetooth = philips
        startCall(video: false)

        audio.bluetooth = nil
        perform { $0.outputsChanged() }

        XCTAssertEqual(state.current, .iPhone)
        XCTAssertEqual(state.available, [.iPhone, .speaker])
    }

    func testSecondCallKeepsCurrentRouting() {
        startCall(video: false)
        perform { $0.select(.speaker) }

        service.prepareForCall(hasVideo: true)

        XCTAssertEqual(audio.selections, [nil, "speaker"])
        XCTAssertEqual(state.current, .speaker)
    }

    func testEndingTheCallDropsTheChoice() {
        startCall(video: false)
        perform { $0.select(.speaker) }

        perform { $0.callKitDeactivated() }

        XCTAssertEqual(audio.selections.last, .some(nil))
        XCTAssertEqual(state, .idle)
    }
}
