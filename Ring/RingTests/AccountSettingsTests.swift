/*
 *  Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

import XCTest
@testable import Ring

class AccountSettingsTests: XCTestCase {

    private let testHost = "stun.invalid"

    func testIsValidAcceptsInRangeValues() {
        XCTAssertTrue(AccountSettings.isValid("0", in: AccountSettings.publishedPortRange))
        XCTAssertTrue(AccountSettings.isValid("5060", in: AccountSettings.publishedPortRange))
        XCTAssertTrue(AccountSettings.isValid("65535", in: AccountSettings.publishedPortRange))
        XCTAssertTrue(AccountSettings.isValid("60", in: AccountSettings.registrationExpireRange))
        XCTAssertTrue(AccountSettings.isValid("3600", in: AccountSettings.registrationExpireRange))
        XCTAssertTrue(AccountSettings.isValid("604800", in: AccountSettings.registrationExpireRange))
    }

    func testIsValidRejectsOutOfRangeValues() {
        XCTAssertFalse(AccountSettings.isValid("65536", in: AccountSettings.publishedPortRange))
        XCTAssertFalse(AccountSettings.isValid("-1", in: AccountSettings.publishedPortRange))
        XCTAssertFalse(AccountSettings.isValid("59", in: AccountSettings.registrationExpireRange))
        XCTAssertFalse(AccountSettings.isValid("604801", in: AccountSettings.registrationExpireRange))
    }

    func testIsValidRejectsInvalidInput() {
        XCTAssertFalse(AccountSettings.isValid("", in: AccountSettings.publishedPortRange))
        XCTAssertFalse(AccountSettings.isValid("abc", in: AccountSettings.publishedPortRange))
        XCTAssertFalse(AccountSettings.isValid("80a", in: AccountSettings.publishedPortRange))
        XCTAssertFalse(AccountSettings.isValid("99999999999999999999", in: AccountSettings.registrationExpireRange))
    }

    func testIsValidStunServerAcceptsHostAndHostPort() {
        XCTAssertTrue(AccountSettings.isValidStunServer(testHost))
        XCTAssertTrue(AccountSettings.isValidStunServer("\(testHost):3478"))
        XCTAssertTrue(AccountSettings.isValidStunServer("\(testHost):0"))
    }

    func testIsValidStunServerRejectsInvalidPortAndEmpty() {
        XCTAssertFalse(AccountSettings.isValidStunServer(""))
        XCTAssertFalse(AccountSettings.isValidStunServer("\(testHost):abc"))
        XCTAssertFalse(AccountSettings.isValidStunServer("\(testHost):"))
        XCTAssertFalse(AccountSettings.isValidStunServer("\(testHost):99999"))
        XCTAssertFalse(AccountSettings.isValidStunServer(":3478"))
        XCTAssertFalse(AccountSettings.isValidStunServer("\(testHost):0:0"))
    }

    func testValidDownloadLimit() {
        XCTAssertEqual(GeneralSettings.validDownloadLimit(0, fallback: 50), 0)
        XCTAssertEqual(GeneralSettings.validDownloadLimit(150, fallback: 50), 150)
        XCTAssertEqual(GeneralSettings.validDownloadLimit(nil, fallback: 50), 50)
        XCTAssertEqual(GeneralSettings.validDownloadLimit(-5), defaultAcceptTransferLimitMB)
        XCTAssertEqual(GeneralSettings.validDownloadLimit(Int.max), GeneralSettings.maxAcceptTransferLimitMB)
        XCTAssertFalse(GeneralSettings.maxAcceptTransferLimitMB.multipliedReportingOverflow(by: 1024 * 1024).overflow)
    }

    func testAutomaticDownloadRejectsInvalidAndTooLargeFiles() {
        let defaults = UserDefaults.standard
        let savedEnabled = defaults.object(forKey: automaticDownloadFilesKey)
        let savedLimit = defaults.object(forKey: acceptTransferLimitKey)
        defer {
            defaults.set(savedEnabled, forKey: automaticDownloadFilesKey)
            defaults.set(savedLimit, forKey: acceptTransferLimitKey)
        }
        defaults.set(true, forKey: automaticDownloadFilesKey)

        let limit = 20 * 1024 * 1024
        defaults.set(20, forKey: acceptTransferLimitKey)
        XCTAssertFalse(ConversationsManager.isDownloadingEnabled(for: -1))
        XCTAssertTrue(ConversationsManager.isDownloadingEnabled(for: limit))
        XCTAssertFalse(ConversationsManager.isDownloadingEnabled(for: limit + 1))

        defaults.set(0, forKey: acceptTransferLimitKey)
        XCTAssertFalse(ConversationsManager.isDownloadingEnabled(for: -1))
        XCTAssertTrue(ConversationsManager.isDownloadingEnabled(for: limit + 1))
    }

    func testTransferStatusForEmptyFile() {
        XCTAssertEqual(ConversationsManager.transferStatus(fileExists: false, progress: 0, totalSize: 0), .awaiting)
        XCTAssertEqual(ConversationsManager.transferStatus(fileExists: true, progress: 0, totalSize: 0), .success)
    }

    func testTransferStatusFollowsProgress() {
        XCTAssertEqual(ConversationsManager.transferStatus(fileExists: false, progress: 0, totalSize: 100), .awaiting)
        XCTAssertEqual(ConversationsManager.transferStatus(fileExists: false, progress: 50, totalSize: 100), .ongoing)
        XCTAssertEqual(ConversationsManager.transferStatus(fileExists: true, progress: 100, totalSize: 100), .success)
    }
}
