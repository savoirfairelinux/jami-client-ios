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

    init(injectionBag: InjectionBag,
         createAction: @escaping (String, String, String, UIImage?) -> Void) {
        _viewModel = StateObject(wrappedValue: CreateAccountVM(with: injectionBag))
        self.createAction = createAction
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                Text(L10n.Identity.createSubtitle)
                    .font(.subheadline)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 36)
                    .padding(.bottom, 16)
                VStack(alignment: .leading, spacing: 12) {
                    IdentityProfileFields(name: $profileName, image: $profileImage)
                    TextField(L10n.Global.username, text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.username)
                        .padding(12)
                        .background(Color(UIColor.tertiarySystemGroupedBackground))
                        .cornerRadius(8)
                        .accessibilityIdentifier(AccessibilityIdentifiers.usernameTextField)
                    Text(L10n.Identity.usernameHelp)
                        .font(.footnote)
                        .foregroundColor(Color(UIColor.secondaryLabel))
                    if !viewModel.usernameValidationState.message.isEmpty {
                        Text(viewModel.usernameValidationState.message)
                            .font(.footnote)
                            .foregroundColor(Color(viewModel.usernameValidationState.textColor))
                            .accessibilityIdentifier(AccessibilityIdentifiers.createAccountErrorLabel)
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(12)
                createButton
                    .padding(.top, 20)
            }
            .padding()
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .onChange(of: name) { newValue in
            viewModel.usernameUpdated(to: newValue)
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
            dismissHandler.dismissView()
            createAction(name, "", profileName.trimmingCharacters(in: .whitespacesAndNewlines), profileImage)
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
        .disabled(viewModel.isJoinButtonDisabled)
        .opacity(viewModel.isJoinButtonDisabled ? 0.5 : 1)
        .accessibilityIdentifier(AccessibilityIdentifiers.joinButton)
    }
}
