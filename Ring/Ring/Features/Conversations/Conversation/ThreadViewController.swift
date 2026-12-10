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

import UIKit
import SwiftUI

struct ThreadView: View {
    @ObservedObject var viewModel: ThreadViewModel

    var body: some View {
        MessagePaneView(model: viewModel.messagePane)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(L10n.Conversation.threadTitle)
                            .bold()
                            .lineLimit(1)
                        if !viewModel.conversationName.isEmpty {
                            Text(viewModel.conversationName)
                                .font(.footnote)
                                .foregroundColor(.conversationSecondaryText)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
            }
    }
}

final class ThreadViewController: UIHostingController<ThreadView> {
    let viewModel: ThreadViewModel
    private lazy var messagePanePresenter = MessagePanePresenter(messagePane: viewModel.messagePane, host: self)
    /// Set when the thread is shown beside its conversation, which closes it.
    var close: (() -> Void)?

    init(viewModel: ThreadViewModel) {
        self.viewModel = viewModel
        super.init(rootView: ThreadView(viewModel: viewModel))
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // Over an open media preview, present from the preview.
    override func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        if let host = viewModel.messagePane.actionHandler.mediaPreviewPresentationHost?() {
            host.present(viewControllerToPresent, animated: flag, completion: completion)
        } else {
            super.present(viewControllerToPresent, animated: flag, completion: completion)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.systemBackground
        messagePanePresenter.start()
        if let close = close {
            installTrailingBarItem(UIBarButtonItem(systemItem: .close, primaryAction: UIAction { _ in close() }))
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        view.endEditing(true)
    }
}

extension ThreadViewController: ContactPickerDismissHandler {
    // The screen's tap recognizer would take the picker's taps.
    func contactPickerWillPresent() {
        messagePanePresenter.pauseScreenTap()
    }

    func contactPickerDidDismiss() {
        messagePanePresenter.resumeScreenTap()
    }
}
