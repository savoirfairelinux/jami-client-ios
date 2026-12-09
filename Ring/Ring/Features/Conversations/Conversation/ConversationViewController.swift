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
import RxSwift
import Combine
import SwiftyBeaver
import SwiftUI
import RxRelay
import CoreLocation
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
    case openThread(messageId: String)
}

class ConversationViewController: UIHostingController<ConversationContainerView> {

    let disposeBag = DisposeBag()
    let log = SwiftyBeaver.self

    var viewModel: ConversationViewModel!
    private lazy var messageActionPresenter: MessageActionPresenter = {
        let actionPresenter = MessageActionPresenter()
        actionPresenter.presenter = self
        return actionPresenter
    }()
    private lazy var attachmentPicker: AttachmentPickerPresenter = {
        let picker = AttachmentPickerPresenter(composer: viewModel.swiftUIModel.messagePanel)
        picker.presenter = self
        return picker
    }()

    let tapAction = BehaviorRelay<Bool>(value: false)
    var screenTapRecognizer: UITapGestureRecognizer!

    private lazy var locationManager: CLLocationManager = { return CLLocationManager() }()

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

    private func installTrailingBarItems() {
        installTrailingBarItem(HostingBarButtonItem(ConversationTrailingBarItems(viewModel: viewModel)),
                               isVisible: viewModel.$trailingButtons.map { !$0.isEmpty }.eraseToAnyPublisher())
    }

    private func updateNavBarContentWidth() {
        guard let navigation = navigationController?.navigationController ?? navigationController else { return }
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

    private func subscribeMessagePanelState() {
        viewModel.swiftUIModel.messagePanelState
            .subscribe(onNext: { [weak self] (state) in
                guard let self = self, let state = state as? MessagePanelState else { return }
                switch state {
                case .sendPhoto:
                    self.attachmentPicker.takePhoto()
                case .openGalery:
                    self.attachmentPicker.pickFromLibrary()
                case .shareLocation:
                    self.startLocationSharing()
                case .recordVido:
                    self.recordVideo()
                case .sendFile:
                    self.attachmentPicker.pickDocument()
                case .newCollabDocument:
                    self.promptNewCollabDocument()
                case .microphonePermissionDenied:
                    self.showNoPermissionsAlert(title: L10n.Alerts.noMediaPermissionsTitle)
                }
            })
            .disposed(by: disposeBag)
    }

    private func subscribeContextMenuState() {
        viewModel.swiftUIModel.timeline.contextMenuState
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
                    self.messageActionPresenter.share(items: items)
                case .saveFile(let url):
                    self.messageActionPresenter.saveFile(url: url)
                case .openDocument(let url):
                    self.messageActionPresenter.openDocument(url: url)
                case .openCollabDocument(let documentId, let name):
                    self.viewModel.openCollabDocument(documentId: documentId, name: name)
                default:
                    break
                }
            })
            .disposed(by: disposeBag)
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
