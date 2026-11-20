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

import Foundation

/// A place the user can send call audio to.
enum AudioOutput: Hashable, Sendable {
    case iPhone
    case speaker
    case wired
    case bluetooth(id: String, name: String)

    var isHeadset: Bool {
        switch self {
        case .iPhone, .speaker: return false
        case .wired, .bluetooth: return true
        }
    }

    /// libjami lists outputs by these names, a Bluetooth headset by the UID of
    /// its input. `bluetoothName` gives the headset's name for that UID.
    init(daemonName: String, bluetoothName: (String) -> String? = { _ in nil }) {
        switch daemonName {
        case "receiver": self = .iPhone
        case "speaker": self = .speaker
        case "headphones": self = .wired
        default:
            let id = daemonName.hasPrefix(Self.bluetoothPrefix)
                ? String(daemonName.dropFirst(Self.bluetoothPrefix.count)) : daemonName
            self = .bluetooth(id: id, name: bluetoothName(id) ?? "")
        }
    }

    var daemonName: String {
        switch self {
        case .iPhone: return "receiver"
        case .speaker: return "speaker"
        case .wired: return "headphones"
        case let .bluetooth(id, _): return Self.bluetoothPrefix + id
        }
    }

    private static let bluetoothPrefix = "bluetooth:"
}

enum AudioOutputs {

    /// Whether `output` is where the call would go without the user's
    /// choice: a headset when one is connected, otherwise the earpiece
    /// for audio calls and the speaker for video calls or on iPad.
    static func isDefault(_ output: AudioOutput,
                          among available: [AudioOutput],
                          callHasVideo: Bool) -> Bool {
        if output.isHeadset { return true }
        if available.contains(where: \.isHeadset) { return false }
        let builtIn: AudioOutput = callHasVideo || !available.contains(.iPhone)
            ? .speaker : .iPhone
        return output == builtIn
    }

    /// With exactly two outputs a tap switches to the other one; with
    /// more, the user picks from the list.
    static func toggleTarget(from current: AudioOutput?,
                             among available: [AudioOutput]) -> AudioOutput? {
        guard available.count == 2 else { return nil }
        return available.first { $0 != current }
    }
}
