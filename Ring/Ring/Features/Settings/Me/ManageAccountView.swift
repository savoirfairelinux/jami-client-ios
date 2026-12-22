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

struct ManageAccountView: View {
    @ObservedObject var model: AccountSummaryVM
    @StateObject private var profile: EditProfileVM
    let state: AccountStatePublisher
    @SwiftUI.State private var showRemovalAlert = false
    @SwiftUI.State private var didEditName = false
    @SwiftUI.State private var didEditAvatar = false

    init(model: AccountSummaryVM, state: AccountStatePublisher) {
        self.model = model
        self.state = state
        _profile = StateObject(wrappedValue: EditProfileVM(injectionBag: model.injectionBag,
                                                          account: model.account,
                                                          profileImage: model.avatar,
                                                          profileName: model.profileName,
                                                          username: model.registeredName))
    }

    var body: some View {
        ZStack {
            Form {
                Section {
                    Toggle(isOn: Binding(
                        get: { model.accountEnabled },
                        set: { model.enableAccount(enable: $0) }
                    )) {
                        VStack(alignment: .leading) {
                            Text(L10n.Identity.enable)
                            Text(model.accountStatus)
                                .font(.footnote)
                                .foregroundColor(Color(UIColor.secondaryLabel))
                        }
                    }
                    .tint(.jami)
                    .accessibilityIdentifier(AccessibilityIdentifiers.identityEnabled)
                }

                Section {
                    IdentityProfileFields(
                        name: Binding(
                            get: { profile.profileName },
                            set: {
                                didEditName = true
                                profile.profileName = $0
                            }
                        ),
                        image: Binding(
                            get: { profile.avatar },
                            set: {
                                didEditAvatar = true
                                profile.avatar = $0
                            }
                        ),
                        subtitle: L10n.CreateProfile.subtitle
                    )
                    Button(L10n.Global.save, action: saveProfile)
                        .disabled(!didEditName && !didEditAvatar)
                }

                Section {
                    NavigationLink(destination: BlockedContactsView(account: model.account, injectionBag: model.injectionBag)) {
                        HStack {
                            Text(L10n.AccountPage.blockedContacts)
                        }
                    }
                    NavigationLink(destination: EncryptAccount(account: model.account, accountService: model.accountService)) {
                        HStack {
                            Text(L10n.Identity.encrypt)
                        }
                    }

                    NavigationLink(destination: BackupAccount(account: model.account, accountService: model.accountService)
                                    .background(Color(UIColor.systemGroupedBackground))) {
                        HStack {
                            Text(L10n.Identity.backup)
                        }
                    }
                }

                Section {
                    Button {
                        showRemovalAlert = true
                    } label: {
                        HStack {
                            Spacer()
                            Text(L10n.Identity.remove)
                                .foregroundColor(Color.jamiFailure)
                            Spacer()
                        }
                    }
                }
            }
            if showRemovalAlert {
                removalAlert()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(L10n.Identity.manage)
        .onReceive(model.$profileName) { name in
            if !didEditName && profile.profileName != name {
                profile.profileName = name
            }
        }
        .onReceive(model.$avatar) { avatar in
            if !didEditAvatar && profile.avatar !== avatar {
                profile.avatar = avatar
            }
        }
    }

    @MainActor private func saveProfile() {
        profile.profileName = profile.profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.updateProfile(avatarChanged: didEditAvatar)
        model.profileName = profile.profileName
        model.avatar = profile.avatar
        didEditName = false
        didEditAvatar = false
    }

    func removalAlert() -> some View {
        CustomAlert(content: { removalAlertContent() })
    }

    func removalAlertContent() -> some View {
        VStack(spacing: 20) {
            Text(L10n.Identity.remove)
                .font(.headline)
            Text(L10n.Identity.removeWarning)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .accessibilityAutoFocusOnAppear()
            HStack {
                Button(action: {
                    withAnimation {
                        showRemovalAlert = false
                    }
                }, label: {
                    Text(L10n.Global.cancel)
                        .foregroundColor(Color(UIColor.label))
                })
                Spacer()
                Button(action: {
                    model.removeAccount(statePublisher: self.state)
                }, label: {
                    Text(L10n.Global.remove)
                        .foregroundColor(Color.jamiFailure)
                })
            }
        }
    }
}

struct EditPasswordView: View {
    @Binding var password: String
    var onDisappearAction: () -> Void

    var body: some View {
        Form {
            Section {
                PasswordFieldView(text: $password, placeholder: L10n.Global.password)
            }
        }
        .navigationTitle(L10n.Global.editPassword)
        .onDisappear {
            onDisappearAction()
        }
    }
}
