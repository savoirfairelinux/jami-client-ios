/*
 *  Copyright (C) 2024 Savoir-faire Linux Inc.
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

import SwiftUI
import UIKit

class EditProfileVM: AvatarProvider {
    @MainActor private static var pendingSaves: [String: (id: UUID, task: Task<Void, Never>)] = [:]

    let account: AccountModel
    let accountService: AccountsService
    let profileService: ProfilesService

    init(injectionBag: InjectionBag, account: AccountModel, profileImage: UIImage?, profileName: String, username: String?) {
        self.accountService = injectionBag.accountService
        self.profileService = injectionBag.profileService
        self.account = account
        super.init(profileService: injectionBag.profileService, size: Constants.AvatarSize.account100)
        self.avatar = profileImage
        self.profileName = profileName
        self.registeredName = username ?? ""
    }

    @MainActor func updateProfile(avatarChanged: Bool = true) {
        let accountId = account.id
        let image = avatar
        let displayName = profileName
        let previous = Self.pendingSaves[accountId]?.task
        let id = UUID()
        let task = Task {
            await previous?.value
            await persistProfile(image: image, displayName: displayName, avatarChanged: avatarChanged)
            if Self.pendingSaves[accountId]?.id == id {
                Self.pendingSaves[accountId] = nil
            }
        }
        Self.pendingSaves[accountId] = (id, task)
    }

    private func persistProfile(image: UIImage?, displayName: String, avatarChanged: Bool) async {
        var photo: String?
        if avatarChanged, let image = image?.fixOrientation(),
           let imageData = image.convertToData(ofMaxSize: 40000) {
            photo = imageData.base64EncodedString()
        }
        // An empty file type preserves the daemon's photo; an empty JPEG payload clears it.
        await accountService.updateProfile(accountId: account.id, displayName: displayName,
                                           avatar: photo ?? "", fileType: avatarChanged ? "JPEG" : "")
    }
}
