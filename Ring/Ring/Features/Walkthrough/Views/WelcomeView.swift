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

struct WelcomeView: View, StateEmittingView {
    typealias StateEmitterType = StatePublisher<WalkthroughState>

    @StateObject var viewModel: WelcomeVM
    let notCancelable: Bool
    var stateEmitter = StatePublisher<WalkthroughState>()
    @SwiftUI.State var showImportOptions = false
    @SwiftUI.State var showAdvancedOptions = false

    init(injectionBag: InjectionBag,
         notCancelable: Bool) {
        self.notCancelable = notCancelable
        _viewModel = StateObject(wrappedValue:
                                    WelcomeVM(with: injectionBag))
    }

    @Environment(\.verticalSizeClass)
    var verticalSizeClass
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize

    var body: some View {
        ZStack {
            Group {
                if verticalSizeClass == .compact && !dynamicTypeSize.isAccessibilitySize {
                    HorizontalView(showImportOptions: $showImportOptions,
                                   showAdvancedOptions: $showAdvancedOptions,
                                   model: viewModel,
                                   stateEmitter: stateEmitter)
                } else {
                    PortraitView(showImportOptions: $showImportOptions,
                                 showAdvancedOptions: $showAdvancedOptions,
                                 model: viewModel,
                                 stateEmitter: stateEmitter)
                }
            }
            .padding()
            AboutButton(model: viewModel,
                        stateEmitter: stateEmitter)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.horizontal)
            alertView()
                .ignoresSafeArea()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if !notCancelable {
                    cancelButton()
                }
            }
        }
        .background { OnboardingBackground() }
    }

    @ViewBuilder
    func alertView() -> some View {
        switch viewModel.creationState {
        case .initial, .unknown, .success:
            EmptyView()
        case .started:
            loadingView()
        case .timeOut:
            timeOutAlert()
        case .nameNotRegistered:
            registrationErrorAlert()
        case .error(let error):
            accountCreationErrorAlert(error: error)
        }
    }

    @ViewBuilder
    func accountCreationErrorAlert(error: AccountCreationError) -> some View {
        CustomAlert(content: { AlertFactory
            .alertWithOkButton(title: error.title,
                               message: error.message,
                               action: { [weak viewModel] in
                                guard let viewModel = viewModel else { return }
                                viewModel.creationState = .initial
                               })
        })
    }

    @ViewBuilder
    func registrationErrorAlert() -> some View {
        let title = L10n.CreateAccount.usernameNotRegisteredTitle
        let message = L10n.CreateAccount.usernameNotRegisteredMessage
        CustomAlert(content: { AlertFactory
            .alertWithOkButton(title: title,
                               message: message,
                               action: {[weak viewModel, weak stateEmitter] in
                                guard let viewModel = viewModel,
                                      let stateEmitter = stateEmitter else { return }
                                viewModel.finish(stateHandler: stateEmitter)
                               })
        })
    }

    @ViewBuilder
    func timeOutAlert() -> some View {
        let title = L10n.CreateAccount.timeoutTitle
        let message = L10n.CreateAccount.timeoutMessage
        CustomAlert(content: { AlertFactory
            .alertWithOkButton(title: title,
                               message: message,
                               action: {[weak viewModel, weak stateEmitter] in
                                guard let viewModel = viewModel,
                                      let stateEmitter = stateEmitter else { return }
                                viewModel.finish(stateHandler: stateEmitter)
                               })
        })
    }

    @ViewBuilder
    func loadingView() -> some View {
        CustomAlert(content: { AlertFactory.createLoadingView() })
    }

    func cancelButton() -> some View {
        Button(action: { [weak viewModel, weak stateEmitter] in
            guard let viewModel = viewModel,
                  let stateEmitter = stateEmitter else { return }
            viewModel.finish(stateHandler: stateEmitter)
        }, label: {
            Text(L10n.Global.cancel)
                .foregroundColor(Color.jami)
        })
    }
}
struct OnboardingBackground: View {
    var body: some View {
        GeometryReader { proxy in
            Image("onboardingBackground")
                .resizable()
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .opacity(0.5)
        }
        .background(Color(UIColor.systemGroupedBackground))
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct HorizontalView: View {
    @Binding var showImportOptions: Bool
    @Binding var showAdvancedOptions: Bool
    var model: WelcomeVM
    let stateEmitter: StatePublisher<WalkthroughState>
    var body: some View {
        HStack(spacing: 30) {
            VStack {
                Spacer()
                HeaderView()
                Spacer()
            }
            ScrollView {
                ButtonsView(showImportOptions: $showImportOptions,
                            showAdvancedOptions: $showAdvancedOptions,
                            model: model,
                            stateEmitter: stateEmitter)
                    .padding(.vertical, 16)
            }
            .frame(maxWidth: 500)
        }
    }
}

struct PortraitView: View {
    @Binding var showImportOptions: Bool
    @Binding var showAdvancedOptions: Bool
    var model: WelcomeVM
    let stateEmitter: StatePublisher<WalkthroughState>
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HeaderView()
                    .padding(.top, 48)
                    .padding(.bottom, 40)
                ButtonsView(showImportOptions: $showImportOptions,
                            showAdvancedOptions: $showAdvancedOptions,
                            model: model,
                            stateEmitter: stateEmitter)
                    .padding(.bottom, 44)
            }
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)
        }
    }
}

