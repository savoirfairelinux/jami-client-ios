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

struct SmartListContentView: View {
    @ObservedObject var model: ConversationsViewModel
    let stateEmitter: ConversationStatePublisher
    @ObservedObject var requestsModel: RequestsViewModel
    /// Called (in `.list` mode) to re-open search when returning to a conversation
    /// that was opened from search results.
    var onRestoreSearch: (() -> Void)?
    var onAddContact: (() -> Void)?
    @Environment(\.sizeCategory) private var sizeCategory

    private var conversationsView: ConversationsView {
        ConversationsView(model: model, stateEmitter: stateEmitter)
    }

    var body: some View {
        listContent
    }

    private var listContent: some View {
        List {
            if !model.searchFlow.isActive {
                smartListTopView
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                conversationsView
            }
        }
        .listStyle(.plain)
        .overlay {
            if showsNoConversations {
                noConversationsView()
            }
        }
        .pinnedTopBar {
            if !model.categories.isEmpty {
                ConversationCategoryBar(categories: model.categories,
                                        selected: model.category,
                                        unread: model.unreadCategories,
                                        select: { [weak model] category in model?.select(category) })
            }
        }
        .id(model.currentAccountId)
        .onAppear { [weak model] in
            guard let model = model else { return }
            if model.smartListDidReappear() {
                onRestoreSearch?()
            }
        }
        .sheet(isPresented: $requestsModel.requestViewOpened) {
            RequestsView(model: requestsModel)
        }
    }

    private var showsNoConversations: Bool {
        !model.searchFlow.isActive
            && model.conversationsLoaded
            && model.filteredConversations.isEmpty
            && model.searchQuery.isEmpty
            && requestsModel.unreadRequests == 0
            && model.connectionState != .none
    }

    @ViewBuilder private var smartListTopView: some View {
        if requestsModel.unreadRequests > 0 || model.connectionState == .none {
            VStack {
                if model.connectionState == .none {
                    networkSettingsButton()
                }
                if requestsModel.unreadRequests > 0 {
                    RequestsIndicatorView(model: requestsModel)
                        .onTapGesture { [weak requestsModel] in
                            requestsModel?.presentRequests()
                        }
                }
            }
            .padding(.bottom)
            .listRowInsets(EdgeInsets(top: 0, leading: 15, bottom: 5, trailing: 15))
            .hideRowSeparator()
        }
    }

    private func networkSettingsButton() -> some View {
        HStack {
            networkInfo()
            Spacer()
                .frame(width: 15)
            Image(systemName: "gear")
                .resizable()
                .frame(width: 30, height: 30)
                .foregroundColor(.white)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity)
        .background(Color.networkAlertBackground)
        .cornerRadius(12)
        .onTapGesture {
            openSettings()
        }
    }

    private func networkInfo() -> some View {
        VStack(spacing: 5) {
            Text(L10n.Smartlist.noNetworkConnectivity)
                .multilineTextAlignment(.center)
                .foregroundColor(.white)
            Text(L10n.Smartlist.cellularAccess)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundColor(.white)
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url, completionHandler: nil)
        }
    }

    private func noConversationsView() -> some View {
        let emptyStateSpacing: CGFloat = 16
        let textSpacing: CGFloat = 7
        let iconSize: CGFloat = 40
        let textHorizontalPadding: CGFloat = sizeCategory.isAccessibilityCategory ? 16 : 48
        return VStack(spacing: emptyStateSpacing) {
            Spacer()
            Image(systemName: model.category.emptyStateSymbol)
                .font(.system(size: iconSize))
                .foregroundColor(Color.jami)
                .accessibilityHidden(true)
            VStack(spacing: textSpacing) {
                Text(model.category.emptyStateTitle)
                    .font(.body.weight(.semibold))
                    .foregroundColor(Color(UIColor.label))
                Text(model.category.emptyStateSubtitle(isSipAccount: model.isSipAccount()))
                    .font(.footnote)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, textHorizontalPadding)
            noConversationsActions()
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(UIColor.systemBackground))
    }

    @ViewBuilder
    private func noConversationsActions() -> some View {
        let buttonIconSize: CGFloat = 18
        let buttonSpacing: CGFloat = 8
        switch model.category {
        case .groups:
            noConversationsButton(symbol: "person.2", title: L10n.Smartlist.newGroup, iconSize: buttonIconSize) { [weak stateEmitter] in
                stateEmitter?.createSwarm()
            }
        case .all, .contacts:
            HStack(spacing: buttonSpacing) {
                noConversationsButton(symbol: "plus", title: L10n.Smartlist.addContact, iconSize: buttonIconSize) {
                    onAddContact?()
                }
                if !model.isSipAccount() {
                    ShareButtonView(infoToShare: model.accountInfoToShare) {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: buttonIconSize, height: buttonIconSize)
                            .foregroundColor(.jami)
                            .padding(.horizontal, 12)
                            .frame(maxHeight: .infinity)
                            .background(Color.jamiTertiaryControl)
                            .cornerRadius(12)
                            .accessibilityLabel(L10n.Smartlist.shareJamiId)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        case .feeds:
            noConversationsButton(symbol: "dot.radiowaves.left.and.right", title: L10n.Smartlist.newFeed, iconSize: buttonIconSize) { [weak stateEmitter] in
                stateEmitter?.createFeed()
            }
        }
    }

    private func noConversationsButton(symbol: String, title: String, iconSize: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
                    .foregroundColor(.jami)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.callout)
                    .foregroundColor(Color(UIColor.label))
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(Color.jamiTertiaryControl)
            .cornerRadius(12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }
}
