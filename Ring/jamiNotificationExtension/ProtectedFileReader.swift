/*
 *  Copyright (C) 2026 - 2026 Savoir-faire Linux Inc.
 *
 *  This program is free software; you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation; either version 3 of the License, or
 *  (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program; if not, write to the Free Software
 *  Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
 */

import Foundation

enum ProtectedFileRead: Equatable {
    case data(Data)
    case missing
    /// The file exists but is still encrypted: the device has not been
    /// unlocked since it restarted.
    case locked
    case failed(domain: String, code: Int)
}

enum ProtectedFileReader {
    static func read(_ url: URL) -> ProtectedFileRead {
        do {
            return .data(try Data(contentsOf: url))
        } catch {
            return classify(error)
        }
    }

    static func classify(_ error: Error) -> ProtectedFileRead {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain {
            if error.code == NSFileReadNoSuchFileError {
                return .missing
            }
            if error.code == NSFileReadNoPermissionError,
               let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError,
               underlying.domain == NSPOSIXErrorDomain,
               underlying.code == Int(EPERM) {
                return .locked
            }
        }
        return .failed(domain: error.domain, code: error.code)
    }
}

enum DeviceLockedNotice {
    static let identifier = "jami.notification.deviceLocked"

    static func shouldPresent(deliveredIdentifiers: [String]) -> Bool {
        return !deliveredIdentifiers.contains(identifier)
    }
}
