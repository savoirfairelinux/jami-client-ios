/*
 *  Copyright (C) 2023 Savoir-faire Linux Inc.
 *
 *  Author: Kateryna Kostiuk <kateryna.kostiuk@savoirfairelinux.com>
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
import RxSwift
@testable import Ring

final class ContactUtilsTests: XCTestCase {

    func testGetFinalName_FromHashOnly() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: "", profileName: "", hash: jamiId1)
        XCTAssertEqual(finalName, jamiId1)
    }

    func testGetFinalName_FromHashAndAlias() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: "", profileName: profileName1, hash: jamiId1)
        XCTAssertEqual(finalName, profileName1)
    }

    func testGetFinalName_FromHashAndRegisteredName() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: registeredName1, profileName: "", hash: jamiId1)
        XCTAssertEqual(finalName, registeredName1)
    }

    func testGetFinalName_FromHashAndRegisteredNameAndAlias() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: registeredName1, profileName: profileName1, hash: jamiId1)
        XCTAssertEqual(finalName, profileName1)
    }

    func testGetFinalName_IgnoresWhitespaceOnlyProfileName() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: registeredName1, profileName: "   ", hash: jamiId1)
        XCTAssertEqual(finalName, registeredName1)
    }

    func testGetFinalName_SimplifiesSurroundingWhitespace() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: "", profileName: "  \(profileName1) ", hash: jamiId1)
        XCTAssertEqual(finalName, profileName1)
    }

    func testGetFinalName_FallsBackToHashWhenEverythingIsWhitespace() {
        let finalName = ContactsUtils.getFinalNameFrom(registeredName: " ", profileName: "\n", hash: jamiId1)
        XCTAssertEqual(finalName, jamiId1)
    }

    func testAccountRegisteredNamePrefersAccountDetailsThenSavedName() {
        let account = AccountModel(withAccountId: accountId1)
        let savedNames = UserDefaults.standard.dictionary(forKey: registeredNamesKey)
        defer { UserDefaults.standard.set(savedNames, forKey: registeredNamesKey) }
        UserDefaults.standard.set([accountId1: registeredName2], forKey: registeredNamesKey)

        XCTAssertEqual(ContactsUtils.accountRegisteredName(account), registeredName2)

        account.registeredName = registeredName1
        XCTAssertEqual(ContactsUtils.accountRegisteredName(account), registeredName1)
    }

    func testRegisteredNameOfOwnAccountComesFromAccountWithoutLookup() {
        let adapter = MockNameRegistrationAdapter()
        let nameService = NameService(withNameRegistrationAdapter: adapter)
        let account = AccountModel(withAccountId: accountId1)
        account.username = "ring:" + jamiId1
        account.registeredName = registeredName1

        let names = collect(ContactsUtils.registeredName(of: jamiId1, account: account, nameService: nameService))
        waitForPendingLookups()

        XCTAssertEqual(names(), [registeredName1])
        XCTAssertEqual(adapter.addressLookupCount, 0)
    }

    func testRegisteredNameOfPeerStartsEmptyUntilFound() {
        let nameService = NameService(withNameRegistrationAdapter: MockNameRegistrationAdapter())
        let account = AccountModel(withAccountId: accountId1)
        account.username = "ring:" + jamiId1

        let names = collect(ContactsUtils.registeredName(of: jamiId2, account: account, nameService: nameService))
        let response = LookupNameResponse()
        response.accountId = accountId1
        response.requestedName = jamiId2
        response.address = jamiId2
        response.state = .found
        response.name = registeredName2
        nameService.registeredNameFound(with: response)

        XCTAssertEqual(names(), ["", registeredName2])
    }

    func testBestNameOfIdWithoutUserPartFallsBackWithoutLookup() {
        let adapter = MockNameRegistrationAdapter()
        let nameService = NameService(withNameRegistrationAdapter: adapter)
        let profileService = ProfilesService(withProfilesAdapter: ProfilesAdapter())
        let account = AccountModel(withAccountId: accountId1)
        account.username = "ring:" + jamiId1

        let names = collect(ContactsUtils.bestName(of: "", account: account,
                                                   profileService: profileService, nameService: nameService))
        waitForPendingLookups()

        XCTAssertEqual(names(), [""])
        XCTAssertEqual(adapter.addressLookupCount, 0)
    }

    func testDesirealizeuserDetails() {
        let userName = "username"
        let firstName = "firstName"
        let lastName = "lastName"
        let organization = "organization"
        let jamiId = "jamiId"
        let profilePicture = "profilePicture"
        let dictionary = ["username": userName,
                          "firstName": firstName,
                          "lastName": lastName,
                          "organization": organization,
                          "id": jamiId,
                          "profilePicture": profilePicture]
        let imageData = NSData(base64Encoded: profilePicture, options: NSData.Base64DecodingOptions.ignoreUnknownCharacters) as Data?
        let userDetails = ContactsUtils.deserializeUser(dictionary: dictionary)
        XCTAssertEqual(userDetails?.username, userName)
        XCTAssertEqual(userDetails?.firstName, firstName)
        XCTAssertEqual(userDetails?.lastName, lastName)
        XCTAssertEqual(userDetails?.organization, organization)
        XCTAssertEqual(userDetails?.jamiId, jamiId)
        XCTAssertEqual(userDetails?.profilePicture, imageData)
    }

    private let disposeBag = DisposeBag()

    private func collect(_ names: Observable<String>) -> () -> [String] {
        var values = [String]()
        names.subscribe(onNext: { values.append($0) }).disposed(by: disposeBag)
        return { values }
    }

    private func waitForPendingLookups() {
        let settled = expectation(description: "no address lookup")
        settled.isInverted = true
        wait(for: [settled], timeout: 0.2)
    }
}
