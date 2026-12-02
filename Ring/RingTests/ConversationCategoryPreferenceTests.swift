/*
 *  Copyright (C) 2026 Savoir-faire Linux Inc.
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

final class ConversationCategoryPreferenceTests: XCTestCase {

    private let suiteName = "ConversationCategoryPreferenceTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testAccountWithoutSavedChoiceShowsAll() {
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "a", isSipAccount: false, defaults: defaults), .all)
    }

    func testSavedChoiceIsRestored() {
        PreferenceManager.setConversationCategory(.groups, accountId: "a", defaults: defaults)
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "a", isSipAccount: false, defaults: defaults), .groups)
    }

    func testEachAccountKeepsItsOwnChoice() {
        PreferenceManager.setConversationCategory(.groups, accountId: "a", defaults: defaults)
        PreferenceManager.setConversationCategory(.contacts, accountId: "b", defaults: defaults)
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "a", isSipAccount: false, defaults: defaults), .groups)
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "b", isSipAccount: false, defaults: defaults), .contacts)
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "c", isSipAccount: false, defaults: defaults), .all)
    }

    func testUnknownSavedValueFallsBackToAll() {
        defaults.set("removedCategory", forKey: DefaultsKeys.conversationCategory(accountId: "a"))
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "a", isSipAccount: false, defaults: defaults), .all)
    }

    func testSipAccountAlwaysShowsAll() {
        PreferenceManager.setConversationCategory(.groups, accountId: "sip", defaults: defaults)
        XCTAssertEqual(PreferenceManager.conversationCategory(accountId: "sip", isSipAccount: true, defaults: defaults), .all)
    }
}
