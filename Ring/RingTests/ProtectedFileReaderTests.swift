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

import XCTest

final class ProtectedFileReaderTests: XCTestCase {

    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testReadsExistingFile() throws {
        let url = directory.appendingPathComponent("dhtproxy")
        let content = Data("{\"proxy\":\"dhtproxy.jami.net\"}".utf8)
        try content.write(to: url)

        XCTAssertEqual(ProtectedFileReader.read(url), .data(content))
    }

    func testMissingFileIsMissing() {
        let url = directory.appendingPathComponent("absent")

        XCTAssertEqual(ProtectedFileReader.read(url), .missing)
    }

    func testPermissionErrorWithEPERMIsLocked() {
        let underlying = NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM))
        let error = NSError(domain: NSCocoaErrorDomain,
                            code: NSFileReadNoPermissionError,
                            userInfo: [NSUnderlyingErrorKey: underlying])

        XCTAssertEqual(ProtectedFileReader.classify(error), .locked)
    }

    func testPermissionErrorWithoutEPERMIsFailure() {
        let underlying = NSError(domain: NSPOSIXErrorDomain, code: Int(EACCES))
        let error = NSError(domain: NSCocoaErrorDomain,
                            code: NSFileReadNoPermissionError,
                            userInfo: [NSUnderlyingErrorKey: underlying])

        XCTAssertEqual(ProtectedFileReader.classify(error),
                       .failed(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError))
    }

    func testPermissionErrorWithoutUnderlyingErrorIsFailure() {
        let error = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)

        XCTAssertEqual(ProtectedFileReader.classify(error),
                       .failed(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError))
    }

    func testNoSuchFileErrorIsMissing() {
        let error = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoSuchFileError)

        XCTAssertEqual(ProtectedFileReader.classify(error), .missing)
    }

    func testOtherErrorIsFailure() {
        let error = NSError(domain: NSCocoaErrorDomain, code: NSFileReadCorruptFileError)

        XCTAssertEqual(ProtectedFileReader.classify(error),
                       .failed(domain: NSCocoaErrorDomain, code: NSFileReadCorruptFileError))
    }

    func testNoticeIsPresentedWhenNotDelivered() {
        XCTAssertTrue(DeviceLockedNotice.shouldPresent(deliveredIdentifiers: []))
        XCTAssertTrue(DeviceLockedNotice.shouldPresent(deliveredIdentifiers: ["other"]))
    }

    func testNoticeIsNotPresentedTwice() {
        XCTAssertFalse(DeviceLockedNotice.shouldPresent(
            deliveredIdentifiers: ["other", DeviceLockedNotice.identifier]))
    }
}
