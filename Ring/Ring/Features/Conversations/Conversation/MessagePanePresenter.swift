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
import AVFoundation
import RxSwift
import RxRelay

/// Presents, from a screen, what its message pane asks for: message actions,
/// the attachment pickers and the microphone permission alert. It also hides
/// the keyboard when the screen is tapped outside the composer.
final class MessagePanePresenter: NSObject {
    private let messagePane: MessagePaneVM
    private let actionPresenter = MessageActionPresenter()
    private let attachmentPicker: AttachmentPickerPresenter
    private weak var host: UIViewController?
    private let tapAction = BehaviorRelay<Bool>(value: false)
    private lazy var screenTapRecognizer: UITapGestureRecognizer = {
        let recognizer = UITapGestureRecognizer(target: self, action: #selector(screenTapped))
        recognizer.cancelsTouchesInView = false
        recognizer.delegate = self
        return recognizer
    }()
    private let disposeBag = DisposeBag()

    init(messagePane: MessagePaneVM, host: UIViewController) {
        self.messagePane = messagePane
        self.host = host
        self.attachmentPicker = AttachmentPickerPresenter(composer: messagePane.composer)
        super.init()
        actionPresenter.presenter = host
        attachmentPicker.presenter = host
        messagePane.actionHandler.presenter = actionPresenter
    }

    /// Starts presenting; call once the host's view is loaded.
    func start() {
        host?.view.addGestureRecognizer(screenTapRecognizer)
        messagePane.subscribeScreenTapped(screenTapped: tapAction.asObservable())
        messagePane.composerState
            .subscribe(onNext: { [weak self] state in
                guard let self = self, let state = state as? MessagePanelState else { return }
                switch state {
                case .sendPhoto:
                    self.attachmentPicker.takePhoto()
                case .openGalery:
                    self.attachmentPicker.pickFromLibrary()
                case .sendFile:
                    self.attachmentPicker.pickDocument()
                case .recordVido:
                    self.recordVideo()
                case .microphonePermissionDenied:
                    self.showNoPermissionsAlert()
                case .shareLocation, .newCollabDocument:
                    break
                }
            })
            .disposed(by: disposeBag)
    }

    /// While another screen is over the host, its taps are its own.
    func pauseScreenTap() {
        host?.view.removeGestureRecognizer(screenTapRecognizer)
    }

    func resumeScreenTap() {
        host?.view.addGestureRecognizer(screenTapRecognizer)
    }

    @objc
    private func screenTapped() {
        tapAction.accept(true)
    }

    private func recordVideo() {
        requestAccess(for: .audio) { [weak self] in
            self?.requestAccess(for: .video) { [weak self] in
                self?.recordVideoFile()
            }
        }
    }

    private func requestAccess(for mediaType: AVMediaType, then granted: @escaping () -> Void) {
        if AVCaptureDevice.authorizationStatus(for: mediaType) == .authorized {
            granted()
            return
        }
        AVCaptureDevice.requestAccess(for: mediaType) { [weak self] isGranted in
            if isGranted {
                granted()
            } else {
                self?.showNoPermissionsAlert()
            }
        }
    }

    private var canRecordVideoFile: Bool {
        if #available(iOS 16.0, *) {
            return true
        }
        return UIDevice.current.userInterfaceIdiom != .pad || UserDefaults.standard.bool(forKey: fileRecordingLimitationInBackgroundKey)
    }

    private func recordVideoFile() {
        guard canRecordVideoFile else {
            presentBackgroundRecordingAlert()
            return
        }
        messagePane.recordVideoFile()
    }

    private func presentBackgroundRecordingAlert() {
        DispatchQueue.main.async { [weak self] in
            let alert = UIAlertController(title: nil, message: L10n.DataTransfer.recordInBackgroundWarning, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.Global.ok, style: .default) { [weak self] _ in
                UserDefaults.standard.setValue(true, forKey: fileRecordingLimitationInBackgroundKey)
                self?.recordVideoFile()
            })
            self?.host?.present(alert, animated: true)
        }
    }

    private func showNoPermissionsAlert() {
        DispatchQueue.main.async { [weak self] in
            let alert = UIAlertController(title: L10n.Alerts.noMediaPermissionsTitle, message: nil, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.Global.ok, style: .default))
            self?.host?.present(alert, animated: true)
        }
    }
}

extension MessagePanePresenter: UIGestureRecognizerDelegate {
    // Taps on the composer are its own.
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        let location = gestureRecognizer.location(in: nil)
        let composerTopY = messagePane.composerTopY
        return !(composerTopY > 0 && location.y >= composerTopY)
    }
}
