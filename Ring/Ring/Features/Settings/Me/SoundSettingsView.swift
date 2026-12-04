/*
 * Copyright (C) 2026 Savoir-faire Linux Inc.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301 USA.
 */

import SwiftUI
import UniformTypeIdentifiers

struct SoundSettingsView: View {
    @StateObject var model: SoundSettingsVM

    init(injectionBag: InjectionBag, scope: SoundScope) {
        _model = StateObject(wrappedValue: SoundSettingsVM(injectionBag: injectionBag, scope: scope))
    }

    var body: some View {
        List {
            Section(footer: footer) {
                if model.showsMessageSound {
                    NavigationLink(destination: MessageSoundPickerView(model: model)) {
                        SoundValueRow(title: L10n.Sounds.messageSound, value: model.messageSoundName)
                    }
                }
                NavigationLink(destination: RingtonePickerView(model: model)) {
                    SoundValueRow(title: L10n.Sounds.ringtone, value: model.ringtoneName)
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(L10n.Sounds.title)
    }

    @ViewBuilder private var footer: some View {
        if model.followsApp {
            Text(L10n.Sounds.accountExplanation)
        }
    }
}

struct MessageSoundPickerView: View {
    @ObservedObject var model: SoundSettingsVM
    @SwiftUI.State private var isChoosingFile = false

    var body: some View {
        List {
            Section {
                if model.followsApp {
                    CheckmarkOptionRow(title: L10n.Sounds.sameAsApp,
                                       subtitle: model.appMessageSoundName,
                                       isSelected: model.isSelected(nil as MessageSound?)) {
                        model.selectMessageSound(nil)
                    }
                }
                ForEach([MessageSound.systemDefault, .silent], id: \.rawValue) { sound in
                    CheckmarkOptionRow(title: model.title(for: sound), isSelected: model.isSelected(sound)) {
                        model.selectMessageSound(sound)
                    }
                }
            }
            Section(footer: Text(L10n.Sounds.customFooter)) {
                ForEach(model.customSounds) { sound in
                    CheckmarkOptionRow(title: sound.name, isSelected: model.isSelected(.custom)) {
                        model.selectMessageSound(.custom)
                    }
                }
                .onDelete { _ in model.deleteCustomSound() }
                Button {
                    isChoosingFile = true
                } label: {
                    HStack {
                        Text(model.chooseSoundTitle)
                            .foregroundColor(.jami)
                        Spacer()
                        if model.isAddingSound {
                            ProgressView()
                        }
                    }
                }
                .disabled(model.isAddingSound)
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(L10n.Sounds.messageSound)
        .onDisappear { model.stopPreview() }
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.audio]) { model.addSound($0) }
        .alert(isPresented: $model.isShowingAddSoundError) {
            Alert(title: Text(L10n.Sounds.addFailed),
                  message: Text(model.addSoundError ?? ""),
                  dismissButton: .default(Text(L10n.Global.ok)))
        }
    }
}

struct RingtonePickerView: View {
    @ObservedObject var model: SoundSettingsVM

    var body: some View {
        List {
            if model.followsApp {
                Section {
                    CheckmarkOptionRow(title: L10n.Sounds.sameAsApp,
                                       subtitle: model.appRingtoneName,
                                       isSelected: model.isSelected(nil as Ringtone?)) {
                        model.selectRingtone(nil)
                    }
                }
            }
            Section {
                ForEach(Ringtone.all) { ringtone in
                    CheckmarkOptionRow(title: model.title(for: ringtone), isSelected: model.isSelected(ringtone)) {
                        model.selectRingtone(ringtone)
                    }
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(L10n.Sounds.ringtone)
        .onDisappear { model.stopPreview() }
    }
}

struct SoundValueRow: View {
    let title: String
    let value: String
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                    Text(value)
                        .foregroundColor(Color(UIColor.secondaryLabel))
                }
            } else {
                HStack {
                    Text(title)
                    Spacer()
                    Text(value)
                        .foregroundColor(Color(UIColor.secondaryLabel))
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct CheckmarkOptionRow: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundColor(Color(UIColor.label))
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundColor(Color(UIColor.secondaryLabel))
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.jami)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
