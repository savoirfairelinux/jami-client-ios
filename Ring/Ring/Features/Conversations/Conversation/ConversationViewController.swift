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

class ConversationViewController: UIHostingController<ConversationContainerView> {

    let disposeBag = DisposeBag()
    let log = SwiftyBeaver.self

    var viewModel: ConversationViewModel!
    private lazy var messagePanePresenter = MessagePanePresenter(messagePane: viewModel.content.messagePane, host: self)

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
        if let host = viewModel?.content.messagePane.actionHandler.mediaPreviewPresentationHost?() {
            host.present(viewControllerToPresent, animated: flag, completion: completion)
        } else {
            super.present(viewControllerToPresent, animated: flag, completion: completion)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        messagePanePresenter.start()
        setupBindings()
        installTrailingBarItems()
        subscribeMessagePanelState()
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

    func showThreadColumn(_ thread: ThreadViewController) {
        closeThreadColumn()
        thread.close = { [weak self] in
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

    // The message pane's presenter handles the pickers; these belong to the conversation.
    private func subscribeMessagePanelState() {
        viewModel.content.messagePane.composerState
            .subscribe(onNext: { [weak self] (state) in
                guard let self = self, let state = state as? MessagePanelState else { return }
                switch state {
                case .shareLocation:
                    self.startLocationSharing()
                case .newCollabDocument:
                    self.promptNewCollabDocument()
                case .sendPhoto, .openGalery, .sendFile, .recordVido, .microphonePermissionDenied:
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

    private func showMessageAlert(title: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
            let okAction = UIAlertAction(title: L10n.Global.ok, style: .default) { (_: UIAlertAction!) in }
            alert.addAction(okAction)
            self.present(alert, animated: true, completion: nil)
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

// MARK: - ContactPickerDismissHandler
extension ConversationViewController: ContactPickerDismissHandler {
    // The screen's tap recognizer would take the picker's taps.
    func contactPickerWillPresent() {
        messagePanePresenter.pauseScreenTap()
    }

    func contactPickerDidDismiss() {
        messagePanePresenter.resumeScreenTap()
    }
}
