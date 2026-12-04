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
    @ObservedObject var model: FeedCreationModel
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationView {
            Form {
                Section(footer: Text(L10n.FeedCreation.explanation)) {
                    TextField(L10n.FeedCreation.namePlaceholder, text: $model.name)
                        .focused($isNameFocused)
                        .submitLabel(.next)
                    TextField(L10n.Swarmcreation.addDescription, text: $model.description)
                }
            }
            .navigationTitle(L10n.FeedCreation.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.Global.cancel) {
                        model.cancel()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.Global.create) {
                        model.create()
                    }
                    .disabled(!model.canCreate)
                }
            }
            .onAppear {
                isNameFocused = true
            }
        }
        .navigationViewStyle(.stack)
        .accentColor(.jami)
    }
}
