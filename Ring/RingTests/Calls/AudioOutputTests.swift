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

/// Port kinds and names follow what iOS 27 reported on an iPhone 14 Pro.
final class AudioOutputTests: XCTestCase {

    private let philips = AudioOutput.bluetooth(id: "philips-in", name: "Philips SHQ6500")

    func testLibjamiNamesMapToOutputs() {
        let names = ["receiver", "speaker", "headphones", "bluetooth:philips-in"]
        let outputs = names.map {
            AudioOutput(daemonName: $0) { $0 == "philips-in" ? "Philips SHQ6500" : nil }
        }
        XCTAssertEqual(outputs, [.iPhone, .speaker, .wired, philips])
        XCTAssertEqual(outputs.map(\.daemonName), names)
    }

    func testDefaultOutputFollowsCallTypeAndHeadsets() {
        let phone: [AudioOutput] = [.iPhone, .speaker]
        XCTAssertTrue(AudioOutputs.isDefault(.iPhone, among: phone, callHasVideo: false))
        XCTAssertFalse(AudioOutputs.isDefault(.speaker, among: phone, callHasVideo: false))
        XCTAssertTrue(AudioOutputs.isDefault(.speaker, among: phone, callHasVideo: true))
        XCTAssertFalse(AudioOutputs.isDefault(.iPhone, among: phone, callHasVideo: true))
        XCTAssertTrue(AudioOutputs.isDefault(.speaker, among: [.speaker], callHasVideo: false),
                      "iPad has no earpiece")

        let withHeadset = phone + [philips]
        XCTAssertTrue(AudioOutputs.isDefault(philips, among: withHeadset, callHasVideo: true))
        XCTAssertFalse(AudioOutputs.isDefault(.speaker, among: withHeadset, callHasVideo: true))
    }

    func testTapSwitchesOnlyBetweenTwoOutputs() {
        XCTAssertEqual(AudioOutputs.toggleTarget(from: .iPhone, among: [.iPhone, .speaker]), .speaker)
        XCTAssertEqual(AudioOutputs.toggleTarget(from: .speaker, among: [.speaker, .wired]), .wired)
        XCTAssertNil(AudioOutputs.toggleTarget(from: .iPhone, among: [.iPhone, .speaker, philips]))
    }
}
