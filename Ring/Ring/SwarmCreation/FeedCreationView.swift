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

import SwiftUI

struct FeedCreationView: View {
    private enum Layout {
        static let identitySpacing: CGFloat = 14
        static let identityInsets = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        static let descriptionInsets = EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)
        static let descriptionMinHeight: CGFloat = 38
    }

    @ObservedObject var model: FeedCreationModel
    @FocusState private var isNameFocused: Bool
    @SwiftUI.State private var showingAvatarOptions = false
    @SwiftUI.State private var imagePickerType: PhotoSheetType?
    @SwiftUI.State private var selectedImage: UIImage?

    var body: some View {
        NavigationView {
            Form {
                Section(footer: Text(L10n.FeedCreation.explanation)) {
                    HStack(spacing: Layout.identitySpacing) {
                        ConversationProfileEditorAvatar(avatar: model.avatar,
                                                        placeholderSystemName: "dot.radiowaves.left.and.right",
                                                        metrics: .inline,
                                                        showingOptions: $showingAvatarOptions)
                        TextField(L10n.FeedCreation.namePlaceholder, text: $model.name)
                            .font(.title3)
                            .textInputAutocapitalization(.words)
                            .focused($isNameFocused)
                            .accessibilityLabel(L10n.ProfileEditor.name)
                    }
                    .listRowInsets(Layout.identityInsets)
                    ProfileDescriptionEditor(text: $model.description,
                                             minHeight: Layout.descriptionMinHeight)
                        .listRowInsets(Layout.descriptionInsets)
                }

                Section(header: Text(L10n.FeedCreation.audienceHeader),
                        footer: Text(L10n.FeedCreation.audienceFooter)) {
                    ForEach(FeedAudience.allCases, id: \.self) { audience in
                        CheckmarkOptionRow(title: audience.title,
                                           subtitle: audience.detail,
                                           isSelected: model.audience == audience) {
                            model.audience = audience
                        }
                    }
                }
            }
            .navigationTitle(L10n.FeedCreation.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Global.cancel, action: model.cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.Global.create, action: model.create)
                        .disabled(!model.canCreate)
                }
            }
            .onAppear {
                isNameFocused = true
            }
        }
        .navigationViewStyle(.stack)
        .accentColor(.jami)
        .confirmationDialog("", isPresented: $showingAvatarOptions, titleVisibility: .hidden) {
            if model.canTakePhoto {
                Button(L10n.Alerts.profileTakePhoto) { imagePickerType = .picture }
            }
            Button(L10n.Alerts.profileUploadPhoto) { imagePickerType = .gallery }
            if model.avatar != nil {
                Button(L10n.ProfileEditor.removePicture, role: .destructive, action: model.removeAvatar)
            }
            Button(L10n.Global.cancel, role: .cancel) {}
        }
        .sheet(item: $imagePickerType) { type in
            ImagePicker(sourceType: type == .gallery ? .photoLibrary : .camera,
                        showingType: $imagePickerType,
                        image: $selectedImage)
        }
        .onChange(of: selectedImage) { image in
            guard let image else { return }
            model.avatar = image
            selectedImage = nil
        }
        .alert(L10n.FeedCreation.error, isPresented: $model.creationFailed) {}
    }
}

private extension FeedAudience {
    var title: String {
        switch self {
        case .sharedOnly: return L10n.FeedCreation.audienceSharedOnly
        case .allContacts: return L10n.FeedCreation.audienceAllContacts
        }
    }

    var detail: String {
        switch self {
        case .sharedOnly: return L10n.FeedCreation.audienceSharedOnlyDetail
        case .allContacts: return L10n.FeedCreation.audienceAllContactsDetail
        }
    }
}
