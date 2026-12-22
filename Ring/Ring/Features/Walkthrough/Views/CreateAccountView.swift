/*
 *  Copyright (C) 2024 Savoir-faire Linux Inc.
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

struct CreateAccountView: View {
    @StateObject var viewModel: CreateAccountVM
    let dismissHandler = DismissHandler()
    let createAction: (String, String, String, UIImage?) -> Void

    @SwiftUI.State private var name = ""
    @SwiftUI.State private var profileImage: UIImage?
    @SwiftUI.State private var profileName = ""
    @SwiftUI.State private var encryptionEnabled = false
    @SwiftUI.State private var password = ""
    @SwiftUI.State private var passwordConfirm = ""
    @FocusState private var isUsernameFocused: Bool

    init(injectionBag: InjectionBag,
         createAction: @escaping (String, String, String, UIImage?) -> Void) {
        _viewModel = StateObject(wrappedValue: CreateAccountVM(with: injectionBag))
        self.createAction = createAction
    }

    private var passwordsDoNotMatch: Bool {
        !passwordConfirm.isEmpty && password != passwordConfirm
    }

    private var isCreateButtonDisabled: Bool {
        encryptionEnabled && (password.isEmpty || password != passwordConfirm)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                Text(viewModel.subtitle)
                    .font(.subheadline)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 36)
                    .padding(.bottom, 16)
                    .accessibilityIdentifier(AccessibilityIdentifiers.createAccountSubtitle)
                VStack(alignment: .leading, spacing: 12) {
                    IdentityAvatarPicker(image: $profileImage)
                    if !viewModel.isAnonymous {
                        usernameField
                    }
                    IdentityDisplayNameField(name: $profileName)
                }
                .padding()
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(12)
                createButton
                    .padding(.top, 20)
                options
                    .padding(.top, 12)
                    .padding(.horizontal)
            }
            .padding()
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { OnboardingBackground() }
        .onChange(of: name) { newValue in
            viewModel.usernameUpdated(to: newValue)
        }
    }

    private var usernameField: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(L10n.Global.username, text: $name)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.username)
                .focused($isUsernameFocused)
                .padding(12)
                .background(Color(UIColor.tertiarySystemGroupedBackground))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.jamiFailure, lineWidth: 1)
                        .opacity(viewModel.usernameHasError ? 1 : 0)
                )
                .accessibilityIdentifier(AccessibilityIdentifiers.usernameTextField)
            // The validation message replaces the helper to avoid two stacked texts.
            if viewModel.usernameMessage.isEmpty {
                Text(L10n.Identity.registerUsernameHelp)
                    .font(.footnote)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(AccessibilityIdentifiers.registerUsernameHelp)
            } else {
                Text(viewModel.usernameMessage)
                    .font(.footnote)
                    .foregroundColor(usernameMessageColor)
                    .accessibilityIdentifier(AccessibilityIdentifiers.createAccountErrorLabel)
            }
        }
    }

    private var usernameMessageColor: Color {
        if viewModel.usernameHasError {
            return Color.jamiFailure
        }
        if viewModel.usernameValidationState.isAvailable {
            return Color.jamiSuccess
        }
        return Color(UIColor.secondaryLabel)
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(L10n.Identity.encryptMyIdentity, isOn: $encryptionEnabled)
                .tint(.jami)
                .frame(minHeight: 44)
                .accessibilityIdentifier(AccessibilityIdentifiers.encryptIdentitySwitch)
            if encryptionEnabled {
                VStack(alignment: .leading, spacing: 12) {
                    PasswordFieldView(text: $password,
                                      placeholder: L10n.Global.enterPassword)
                        .padding(12)
                        .background(Color(UIColor.tertiarySystemGroupedBackground))
                        .cornerRadius(8)
                    PasswordFieldView(text: $passwordConfirm,
                                      placeholder: L10n.Global.confirmPassword)
                        .padding(12)
                        .background(Color(UIColor.tertiarySystemGroupedBackground))
                        .cornerRadius(8)
                    if passwordsDoNotMatch {
                        Text(L10n.AccountPage.passwordsDoNotMatch)
                            .font(.footnote)
                            .foregroundColor(Color.jamiFailure)
                    }
                }
                .padding(.vertical, 8)
            }
            Toggle(L10n.Identity.createAnonymous, isOn: Binding(
                get: { viewModel.isAnonymous },
                set: { anonymous in
                    withAnimation {
                        name = ""
                        viewModel.setAnonymous(anonymous)
                    }
                }
            ))
            .tint(.jami)
            .frame(minHeight: 44)
            .accessibilityIdentifier(AccessibilityIdentifiers.anonymousIdentitySwitch)
        }
        .onChange(of: encryptionEnabled) { enabled in
            if !enabled {
                password = ""
                passwordConfirm = ""
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Button(L10n.Global.cancel) {
                dismissHandler.dismissView()
            }
            .foregroundColor(.jami)
            .frame(minHeight: 44)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(AccessibilityIdentifiers.cancelCreatingAccount)

            Text(L10n.Identity.createTitle)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(AccessibilityIdentifiers.createAccountTitle)
        }
    }

    private var createButton: some View {
        Button {
            guard let username = viewModel.usernameForCreation() else {
                isUsernameFocused = true
                return
            }
            dismissHandler.dismissView()
            createAction(username,
                         encryptionEnabled ? password : "",
                         profileName.trimmingCharacters(in: .whitespacesAndNewlines),
                         profileImage)
        } label: {
            Text(L10n.Identity.createAction)
                .fontWeight(.semibold)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundColor(Color(UIColor.systemBackground))
                .background(Color.jamiButtonPrimary)
                .cornerRadius(12)
        }
        .disabled(isCreateButtonDisabled)
        .opacity(isCreateButtonDisabled ? 0.5 : 1)
        .accessibilityIdentifier(AccessibilityIdentifiers.joinButton)
    }
}
