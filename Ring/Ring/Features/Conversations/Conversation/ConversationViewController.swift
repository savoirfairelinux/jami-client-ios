/*
 *  Copyright (C) 2017-2026 Savoir-faire Linux Inc.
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
import RxSwift
import Combine
import SwiftyBeaver
import Photos
import MobileCoreServices
import SwiftUI
import RxRelay
import CoreLocation
import UniformTypeIdentifiers
import CoreGraphics

enum ConversationNavBarLayout {
    static let avatarSize: CGFloat = 30
    static let avatarSpacing: CGFloat = 8

    private static let backButtonSpacing: CGFloat = 20
    private static let titleToTrailingSpacing: CGFloat = 40
    static let windowControlsInset: CGFloat = 120

    static func trailingButtonsWidth(buttonCount: Int) -> CGFloat {
        guard buttonCount > 0 else { return 0 }
        return CGFloat(buttonCount) * NavBarIcon.tapTarget
            + NavBarIcon.groupSpacing * CGFloat(buttonCount - 1)
            + NavBarIcon.groupPadding * 2
    }

    static func titleMaxWidth(barContentWidth: CGFloat,
                              trailingButtonCount: Int,
                              reservesWindowControls: Bool,
                              hasBackButton: Bool) -> CGFloat {
        let avatarBlock = avatarSize + avatarSpacing * 2
        let available = barContentWidth
            - (reservesWindowControls ? windowControlsInset : 0)
            - (hasBackButton ? NavBarIcon.tapTarget + backButtonSpacing : 0)
            - titleToTrailingSpacing
            - avatarBlock
            - trailingButtonsWidth(buttonCount: trailingButtonCount)
        return max(0, available)
    }
}

enum DocumentPickerMode {
    case picking
    case saving
    case none
}

enum ContextMenu: State {
    case forward(message: MessageContentVM)
    case share(items: [Any])
    case saveFile(url: URL)
    case openDocument(url: URL)
    case reply(message: MessageContentVM)
    case delete(message: MessageContentVM)
    case edit(message: MessageContentVM)
    case scrollToReplyTarget(messageId: String)
    case openCollabDocument(documentId: String, name: String)
    case openThread(rootId: String, focusMessageId: String?)
}

// swiftlint:disable type_body_length
class ConversationViewController: UIHostingController<ConversationContainerView>,
                                  UIImagePickerControllerDelegate,
                                  UINavigationControllerDelegate,
                                  PHPickerViewControllerDelegate {

    let disposeBag = DisposeBag()
    let log = SwiftyBeaver.self
    let photoSaver: PhotoLibrarySaving = SystemPhotoLibrarySaver()

    var viewModel: ConversationViewModel!
    var currentDocumentPickerMode: DocumentPickerMode = .none

    let tapAction = BehaviorRelay<Bool>(value: false)
    var screenTapRecognizer: UITapGestureRecognizer!

    private lazy var locationManager: CLLocationManager = { return CLLocationManager() }()

    private weak var threadColumn: UINavigationController?
    private let threadColumnWidth: CGFloat = 375

    private var isLocationSharingDurationLimited: Bool {
        return UserDefaults.standard.bool(forKey: limitLocationSharingDurationKey)
    }
    private var locationSharingDuration: Int {
        return UserDefaults.standard.integer(forKey: locationSharingDurationKey)
    }

    convenience init(viewModel: ConversationViewModel) {
        let containerView = ConversationContainerView(viewModel: viewModel)
        self.init(rootView: containerView)
        self.viewModel = viewModel
    }

    override func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        if let host = viewModel?.swiftUIModel.actionHandler.mediaPreviewPresentationHost?() {
            host.present(viewControllerToPresent, animated: flag, completion: completion)
        } else {
            super.present(viewControllerToPresent, animated: flag, completion: completion)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupScreenTap()
        setupBindings()
        installTrailingBarItems()
        subscribeMessagePanelState()
        subscribeContextMenuState()
        subscribeLastMessage()
        view.backgroundColor = UIColor.systemBackground
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateNavBarContentWidth()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateNavBarContentWidth()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.horizontalSizeClass == .compact {
            closeThreadColumn()
        }
    }

    // MARK: - Thread column

    func showThreadColumn(_ thread: ConversationViewController) {
        closeThreadColumn()
        thread.viewModel.closeThread = { [weak self] in
            self?.closeThreadColumn()
        }
        let navigation = UINavigationController(rootViewController: thread)
        navigation.navigationBar.tintColor = UIColor.jami
        let transparentBar = UINavigationBarAppearance()
        transparentBar.configureWithTransparentBackground()
        navigation.navigationBar.standardAppearance = transparentBar
        navigation.navigationBar.scrollEdgeAppearance = transparentBar
        addChild(navigation)
        let column: UIView = navigation.view
        column.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(column)
        let separator = UIView()
        separator.backgroundColor = UIColor.separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        column.addSubview(separator)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: view.topAnchor),
            column.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            column.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            column.widthAnchor.constraint(equalToConstant: threadColumnWidth),
            separator.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            separator.topAnchor.constraint(equalTo: column.topAnchor),
            separator.bottomAnchor.constraint(equalTo: column.bottomAnchor),
            separator.widthAnchor.constraint(equalToConstant: 1 / max(traitCollection.displayScale, 1))
        ])
        navigation.didMove(toParent: self)
        viewModel.threadColumnWidth = threadColumnWidth
        threadColumn = navigation
    }

    func closeThreadColumn() {
        guard let navigation = threadColumn else { return }
        navigation.willMove(toParent: nil)
        navigation.view.removeFromSuperview()
        navigation.removeFromParent()
        viewModel.threadColumnWidth = 0
    }

    private func installTrailingBarItems() {
        if let closeThread = viewModel.closeThread {
            installTrailingBarItem(UIBarButtonItem(systemItem: .close, primaryAction: UIAction { _ in closeThread() }))
            return
        }
        installTrailingBarItem(HostingBarButtonItem(ConversationTrailingBarItems(viewModel: viewModel)),
                               isVisible: viewModel.$trailingButtons.map { !$0.isEmpty }.eraseToAnyPublisher())
    }

    private func updateNavBarContentWidth() {
        let outerNavigation = viewModel.closeThread == nil ? navigationController?.navigationController : nil
        guard let navigation = outerNavigation ?? navigationController else { return }
        let navigationBar = navigation.navigationBar
        let margins = navigationBar.layoutMargins
        let width = navigationBar.bounds.width - margins.left - margins.right
        if viewModel.navBarContentWidth != width {
            viewModel.navBarContentWidth = width
        }
        let contentMinX = navigationBar.convert(CGPoint(x: margins.left, y: 0), to: nil).x
        let reservesWindowControls = traitCollection.userInterfaceIdiom == .pad
            && contentMinX < ConversationNavBarLayout.windowControlsInset
        if viewModel.navBarReservesWindowControls != reservesWindowControls {
            viewModel.navBarReservesWindowControls = reservesWindowControls
        }
        let hasBackButton = navigation.viewControllers.first !== self
        if viewModel.navBarHasBackButton != hasBackButton {
            viewModel.navBarHasBackButton = hasBackButton
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        view.endEditing(true)
        viewModel.setMessagesAsRead()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel.setMessagesAsRead()
    }

    // MARK: - Setup

    private func setupScreenTap() {
        screenTapRecognizer = UITapGestureRecognizer(target: self, action: #selector(screenTapped))
        screenTapRecognizer.cancelsTouchesInView = false
        screenTapRecognizer.delegate = self
        view.addGestureRecognizer(screenTapRecognizer)
        viewModel.swiftUIModel.subscribeScreenTapped(screenTapped: tapAction.asObservable())
    }

    @objc
    func screenTapped() {
        tapAction.accept(true)
    }

    private func setupBindings() {
        viewModel.shouldDismiss
            .observe(on: MainScheduler.instance)
            .subscribe { [weak self] dismiss in
                guard let self = self, dismiss else { return }
                _ = self.navigationController?.popViewController(animated: true)
            } onError: { _ in
            }
            .disposed(by: disposeBag)
    }

    // MARK: - State subscriptions

    // swiftlint:disable cyclomatic_complexity
    private func subscribeMessagePanelState() {
        viewModel.swiftUIModel.messagePanelState
            .subscribe(onNext: { [weak self] (state) in
                guard let self = self, let state = state as? MessagePanelState else { return }
                switch state {
                case .send(let messages):
                    self.viewModel.send(messages)
                case .sendPhoto:
                    self.takePicture()
                case .editMessage(content: let content, messageId: let messageId):
                    self.viewModel.editMessage(content: content, messageId: messageId)
                case .openGalery:
                    self.selectItemsFromPhotoLibrary()
                case .shareLocation:
                    self.startLocationSharing()
                case .recordVido:
                    self.recordVideo()
                case .sendFile:
                    self.importDocument()
                case .newCollabDocument:
                    self.promptNewCollabDocument()
                case .registerTypingIndicator(let typingStatus):
                    self.viewModel.setIsComposingMsg(isComposing: typingStatus)
                case .joinActiveCall(call: let call, withVideo: let withVideo):
                    self.viewModel.joinActiveCall(call: call, withVideo: withVideo)
                case .microphonePermissionDenied:
                    self.showNoPermissionsAlert(title: L10n.Alerts.noMediaPermissionsTitle)
                }
            })
            .disposed(by: disposeBag)
    }
    // swiftlint:enable cyclomatic_complexity

    private func subscribeContextMenuState() {
        viewModel.swiftUIModel.contextMenuState
            .subscribe(onNext: { [weak self] (state) in
                guard let self = self, let state = state as? ContextMenu else { return }
                switch state {
                case .forward(let message):
                    /*
                     Remove the tap gesture to ensure the contact selector
                     can receive taps. The tap gesture should be re-added
                     once the contact picker is dismissed.
                     */
                    self.view.removeGestureRecognizer(self.screenTapRecognizer)
                    self.viewModel.slectContactsToShareMessage(message: message)
                case .share(let items):
                    self.presentActivityControllerWithItems(items: items)
                case .saveFile(let url):
                    self.saveFile(url: url)
                case .openDocument(let url):
                    self.openDocument(url: url)
                case .openCollabDocument(let documentId, let name):
                    self.viewModel.openCollabDocument(documentId: documentId, name: name)
                case .openThread(let rootId, let focusMessageId):
                    self.viewModel.openThread(rootId: rootId, focusMessageId: focusMessageId)
                default:
                    break
                }
            })
            .disposed(by: disposeBag)
    }

    private func subscribeLastMessage() {
        viewModel.lastMessageObservable
            .share()
            .asObservable()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in
                guard let self = self else { return }
                self.viewModel.messageDisplayed()
            })
            .disposed(by: disposeBag)
    }

    // MARK: - Document import

    private func importDocument() {
        currentDocumentPickerMode = .picking
        let documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.item])
        documentPicker.delegate = self
        documentPicker.modalPresentationStyle = .formSheet
        self.present(documentPicker, animated: true, completion: nil)
    }

    // MARK: - Collaborative documents

    private func promptNewCollabDocument() {
        let alert = UIAlertController(title: L10n.Collab.newDocument,
                                      message: nil,
                                      preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = L10n.Collab.documentNameHint
        }
        alert.addAction(UIAlertAction(title: L10n.Global.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: L10n.Collab.create, style: .default) { [weak self, weak alert] _ in
            guard let self = self else { return }
            self.viewModel.createCollabDocument(named: alert?.textFields?.first?.text ?? "") { [weak self] in
                self?.showMessageAlert(title: L10n.Collab.createError)
            }
        })
        self.present(alert, animated: true, completion: nil)
    }

    // MARK: - Alerts

    private func showNoPermissionsAlert(title: String) {
        self.showMessageAlert(title: title)
    }

    private func showMessageAlert(title: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
            let okAction = UIAlertAction(title: L10n.Global.ok, style: .default) { (_: UIAlertAction!) in }
            alert.addAction(okAction)
            self.present(alert, animated: true, completion: nil)
        }
    }

    // MARK: - Photo library

    private func presentBackgroundRecordingAlert() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let alert = UIAlertController(title: nil, message: L10n.DataTransfer.recordInBackgroundWarning, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.Global.ok, style: .default, handler: { [weak self] _ in
                UserDefaults.standard.setValue(true, forKey: fileRecordingLimitationInBackgroundKey)
                self?.recordVideoFile()
            }))
            self.present(alert, animated: true, completion: nil)
        }
    }

    private func canRecordVideoFile() -> Bool {
        if #available(iOS 16.0, *) {
            return true
        }
        return UIDevice.current.userInterfaceIdiom != .pad || UserDefaults.standard.bool(forKey: fileRecordingLimitationInBackgroundKey)
    }

    private func recordVideoFile() {
        if canRecordVideoFile() {
            viewModel.recordVideoFile()
        } else {
            presentBackgroundRecordingAlert()
        }
    }

    func selectItemsFromPhotoLibrary() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            var config = PHPickerConfiguration()
            config.selectionLimit = 0
            let pickerViewController = PHPickerViewController(configuration: config)
            pickerViewController.delegate = self
            self.present(pickerViewController, animated: true, completion: nil)
        }
    }

    func recordVideo() {
        if AVCaptureDevice.authorizationStatus(for: AVMediaType.audio) == AVAuthorizationStatus.authorized {
            if AVCaptureDevice.authorizationStatus(for: AVMediaType.video) == AVAuthorizationStatus.authorized {
                recordVideoFile()
            } else {
                AVCaptureDevice.requestAccess(for: AVMediaType.video, completionHandler: { [weak self] (granted: Bool) in
                    guard let self = self else { return }
                    if granted == true {
                        self.recordVideoFile()
                    } else {
                        self.showNoPermissionsAlert(title: L10n.Alerts.noMediaPermissionsTitle)
                    }
                })
            }
        } else {
            AVCaptureDevice.requestAccess(for: AVMediaType.audio, completionHandler: {[weak self] (granted: Bool) in
                guard let self = self else { return }
                if granted == true {
                    if AVCaptureDevice.authorizationStatus(for: AVMediaType.video) == AVAuthorizationStatus.authorized {
                        self.recordVideoFile()
                    } else {
                        AVCaptureDevice.requestAccess(for: AVMediaType.video, completionHandler: { [weak self] (granted: Bool) in
                            guard let self = self else { return }
                            if granted == true {
                                self.recordVideoFile()
                            } else {
                                self.showNoPermissionsAlert(title: L10n.Alerts.noMediaPermissionsTitle)
                            }
                        })
                    }
                } else {
                    self.showNoPermissionsAlert(title: L10n.Alerts.noMediaPermissionsTitle)
                }
            })
        }
    }

    func takePicture() {
        if UIImagePickerController.isSourceTypeAvailable(UIImagePickerController.SourceType.camera) {
            let imagePicker = UIImagePickerController()
            imagePicker.delegate = self
            imagePicker.sourceType = UIImagePickerController.SourceType.camera
            imagePicker.cameraDevice = UIImagePickerController.CameraDevice.rear
            imagePicker.modalPresentationStyle = .overFullScreen
            self.present(imagePicker, animated: false, completion: nil)
        }
    }

    func fixImageOrientation(image: UIImage) -> UIImage {
        UIGraphicsBeginImageContext(image.size)
        image.draw(at: .zero)
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return newImage ?? image
    }

    // MARK: - PHPickerViewControllerDelegate

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true, completion: nil)
        results.forEach { (result) in
            let imageFileName: String = result.itemProvider.suggestedName ?? "file"
            let provider = result.itemProvider
            switch getAssetTypeFrom(itemProvider: provider) {
            case .gif:
                let displayName = imageFileName + ".gif"
                viewModel.attach(displayName: displayName, kind: .image) { completion in
                    provider.loadDataRepresentation(forTypeIdentifier: UTType.gif.identifier) { (data, _) in
                        completion(data.map { .data(displayName: displayName, data: $0) })
                    }
                }
            case .image:
                let displayName = imageFileName + ".jpeg"
                viewModel.attach(displayName: displayName, kind: .image) { completion in
                    provider.loadObject(ofClass: UIImage.self) { (object, _) in
                        completion((object as? UIImage)?.jpegData(compressionQuality: 0.5).map { .data(displayName: displayName, data: $0) })
                    }
                }
            case .video:
                let displayName = imageFileName + ".mov"
                let viewModel: ConversationViewModel = self.viewModel
                viewModel.attach(displayName: displayName, kind: .video) { completion in
                    provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { (url, _) in
                        completion(url.flatMap { viewModel.fileContent(copying: $0, displayName: displayName) })
                    }
                }
            default:
                break
            }
        }
    }

    private func getAssetTypeFrom(itemProvider: NSItemProvider) -> FileTransferType {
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

    // MARK: - UIImagePickerControllerDelegate
    internal func imagePickerController(_ picker: UIImagePickerController,
                                        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {

        picker.dismiss(animated: true, completion: nil)

        var image: UIImage!

        if picker.sourceType == UIImagePickerController.SourceType.camera {
            if let img = info[.editedImage] as? UIImage {
                image = img
            } else if let img = info[.originalImage] as? UIImage {
                image = fixImageOrientation(image: img)
            }
            let imageFileName = "IMG.jpeg"
            guard let imageData = image.jpegData(compressionQuality: 0.5) else { return }
            viewModel.attach(displayName: imageFileName, kind: .image) { $0(.data(displayName: imageFileName, data: imageData)) }
            return
        }
        guard picker.sourceType == UIImagePickerController.SourceType.photoLibrary,
              let phAsset = info[UIImagePickerController.InfoKey.phAsset] as? PHAsset else { return }
        let imageFileName = phAsset.value(forKey: "filename") as? String ?? "Unknown"
        if phAsset.mediaType == .image {
            if let img = info[.editedImage] as? UIImage {
                image = img
            } else if let img = info[.originalImage] as? UIImage {
                image = img
            }
            guard let imageData = image.jpegData(compressionQuality: 0.5) else { return }
            viewModel.attach(displayName: imageFileName, kind: .image) { $0(.data(displayName: imageFileName, data: imageData)) }
            return
        }
        guard phAsset.mediaType == .video else { return }
        let viewModel: ConversationViewModel = self.viewModel
        viewModel.attach(displayName: imageFileName, kind: .video) { completion in
            PHImageManager
                .default()
                .requestAVAsset(forVideo: phAsset,
                                options: PHVideoRequestOptions(),
                                resultHandler: { (asset, _, _) in
                                    completion((asset as? AVURLAsset).flatMap { viewModel.fileContent(copying: $0.url, displayName: imageFileName) })
                                })
        }
    }

}

// MARK: - Location sharing
extension ConversationViewController {

    func startLocationSharing() {
        if checkLocationAuthorization() && isNotAlreadySharingWithThisContact() {
            if isLocationSharingDurationLimited {
                viewModel.startSendingLocation(duration: TimeInterval(locationSharingDuration * 60))
            } else {
                viewModel.startSendingLocation()
            }
        }
    }

    private func isNotAlreadySharingWithThisContact() -> Bool {
        if viewModel.isAlreadySharingMyLocation() {
            let alert = UIAlertController.init(title: L10n.Alerts.alreadylocationSharing,
                                               message: nil,
                                               preferredStyle: .alert)
            alert.addAction(.init(title: L10n.Global.ok, style: UIAlertAction.Style.cancel))
            self.present(alert, animated: true, completion: nil)
            return false
        }
        return true
    }

    private func showGoToSettingsAlert(title: String) {
        let alertController = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: L10n.Actions.goToSettings, style: .default, handler: { (_) in
            if let url = URL(string: UIApplication.openSettingsURLString), UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, completionHandler: nil)
            }
        }))
        alertController.addAction(UIAlertAction(title: L10n.Global.cancel, style: .cancel, handler: nil))
        self.present(alertController, animated: true, completion: nil)
    }

    private func checkLocationAuthorization() -> Bool {
        switch CLLocationManager().authorizationStatus {
        case .notDetermined: locationManager.requestWhenInUseAuthorization()
        case .restricted, .denied: showGoToSettingsAlert(title: L10n.Alerts.noLocationPermissionsTitle)
        case .authorizedAlways, .authorizedWhenInUse: return true
        @unknown default: break
        }
        return false
    }
}

