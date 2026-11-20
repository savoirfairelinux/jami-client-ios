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
