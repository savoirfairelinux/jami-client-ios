/*
 * Copyright (C) 2026 Savoir-faire Linux Inc.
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
import UserNotifications

enum SoundScope: Equatable {
    case app
    case account(String)
}

enum MessageSound: String, Equatable {
    case systemDefault = "default"
    case silent = "none"
}

final class SoundSettings {
    private enum StorageKey {
        static let messageSound = "messageSound"
    }

    private let defaults: UserDefaults?

    init(defaults: UserDefaults? = UserDefaults(suiteName: Constants.appGroupIdentifier)) {
        self.defaults = defaults
    }

    // MARK: - Message sound

    func messageSound(in scope: SoundScope) -> MessageSound? {
        return defaults?.string(forKey: key(StorageKey.messageSound, scope)).flatMap(MessageSound.init(rawValue:))
    }

    func setMessageSound(_ sound: MessageSound?, in scope: SoundScope) {
        set(sound?.rawValue, forKey: key(StorageKey.messageSound, scope))
    }

    func effectiveMessageSound(accountId: String?) -> MessageSound {
        return accountId.flatMap { messageSound(in: .account($0)) } ?? messageSound(in: .app) ?? .systemDefault
    }

    func notificationSound(accountId: String) -> UNNotificationSound? {
        switch effectiveMessageSound(accountId: accountId) {
        case .systemDefault:
            return .default
        case .silent:
            return nil
        }
    }

    // MARK: - Private

    private func set(_ value: Any?, forKey key: String) {
        if let value = value {
            defaults?.set(value, forKey: key)
        } else {
            defaults?.removeObject(forKey: key)
        }
    }

    private func key(_ base: String, _ scope: SoundScope) -> String {
        switch scope {
        case .app:
            return base + ".app"
        case .account(let accountId):
            return base + ".account." + accountId
        }
    }
}