// MARK: - UIGestureRecognizerDelegate
extension ConversationViewController: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        let location = gestureRecognizer.location(in: nil)
        let panelTopY = viewModel.swiftUIModel.messagePanelTopY
        if panelTopY > 0 && location.y >= panelTopY {
            return false
        }
        return true
    }
}

// MARK: - ContactPickerDismissHandler
extension ConversationViewController: ContactPickerDismissHandler {
    func contactPickerDidDismiss() {
        view.addGestureRecognizer(screenTapRecognizer)
    }
}

// MARK: - UIDocumentPickerDelegate
extension ConversationViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if currentDocumentPickerMode == .picking {
            if let url = urls.first, url.startAccessingSecurityScopedResource() {
                let filePath = url.absoluteURL.path
                log.debug("Successfully imported \(filePath)")
                let fileName = url.absoluteURL.lastPathComponent
                let isImage = UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) ?? false
                let viewModel: ConversationViewModel = self.viewModel
                viewModel.attach(displayName: fileName, kind: isImage ? .image : .document) { completion in
                    DispatchQueue.global(qos: .userInitiated).async {
                        let content = viewModel.fileContent(copying: url, displayName: fileName)
                        url.stopAccessingSecurityScopedResource()
                        completion(content)
                    }
                }
            }
        }
        currentDocumentPickerMode = .none
    }
}

