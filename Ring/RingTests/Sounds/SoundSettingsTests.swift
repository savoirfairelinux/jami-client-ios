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

import XCTest
@testable import Ring

final class SoundSettingsTests: XCTestCase {
    private let accountId = "account"
    private let otherAccountId = "otherAccount"
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var soundsDirectory: URL!
    private var settings: SoundSettings!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "SoundSettingsTests." + UUID().uuidString
        defaults = UserDefaults(suiteName: suiteName)
        soundsDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SoundSettingsTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: soundsDirectory, withIntermediateDirectories: true)
        settings = SoundSettings(defaults: defaults, soundsDirectory: soundsDirectory)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: soundsDirectory)
        try super.tearDownWithError()
    }

    // MARK: - Message sound

    func testMessageSoundDefaultsToSystemSound() {
        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).sound, .systemDefault)
        XCTAssertNotNil(settings.notificationSound(accountId: accountId))
    }

    func testAccountUsesAppMessageSound() {
        settings.setMessageSound(.silent, in: .app)

        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).sound, .silent)
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).scope, .app)
        XCTAssertNil(settings.notificationSound(accountId: accountId))
    }

    func testAccountMessageSoundOverridesApp() {
        settings.setMessageSound(.silent, in: .app)
        settings.setMessageSound(.systemDefault, in: .account(accountId))

        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).sound, .systemDefault)
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).scope, .account(accountId))
        XCTAssertNotNil(settings.notificationSound(accountId: accountId))
    }

    func testClearingAccountMessageSoundFallsBackToApp() {
        settings.setMessageSound(.silent, in: .app)
        settings.setMessageSound(.systemDefault, in: .account(accountId))

        settings.setMessageSound(nil, in: .account(accountId))

        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).sound, .silent)
    }

    func testAccountMessageSoundDoesNotAffectOtherAccounts() {
        settings.setMessageSound(.silent, in: .account(accountId))

        XCTAssertEqual(settings.effectiveMessageSound(accountId: otherAccountId).sound, .systemDefault)
    }

    // MARK: - Custom message sound

    func testSettingCustomSoundSelectsIt() throws {
        let sound = try makeCustomSound(named: "Bell")

        settings.setCustomSound(sound, in: .account(accountId))

        XCTAssertEqual(settings.customSound(in: .account(accountId)), sound)
        XCTAssertEqual(settings.messageSound(in: .account(accountId)), .custom)
        XCTAssertNotNil(settings.notificationSound(accountId: accountId))
    }

    func testReplacingCustomSoundDeletesPreviousFile() throws {
        let first = try makeCustomSound(named: "First")
        let second = try makeCustomSound(named: "Second")
        settings.setCustomSound(first, in: .account(accountId))

        settings.setCustomSound(second, in: .account(accountId))

        XCTAssertEqual(settings.customSound(in: .account(accountId)), second)
        XCTAssertFalse(fileExists(first))
        XCTAssertTrue(fileExists(second))
    }

    func testRemovingCustomSoundClearsSelectionAndFile() throws {
        let sound = try makeCustomSound(named: "Bell")
        settings.setCustomSound(sound, in: .account(accountId))

        settings.removeCustomSound(in: .account(accountId))

        XCTAssertNil(settings.customSound(in: .account(accountId)))
        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertFalse(fileExists(sound))
    }

    func testRemovingCustomSoundKeepsOtherSelection() throws {
        let sound = try makeCustomSound(named: "Bell")
        settings.setCustomSound(sound, in: .account(accountId))
        settings.setMessageSound(.silent, in: .account(accountId))

        settings.removeCustomSound(in: .account(accountId))

        XCTAssertEqual(settings.messageSound(in: .account(accountId)), .silent)
    }

    func testMissingCustomSoundFileFallsBack() throws {
        let sound = try makeCustomSound(named: "Bell")
        settings.setMessageSound(.silent, in: .app)
        settings.setCustomSound(sound, in: .account(accountId))

        try FileManager.default.removeItem(at: XCTUnwrap(settings.url(for: sound)))

        XCTAssertNil(settings.customSound(in: .account(accountId)))
        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId).sound, .silent)
    }

    func testAccountUsesAppCustomSound() throws {
        let sound = try makeCustomSound(named: "Bell")
        settings.setCustomSound(sound, in: .app)

        let effective = settings.effectiveMessageSound(accountId: accountId)

        XCTAssertEqual(effective.sound, .custom)
        XCTAssertEqual(effective.scope, .app)
        XCTAssertNotNil(settings.notificationSound(accountId: accountId))
    }

    func testCustomSoundsAreSeparatePerScope() throws {
        let appSound = try makeCustomSound(named: "App")
        let accountSound = try makeCustomSound(named: "Account")

        settings.setCustomSound(appSound, in: .app)
        settings.setCustomSound(accountSound, in: .account(accountId))

        XCTAssertEqual(settings.customSound(in: .app), appSound)
        XCTAssertEqual(settings.customSound(in: .account(accountId)), accountSound)
        XCTAssertTrue(fileExists(appSound))
    }

    // MARK: - Ringtone

    func testRingtoneDefaultsToStandard() {
        XCTAssertEqual(settings.effectiveRingtone(accountId: accountId), .standard)
        XCTAssertEqual(Ringtone.standard.fileName, "default.wav")
    }

    func testAccountUsesAppRingtone() {
        let appRingtone = Ringtone.all[3]
        settings.setRingtone(appRingtone, in: .app)

        XCTAssertNil(settings.ringtone(in: .account(accountId)))
        XCTAssertEqual(settings.effectiveRingtone(accountId: accountId), appRingtone)
    }

    func testAccountRingtoneOverridesApp() {
        settings.setRingtone(Ringtone.all[3], in: .app)
        settings.setRingtone(Ringtone.all[5], in: .account(accountId))

        XCTAssertEqual(settings.effectiveRingtone(accountId: accountId), Ringtone.all[5])
        XCTAssertEqual(settings.effectiveRingtone(accountId: otherAccountId), Ringtone.all[3])
    }

    func testClearingAccountRingtoneFallsBackToApp() {
        settings.setRingtone(Ringtone.all[3], in: .app)
        settings.setRingtone(Ringtone.all[5], in: .account(accountId))

        settings.setRingtone(nil, in: .account(accountId))

        XCTAssertEqual(settings.effectiveRingtone(accountId: accountId), Ringtone.all[3])
    }

    func testUnknownRingtoneIsNotAccepted() {
        XCTAssertNil(Ringtone(storageValue: "unknown"))
        XCTAssertEqual(Ringtone(storageValue: Ringtone.all[2].id), Ringtone.all[2])
    }

    func testEveryRingtoneIsBundled() {
        for ringtone in Ringtone.all {
            XCTAssertNotNil(Bundle.main.url(forResource: ringtone.fileName, withExtension: nil), ringtone.fileName)
        }
    }

    // MARK: - Accounts

    func testRemovingAccountClearsOnlyItsSounds() {
        settings.setMessageSound(.silent, in: .app)
        settings.setRingtone(Ringtone.all[3], in: .app)
        settings.setMessageSound(.systemDefault, in: .account(accountId))
        settings.setRingtone(Ringtone.all[5], in: .account(accountId))
        settings.setMessageSound(.systemDefault, in: .account(otherAccountId))

        settings.removeAccount(accountId)

        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertNil(settings.ringtone(in: .account(accountId)))
        XCTAssertEqual(settings.messageSound(in: .app), .silent)
        XCTAssertEqual(settings.ringtone(in: .app), Ringtone.all[3])
        XCTAssertEqual(settings.messageSound(in: .account(otherAccountId)), .systemDefault)
    }

    func testRemovingAccountDeletesItsCustomSound() throws {
        let appSound = try makeCustomSound(named: "App")
        let accountSound = try makeCustomSound(named: "Account")
        settings.setCustomSound(appSound, in: .app)
        settings.setCustomSound(accountSound, in: .account(accountId))

        settings.removeAccount(accountId)

        XCTAssertNil(settings.customSound(in: .account(accountId)))
        XCTAssertFalse(fileExists(accountSound))
        XCTAssertEqual(settings.customSound(in: .app), appSound)
    }

    // MARK: - Helpers

    private func makeCustomSound(named name: String) throws -> CustomSound {
        let sound = CustomSound(id: UUID(), name: name)
        try Data([0]).write(to: XCTUnwrap(settings.url(for: sound)))
        return sound
    }

    private func fileExists(_ sound: CustomSound) -> Bool {
        guard let url = settings.url(for: sound) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }
}
