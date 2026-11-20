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

/// Call audio routes. Raw values are libjami's setCallAudioRoute names.
enum AudioRoute: String, Sendable {
    case builtinSpeaker = "speaker"
    /// iOS routes the call: a connected headset, otherwise the earpiece.
    case system = ""
}

/// A place the user can send call audio to.
enum AudioOutput: Hashable, Sendable {
    case iPhone
    case speaker
    case wired
    case bluetooth(id: String, name: String)

    /// libjami names a Bluetooth headset by the UID of its input;
    /// `bluetoothName` gives the headset's name for that UID.
    init?(outputKey: String, bluetoothName: (String) -> String?) {
        switch outputKey {
        case "receiver": self = .iPhone
        case AudioRoute.builtinSpeaker.rawValue: self = .speaker
        case "headphones": self = .wired
        default:
            guard outputKey.hasPrefix(Self.bluetoothPrefix) else { return nil }
            let id = String(outputKey.dropFirst(Self.bluetoothPrefix.count))
            self = .bluetooth(id: id, name: bluetoothName(id) ?? "")
        }
    }

    /// The key libjami lists the output by, and that setCallAudioRoute takes.
    var outputKey: String {
        switch self {
        case .iPhone: return "receiver"
        case .speaker: return AudioRoute.builtinSpeaker.rawValue
        case .wired: return "headphones"
        case let .bluetooth(id, _): return Self.bluetoothPrefix + id
        }
    }

    private static let bluetoothPrefix = "bluetooth:"
}

/// The one place audio-route policy lives.
enum AudioRoutePolicy {

    /// A connected headset always wins; otherwise the speaker when preferred
    /// (calls with video).
    static func route(bluetoothConnected: Bool, headphonesConnected: Bool,
                      prefersSpeaker: Bool) -> AudioRoute {
        if bluetoothConnected || headphonesConnected { return .system }
        return prefersSpeaker ? .builtinSpeaker : .system
    }
}
