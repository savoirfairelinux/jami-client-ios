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
    private var settings: SoundSettings!

    override func setUp() {
        super.setUp()
        suiteName = "SoundSettingsTests." + UUID().uuidString
        defaults = UserDefaults(suiteName: suiteName)
        settings = SoundSettings(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Message sound

    func testMessageSoundDefaultsToSystemSound() {
        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId), .systemDefault)
        XCTAssertNotNil(settings.notificationSound(accountId: accountId))
    }

    func testAccountUsesAppMessageSound() {
        settings.setMessageSound(.silent, in: .app)

        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId), .silent)
        XCTAssertNil(settings.notificationSound(accountId: accountId))
    }

    func testAccountMessageSoundOverridesApp() {
        settings.setMessageSound(.silent, in: .app)
        settings.setMessageSound(.systemDefault, in: .account(accountId))

        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId), .systemDefault)
        XCTAssertNotNil(settings.notificationSound(accountId: accountId))
    }

    func testClearingAccountMessageSoundFallsBackToApp() {
        settings.setMessageSound(.silent, in: .app)
        settings.setMessageSound(.systemDefault, in: .account(accountId))

        settings.setMessageSound(nil, in: .account(accountId))

        XCTAssertNil(settings.messageSound(in: .account(accountId)))
        XCTAssertEqual(settings.effectiveMessageSound(accountId: accountId), .silent)
    }

    func testAccountMessageSoundDoesNotAffectOtherAccounts() {
        settings.setMessageSound(.silent, in: .account(accountId))

        XCTAssertEqual(settings.effectiveMessageSound(accountId: otherAccountId), .systemDefault)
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
}
