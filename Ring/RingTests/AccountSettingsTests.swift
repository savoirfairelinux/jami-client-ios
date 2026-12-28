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

    func testSanitizedDownloadLimitClampsAndPreservesFallbackOnInvalidInput() {
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "0", fallback: 20), 0)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "20", fallback: 50), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: " 150 ", fallback: 20), 150)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "", fallback: 20), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "-5", fallback: 20), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "abc", fallback: 20), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "99999999999999999999", fallback: 20), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: String(Int.max), fallback: 20),
                       GeneralSettings.maxAcceptTransferLimitMB)
    }

    func testLegacyNegativeDownloadLimitDoesNotBecomeUnlimitedOnSave() {
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "-5", fallback: -5), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "", fallback: -5), 20)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "0", fallback: -5), 0)
        XCTAssertEqual(GeneralSettings.sanitizedDownloadLimit(from: "", fallback: 0), 0)
    }

    func testShouldAutoAcceptTransferHandlesLimitsAndOverflow() {
        let megabyte = 1024 * 1024
        XCTAssertFalse(ConversationsManager.shouldAutoAcceptTransfer(enabled: false, limitMB: 0, fileSize: 0))
        XCTAssertTrue(ConversationsManager.shouldAutoAcceptTransfer(enabled: true, limitMB: 0, fileSize: Int.max))
        XCTAssertTrue(ConversationsManager.shouldAutoAcceptTransfer(enabled: true, limitMB: 20, fileSize: 0))
        XCTAssertTrue(ConversationsManager.shouldAutoAcceptTransfer(enabled: true, limitMB: 20, fileSize: 20 * megabyte))
        XCTAssertFalse(ConversationsManager.shouldAutoAcceptTransfer(enabled: true, limitMB: 20, fileSize: 20 * megabyte + 1))
        XCTAssertFalse(ConversationsManager.shouldAutoAcceptTransfer(enabled: true, limitMB: -1, fileSize: 0))
        XCTAssertTrue(ConversationsManager.shouldAutoAcceptTransfer(enabled: true, limitMB: Int.max, fileSize: 500 * megabyte))
    }

    func testResolvedTransferStatusHandlesZeroByteFiles() {
        XCTAssertEqual(ConversationsManager.resolvedTransferStatus(transferInfoAvailable: false, progress: 0, totalSize: 0), .awaiting)
        XCTAssertEqual(ConversationsManager.resolvedTransferStatus(transferInfoAvailable: true, progress: 0, totalSize: 0), .success)
        XCTAssertEqual(ConversationsManager.resolvedTransferStatus(transferInfoAvailable: false, progress: 0, totalSize: 100), .awaiting)
        XCTAssertEqual(ConversationsManager.resolvedTransferStatus(transferInfoAvailable: true, progress: 50, totalSize: 100), .ongoing)
        XCTAssertEqual(ConversationsManager.resolvedTransferStatus(transferInfoAvailable: true, progress: 100, totalSize: 100), .success)
    }
}
