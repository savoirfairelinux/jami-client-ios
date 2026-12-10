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
import PhotosUI
import UniformTypeIdentifiers

/// Presents the camera, photo library and document pickers for a composer and
/// adds what is picked to its draft.
final class AttachmentPickerPresenter: NSObject {
    weak var presenter: UIViewController?

    private let composer: MessagePanelVM

    init(composer: MessagePanelVM) {
        self.composer = composer
    }

    func takePhoto() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { return }
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.sourceType = .camera
        imagePicker.cameraDevice = .rear
        imagePicker.modalPresentationStyle = .overFullScreen
        presenter?.present(imagePicker, animated: false, completion: nil)
    }

    func pickFromLibrary() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            var config = PHPickerConfiguration()
            config.selectionLimit = 0
            let pickerViewController = PHPickerViewController(configuration: config)
            pickerViewController.delegate = self
            self.presenter?.present(pickerViewController, animated: true, completion: nil)
        }
    }

    func pickDocument() {
        let documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.item])
        documentPicker.delegate = self
        documentPicker.modalPresentationStyle = .formSheet
        presenter?.present(documentPicker, animated: true, completion: nil)
    }

    private static func fixImageOrientation(image: UIImage) -> UIImage {
        UIGraphicsBeginImageContext(image.size)
        image.draw(at: .zero)
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return newImage ?? image
    }

    private static func assetType(of itemProvider: NSItemProvider) -> FileTransferType {
        if itemProvider.hasItemConformingToTypeIdentifier(UTType.gif.identifier) {
            return .gif
        } else if itemProvider.canLoadObject(ofClass: UIImage.self) {
            return .image
        } else if itemProvider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
            return .video
        } else {
            return .unknown
        }
    }
}

extension AttachmentPickerPresenter: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true, completion: nil)
        results.forEach { result in
            let imageFileName: String = result.itemProvider.suggestedName ?? "file"
            let provider = result.itemProvider
            switch Self.assetType(of: provider) {
            case .gif:
                let displayName = imageFileName + ".gif"
                composer.attach(displayName: displayName, kind: .image) { completion in
                    provider.loadDataRepresentation(forTypeIdentifier: UTType.gif.identifier) { (data, _) in
                        completion(data.map { .data(displayName: displayName, data: $0) })
                    }
                }
            case .image:
                let displayName = imageFileName + ".jpeg"
                composer.attach(displayName: displayName, kind: .image) { completion in
                    provider.loadObject(ofClass: UIImage.self) { (object, _) in
                        completion((object as? UIImage)?.jpegData(compressionQuality: 0.5).map { .data(displayName: displayName, data: $0) })
                    }
                }
            case .video:
                let displayName = imageFileName + ".mov"
                composer.attach(displayName: displayName, kind: .video) { completion in
                    provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { (url, _) in
                        completion(url.flatMap { self.composer.fileContent(copying: $0, displayName: displayName) })
                    }
                }
            default:
                break
            }
        }
    }
}

extension AttachmentPickerPresenter: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true, completion: nil)
        let image: UIImage?
        if let edited = info[.editedImage] as? UIImage {
            image = edited
        } else {
            image = (info[.originalImage] as? UIImage).map(Self.fixImageOrientation)
        }
        let imageFileName = "IMG.jpeg"
        guard let imageData = image?.jpegData(compressionQuality: 0.5) else { return }
        composer.attach(displayName: imageFileName, kind: .image) { $0(.data(displayName: imageFileName, data: imageData)) }
    }
}

extension AttachmentPickerPresenter: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first, url.startAccessingSecurityScopedResource() else { return }
        let fileName = url.absoluteURL.lastPathComponent
        let isImage = UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) ?? false
        composer.attach(displayName: fileName, kind: isImage ? .image : .document) { completion in
            DispatchQueue.global(qos: .userInitiated).async {
                let content = self.composer.fileContent(copying: url, displayName: fileName)
                url.stopAccessingSecurityScopedResource()
                completion(content)
            }
        }
    }
}