struct HeaderView: View {
    var body: some View {
        VStack {
            Image("jamiGnupackage")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 80)
                .accessibilityLabel(L10n.Accessibility.welcomeToJamiTitle)
                .accessibilityHidden(true)
        }
    }
}

struct ButtonsView: View {
    @Binding var showImportOptions: Bool
    @Binding var showAdvancedOptions: Bool
    var model: WelcomeVM
    let stateEmitter: StatePublisher<WalkthroughState>

    var body: some View {
        VStack(spacing: 12) {
            button(L10n.Identity.getStarted,
                   action: {[weak model, weak stateEmitter] in
                    guard let model = model,
                          let stateEmitter = stateEmitter else { return }
                    model.openAccountCreation(stateHandler: stateEmitter)
                   })
                .accessibilityIdentifier(AccessibilityIdentifiers.joinJamiButton)

            secondaryButton(L10n.Identity.alreadyOnJami, action: {
                withAnimation {
                    showImportOptions.toggle()
                }
            })

            if showImportOptions {
                expandedbutton(L10n.Welcome.linkDevice, action: {[weak model, weak stateEmitter] in
                    guard let model = model,
                          let stateEmitter = stateEmitter else { return }
                    model.openLinkDevice(stateHandler: stateEmitter)
                })
                expandedbutton(L10n.Welcome.linkBackup, action: {[weak model, weak stateEmitter] in
                    guard let model = model,
                          let stateEmitter = stateEmitter else { return }
                    model.openImportArchive(stateHandler: stateEmitter)
                })
                expandedbutton(L10n.Welcome.connectToJAMS, action: {[weak model, weak stateEmitter] in
                    guard let model = model,
                          let stateEmitter = stateEmitter else { return }
                    model.openJAMS(stateHandler: stateEmitter)
                })
            }

            advancedButton(L10n.Identity.advanced, action: {
                withAnimation {
                    showAdvancedOptions.toggle()
                }
            })

            if showAdvancedOptions {
                expandedbutton(L10n.Account.createSipAccount, action: {[weak model, weak stateEmitter] in
                    guard let model = model,
                          let stateEmitter = stateEmitter else { return }
                    model.openSIP(stateHandler: stateEmitter)
                })
            }
            claims
                .padding(.top, 36)
        }
        .padding(.horizontal)
    }

    private var claims: some View {
        let claims = [L10n.Identity.noPhone, L10n.Identity.noEmail, L10n.Identity.noAds,
                      L10n.Identity.noStolenData, L10n.Identity.noAlgorithm,
                      L10n.Identity.noServer, L10n.Identity.free]
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 135))], spacing: 8) {
            ForEach(claims.indices, id: \.self) { index in
                Text(claims[index])
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(12)
            }
        }
    }

    private func button(_ title: String,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(12)
                .frame(maxWidth: 500, minHeight: 44)
                .background(Color.jamiButtonPrimary)
                .foregroundColor(Color(UIColor.systemBackground))
                .cornerRadius(12)
        }
    }

    private func secondaryButton(_ title: String,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(12)
                .frame(maxWidth: 500, minHeight: 44)
                .foregroundColor(.primary)
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .inset(by: 0.5)
                        .stroke(Color.primary, lineWidth: 1)
                )
        }
    }

    private func expandedbutton(_ title: String,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(12)
                .frame(maxWidth: 500)
                .foregroundColor(.primary)
                .frame(maxWidth: 500, minHeight: 44)
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .inset(by: 1)
                        .stroke(Color.primary.opacity(0.25), lineWidth: 1)
                )
        }
    }

    private func advancedButton(_ title: String,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(12)
                .frame(maxWidth: 500, minHeight: 44)
                .foregroundColor(.primary)
        }
    }
}

struct AboutButton: View {
    var model: WelcomeVM
    let stateEmitter: StatePublisher<WalkthroughState>
    var body: some View {
        Button(action: {[weak model, weak stateEmitter] in
            guard let model = model,
                  let stateEmitter = stateEmitter else { return }
            model.openAboutJami(stateHandler: stateEmitter)
        }, label: {
            Image(systemName: "info.circle")
                .font(.title2)
                .foregroundColor(.jami)
                .frame(width: 44, height: 44)
        })
        .accessibilityLabel(L10n.Smartlist.aboutJami)
    }
}
