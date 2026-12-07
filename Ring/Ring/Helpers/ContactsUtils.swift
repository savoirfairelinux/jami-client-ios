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
import Foundation
import RxSwift

class ContactsUtils {

    class func getFinalNameFrom(registeredName: String, profileName: String, hash: String) -> String {
        // priority: 1. profileName, 2. registeredName, 3. hash
        let profileName = profileName.simplified()
        let registeredName = registeredName.simplified()
        if registeredName.isEmpty && profileName.isEmpty {
            return hash
        }
        if !profileName.isEmpty {
            return profileName
        }
        return registeredName
    }

    // MARK: - A person seen from an account; the account's own jamiId resolves to the account itself.

    class func profileName(of jamiId: String, account: AccountModel, profileService: ProfilesService) -> Observable<String> {
        return profile(of: jamiId, account: account, profileService: profileService)
            .map { ($0.alias ?? "").simplified() }
            .distinctUntilChanged()
    }

    class func avatarData(of jamiId: String, account: AccountModel, profileService: ProfilesService) -> Observable<Data?> {
        return profile(of: jamiId, account: account, profileService: profileService)
            .map { $0.photo?.toImageData() }
            .distinctUntilChanged()
    }

    class func registeredName(of jamiId: String, account: AccountModel, nameService: NameService) -> Observable<String> {
        guard !jamiId.isEmpty else { return .just("") }
        if jamiId == account.jamiId {
            return .just(accountRegisteredName(account))
        }
        guard account.type == .ring else { return .just("") }
        return nameService.registeredName(forAddress: jamiId, accountId: account.id)
            .startWith("")
            .distinctUntilChanged()
    }

    class func bestName(of jamiId: String, account: AccountModel,
                        profileService: ProfilesService, nameService: NameService) -> Observable<String> {
        return Observable.combineLatest(registeredName(of: jamiId, account: account, nameService: nameService),
                                        profileName(of: jamiId, account: account, profileService: profileService)) {
            getFinalNameFrom(registeredName: $0, profileName: $1, hash: jamiId)
        }
        .distinctUntilChanged()
    }

    class func accountRegisteredName(_ account: AccountModel) -> String {
        if !account.registeredName.isEmpty {
            return account.registeredName
        }
        let savedNames = UserDefaults.standard.dictionary(forKey: registeredNamesKey)
        return savedNames?[account.id] as? String ?? ""
    }

    private class func profile(of jamiId: String, account: AccountModel, profileService: ProfilesService) -> Observable<Profile> {
        guard !jamiId.isEmpty else { return .just(Profile.empty) }
        if jamiId == account.jamiId {
            return profileService.getAccountProfile(accountId: account.id)
        }
        let schema: URIType = account.type == .sip ? .sip : .ring
        guard let uri = JamiURI(schema: schema, infoHash: jamiId).uriString else { return .just(Profile.empty) }
        return profileService.getProfile(uri: uri, accountId: account.id)
    }

    class func deserializeUser(dictionary: [String: String]) -> JamiSearchViewModel.JamsUserSearchModel? {
        guard let jamiId = dictionary["id"] else {
            return nil
        }

        let username = dictionary["username"] ?? ""
        let firstName = dictionary["firstName"] ?? ""
        let lastName = dictionary["lastName"] ?? ""
        let organization = dictionary["organization"] ?? ""

        let base64Encoded = dictionary["profilePicture"]
        let imageData = base64Encoded.flatMap { $0.toImageData() }

        return JamiSearchViewModel.JamsUserSearchModel(username: username,
                                                       firstName: firstName,
                                                       lastName: lastName,
                                                       organization: organization,
                                                       jamiId: jamiId,
                                                       profilePicture: imageData)
    }

}
