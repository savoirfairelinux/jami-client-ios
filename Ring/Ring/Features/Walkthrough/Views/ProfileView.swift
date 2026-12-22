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

struct IdentityProfileFields: View {
    @Binding var name: String
    @Binding var image: UIImage?
    let subtitle: String?

    init(name: Binding<String>, image: Binding<UIImage?>, subtitle: String? = nil) {
        _name = name
        _image = image
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            IdentityAvatarPicker(image: $image)
            IdentityDisplayNameField(name: $name, subtitle: subtitle)
        }
    }
}

struct IdentityAvatarPicker: View {
    @Binding var image: UIImage?
    @SwiftUI.State private var showingImageOptions = false
    @SwiftUI.State private var imagePickerType: PhotoSheetType?

    var body: some View {
        Button {
            hideKeyboard()
            showingImageOptions = true
        } label: {
            Group {
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .resizable()
                        .scaledToFit()
                        .foregroundColor(.jami)
                }
            }
            .frame(width: 80, height: 80)
            .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(L10n.Accessibility.profilePicturePicker)
        .accessibilityIdentifier(AccessibilityIdentifiers.identityAvatarPicker)
        .confirmationDialog(L10n.Accessibility.profilePicturePicker, isPresented: $showingImageOptions) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button(L10n.Alerts.profileTakePhoto) { imagePickerType = .picture }
            }
            Button(L10n.Alerts.profileUploadPhoto) { imagePickerType = .gallery }
            if image != nil {
                Button(L10n.Global.remove, role: .destructive) { image = nil }
            }
            Button(L10n.Global.cancel, role: .cancel) {}
        }
        .sheet(item: $imagePickerType) { type in
            ImagePicker(sourceType: type == .picture ? .camera : .photoLibrary,
                        showingType: $imagePickerType, image: $image)
        }
    }
}

struct IdentityDisplayNameField: View {
    @Binding var name: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.Identity.displayName)
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundColor(Color(UIColor.secondaryLabel))
                    .fixedSize(horizontal: false, vertical: true)
            }
            TextField(L10n.Identity.displayName, text: $name)
                .textContentType(.name)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { hideKeyboard() }
                .padding(12)
                .background(Color(UIColor.tertiarySystemGroupedBackground))
                .cornerRadius(8)
                .accessibilityIdentifier(AccessibilityIdentifiers.identityDisplayName)
        }
    }
}