// MARK: - UIDocumentInteractionControllerDelegate
extension ConversationViewController: UIDocumentInteractionControllerDelegate {
    func documentInteractionControllerViewControllerForPreview(_ controller: UIDocumentInteractionController) -> UIViewController {
        if let navigationController = self.navigationController {
            return navigationController
        }
        return self
    }
}

// MARK: - Messages actions
extension ConversationViewController {
    func saveFile(url: URL) {
        if url.pathExtension.isImageExtension() {
            saveGIFOrImage(url: url)
        } else {
            saveFileToDocuments(fileURL: url)
        }
    }

    func presentActivityControllerWithItems(items: [Any]) {
        let activityViewController = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activityViewController.popoverPresentationController?.sourceView = self.view
        activityViewController.popoverPresentationController?.permittedArrowDirections = UIPopoverArrowDirection()
        activityViewController.popoverPresentationController?.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxX, width: 0, height: 0)
        self.present(activityViewController, animated: true, completion: nil)
    }

    func saveGIFOrImage(url: URL) {
        photoSaver.saveImageWithAuthCheck(
            url: url,
            onSuccess: { UINotificationFeedbackGenerator().notificationOccurred(.success) },
            onError: { [weak self] message in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    let error = NSError(domain: "PhotoSave", code: -1, userInfo: [NSLocalizedDescriptionKey: message])
                    self.showAlert(error: error)
                }
            },
            onAccessDenied: { [weak self] in
                DispatchQueue.main.async {
                    self?.showPhotoAccessAlert()
                }
            }
        )
    }

    @objc
    func image(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        if let error = error {
            showAlert(error: error)
        }
    }

    func showAlert(error: Error) {
        let alert = UIAlertController(
            title: L10n.Conversation.errorSavingImage,
            message: L10n.Conversation.errorSavingImageMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: L10n.Global.ok, style: .default))
        self.present(alert, animated: true)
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
        self.present(alert, animated: true)
    }

    func saveFileToDocuments(fileURL: URL) {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            print("File does not exist at path: \(fileURL.path)")
            return
        }
        currentDocumentPickerMode = .saving
        let documentPicker = UIDocumentPickerViewController(forExporting: [fileURL], asCopy: true)
        documentPicker.delegate = self
        documentPicker.modalPresentationStyle = .formSheet
        self.present(documentPicker, animated: true)
    }

    func openDocument(url: URL) {
        DispatchQueue.main.async {
            let interactionController = UIDocumentInteractionController(url: url)
            interactionController.delegate = self
            interactionController.presentPreview(animated: true)
        }
    }
}
// swiftlint:enable type_body_length
