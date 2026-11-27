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
    case custom
}

struct CustomSound: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String

    var fileName: String {
        return id.uuidString + ".caf"
    }
}

struct Ringtone: Equatable, Identifiable {
    let id: String

    static let standard = Ringtone(id: "default")

    static let all: [Ringtone] = [standard] + [
        "01_AfroNigeria",
        "03_AcousticGuitar",
        "04_ElectricGuitar",
        "05_AcousticIndia",
        "06_RingSoft",
        "07_RingTribal",
        "08_RingFirefly",
        "09_ElectroCloud",
        "10_UrbanTrap"
    ].map { Ringtone(id: $0) }

    init?(storageValue: String) {
        guard let ringtone = Self.all.first(where: { $0.id == storageValue }) else { return nil }
        self = ringtone
    }

    private init(id: String) {
        self.id = id
    }

    var fileName: String {
        return self == .standard ? "default.wav" : id + ".caf"
    }
}

final class SoundSettings {
    private enum StorageKey {
        static let messageSound = "messageSound"
        static let customMessageSound = "customMessageSound"
        static let ringtone = "ringtone"
    }

    static var appGroupSoundsDirectory: URL? {
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: Constants.appGroupIdentifier)?
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Sounds", isDirectory: true)
    }

    let soundsDirectory: URL?
    private let defaults: UserDefaults?

    init(defaults: UserDefaults? = UserDefaults(suiteName: Constants.appGroupIdentifier),
         soundsDirectory: URL? = SoundSettings.appGroupSoundsDirectory) {
        self.defaults = defaults
        self.soundsDirectory = soundsDirectory
    }

    // MARK: - Message sound

    func messageSound(in scope: SoundScope) -> MessageSound? {
        guard let sound = defaults?.string(forKey: key(StorageKey.messageSound, scope)).flatMap(MessageSound.init(rawValue:)) else {
            return nil
        }
        return sound == .custom && customSound(in: scope) == nil ? nil : sound
    }

    func setMessageSound(_ sound: MessageSound?, in scope: SoundScope) {
        set(sound?.rawValue, forKey: key(StorageKey.messageSound, scope))
    }

    func effectiveMessageSound(accountId: String?) -> (sound: MessageSound, scope: SoundScope) {
        if let accountId = accountId, let sound = messageSound(in: .account(accountId)) {
            return (sound, .account(accountId))
        }
        return (messageSound(in: .app) ?? .systemDefault, .app)
    }

    func notificationSound(accountId: String) -> UNNotificationSound? {
        let effective = effectiveMessageSound(accountId: accountId)
        switch effective.sound {
        case .systemDefault:
            return .default
        case .silent:
            return nil
        case .custom:
            guard let customSound = customSound(in: effective.scope) else { return .default }
            return UNNotificationSound(named: UNNotificationSoundName(customSound.fileName))
        }
    }

    // MARK: - Custom message sound

    func customSound(in scope: SoundScope) -> CustomSound? {
        guard let data = defaults?.data(forKey: key(StorageKey.customMessageSound, scope)),
              let sound = try? JSONDecoder().decode(CustomSound.self, from: data),
              let fileURL = url(for: sound), FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        return sound
    }

    func url(for sound: CustomSound) -> URL? {
        return soundsDirectory?.appendingPathComponent(sound.fileName)
    }

    func setCustomSound(_ sound: CustomSound, in scope: SoundScope) {
        deleteCustomSoundFile(in: scope)
        set(try? JSONEncoder().encode(sound), forKey: key(StorageKey.customMessageSound, scope))
        setMessageSound(.custom, in: scope)
    }

    func removeCustomSound(in scope: SoundScope) {
        deleteCustomSoundFile(in: scope)
        defaults?.removeObject(forKey: key(StorageKey.customMessageSound, scope))
        if defaults?.string(forKey: key(StorageKey.messageSound, scope)) == MessageSound.custom.rawValue {
            setMessageSound(nil, in: scope)
        }
    }

    // MARK: - Ringtone

    func ringtone(in scope: SoundScope) -> Ringtone? {
        return defaults?.string(forKey: key(StorageKey.ringtone, scope)).flatMap(Ringtone.init(storageValue:))
    }

    func setRingtone(_ ringtone: Ringtone?, in scope: SoundScope) {
        set(ringtone?.id, forKey: key(StorageKey.ringtone, scope))
    }

    func effectiveRingtone(accountId: String?) -> Ringtone {
        return accountId.flatMap { ringtone(in: .account($0)) } ?? ringtone(in: .app) ?? .standard
    }

    // MARK: - Accounts

    func removeAccount(_ accountId: String) {
        removeCustomSound(in: .account(accountId))
        defaults?.removeObject(forKey: key(StorageKey.messageSound, .account(accountId)))
        defaults?.removeObject(forKey: key(StorageKey.ringtone, .account(accountId)))
    }

    // MARK: - Private

    private func deleteCustomSoundFile(in scope: SoundScope) {
        guard let data = defaults?.data(forKey: key(StorageKey.customMessageSound, scope)),
              let sound = try? JSONDecoder().decode(CustomSound.self, from: data),
              let fileURL = url(for: sound) else {
            return
        }
        try? FileManager.default.removeItem(at: fileURL)
    }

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
