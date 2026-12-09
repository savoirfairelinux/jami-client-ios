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

/// Presents what a message's actions open: the share sheet, saving to the
/// photo library or to files, and a document preview.
final class MessageActionPresenter: NSObject {
    weak var presenter: UIViewController?

    private let photoSaver: PhotoLibrarySaving

    init(photoSaver: PhotoLibrarySaving = SystemPhotoLibrarySaver()) {
        self.photoSaver = photoSaver
    }

    func share(items: [Any]) {
        guard let presenter = presenter else { return }
        let activityViewController = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activityViewController.popoverPresentationController?.sourceView = presenter.view
        activityViewController.popoverPresentationController?.permittedArrowDirections = UIPopoverArrowDirection()
        activityViewController.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX,
                                                                                  y: presenter.view.bounds.maxX,
                                                                                  width: 0, height: 0)
        presenter.present(activityViewController, animated: true, completion: nil)
    }

    func saveFile(url: URL) {
        if url.pathExtension.isImageExtension() {
            saveImage(url: url)
        } else {
            saveToDocuments(fileURL: url)
        }
    }

    func openDocument(url: URL) {
        DispatchQueue.main.async {
            let interactionController = UIDocumentInteractionController(url: url)
            interactionController.delegate = self
            interactionController.presentPreview(animated: true)
        }
    }

    private func saveImage(url: URL) {
        photoSaver.saveImageWithAuthCheck(
            url: url,
            onSuccess: { UINotificationFeedbackGenerator().notificationOccurred(.success) },
            onError: { [weak self] _ in
                DispatchQueue.main.async {
                    self?.showSaveErrorAlert()
                }
            },
            onAccessDenied: { [weak self] in
                DispatchQueue.main.async {
                    self?.showPhotoAccessAlert()
                }
            }
        )
    }

    private func saveToDocuments(fileURL: URL) {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let documentPicker = UIDocumentPickerViewController(forExporting: [fileURL], asCopy: true)
        documentPicker.modalPresentationStyle = .formSheet
        presenter?.present(documentPicker, animated: true)
    }

    private func showSaveErrorAlert() {
        let alert = UIAlertController(
            title: L10n.Conversation.errorSavingImage,
            message: L10n.Conversation.errorSavingImageMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: L10n.Global.ok, style: .default))
        presenter?.present(alert, animated: true)
    }

    private func showPhotoAccessAlert() {
        let alert = UIAlertController(
            title: L10n.Alerts.noLibraryPermissionsTitle,
            message: L10n.Conversation.photoAccessRequiredMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: L10n.Actions.goToSettings, style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        })
        alert.addAction(UIAlertAction(title: L10n.Global.cancel, style: .cancel))
        presenter?.present(alert, animated: true)
    }
}

extension MessageActionPresenter: UIDocumentInteractionControllerDelegate {
    func documentInteractionControllerViewControllerForPreview(_ controller: UIDocumentInteractionController) -> UIViewController {
        guard let presenter = presenter else { return UIViewController() }
        return presenter.navigationController ?? presenter
    }
}
