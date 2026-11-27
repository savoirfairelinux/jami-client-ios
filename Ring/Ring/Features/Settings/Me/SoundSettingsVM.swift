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

import AVFoundation
import RxCocoa
import RxSwift
import SwiftUI

final class SoundSettingsVM: ObservableObject {
    @Published private(set) var messageSound: MessageSound?
    @Published private(set) var ringtone: Ringtone?
    @Published private(set) var customSound: CustomSound?
    @Published private(set) var isAddingSound = false
    @Published var addSoundError: String?

    let scope: SoundScope
    let showsMessageSound: Bool

    private let settings: SoundSettings
    private weak var callsManager: CallsManager?
    private var previewPlayer: AVAudioPlayer?
    private let disposeBag = DisposeBag()

    init(injectionBag: InjectionBag, scope: SoundScope, settings: SoundSettings = SoundSettings()) {
        self.scope = scope
        self.settings = settings
        self.callsManager = injectionBag.callsManager
        switch scope {
        case .app:
            showsMessageSound = injectionBag.accountService.accounts.contains { $0.type != .sip }
        case .account(let accountId):
            showsMessageSound = injectionBag.accountService.getAccount(fromAccountId: accountId)?.type != .sip
        }
        reload()

        // Leaving the app or starting a call ends the preview.
        Observable.merge(NotificationCenter.default.rx.notification(UIApplication.willResignActiveNotification)
                            .map { _ in () },
                         callsManager?.callToPresent.map { _ in () } ?? .empty())
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] in
                self?.stopPreview()
            })
            .disposed(by: disposeBag)
    }

    var isShowingAddSoundError: Bool {
        get { addSoundError != nil }
        set { if !newValue { addSoundError = nil } }
    }

    var customSounds: [CustomSound] {
        return customSound.map { [$0] } ?? []
    }

    var chooseSoundTitle: String {
        return customSound == nil ? L10n.Sounds.chooseSound : L10n.Sounds.replaceSound
    }

    var followsApp: Bool {
        return scope != .app
    }

    var messageSoundName: String {
        guard let messageSound = messageSound else { return appMessageSoundName }
        return title(for: messageSound)
    }

    var ringtoneName: String {
        return title(for: ringtone ?? settings.effectiveRingtone(accountId: nil))
    }

    var appMessageSoundName: String {
        let appSound = settings.effectiveMessageSound(accountId: nil).sound
        guard appSound == .custom else { return title(for: appSound) }
        return settings.customSound(in: .app)?.name ?? L10n.Sounds.systemDefault
    }

    var appRingtoneName: String {
        return title(for: settings.effectiveRingtone(accountId: nil))
    }

    func isSelected(_ sound: MessageSound?) -> Bool {
        return sound == messageSound || (!followsApp && messageSound == nil && sound == .systemDefault)
    }

    func isSelected(_ ringtone: Ringtone?) -> Bool {
        return ringtone == self.ringtone || (!followsApp && self.ringtone == nil && ringtone == .standard)
    }

    func title(for sound: MessageSound) -> String {
        switch sound {
        case .systemDefault:
            return L10n.Sounds.systemDefault
        case .silent:
            return L10n.Sounds.none
        case .custom:
            return customSound?.name ?? L10n.Sounds.systemDefault
        }
    }

    func title(for ringtone: Ringtone) -> String {
        guard ringtone != .standard else { return L10n.Sounds.systemDefault }
        var name = Substring(ringtone.id.drop(while: { $0.isNumber || $0 == "_" }))
        if name.hasPrefix(Self.legacyRingtonePrefix),
           name.dropFirst(Self.legacyRingtonePrefix.count).first?.isUppercase == true {
            name = name.dropFirst(Self.legacyRingtonePrefix.count)
        }
        return name.reduce(into: "") { title, character in
            if character.isUppercase && !title.isEmpty {
                title.append(" ")
            }
            title.append(character)
        }
    }

    func selectMessageSound(_ sound: MessageSound?) {
        settings.setMessageSound(sound, in: scope)
        messageSound = sound
        if sound == .custom {
            preview(customSound.flatMap(settings.url(for:)))
        } else {
            stopPreview()
        }
    }

    func selectRingtone(_ ringtone: Ringtone?) {
        settings.setRingtone(ringtone, in: scope)
        self.ringtone = ringtone
        let previewed = ringtone ?? settings.effectiveRingtone(accountId: nil)
        preview(Bundle.main.url(forResource: previewed.fileName, withExtension: nil))
    }

    func addSound(_ result: Result<URL, Error>) {
        guard case .success(let url) = result, !isAddingSound else { return }
        isAddingSound = true
        let settings = self.settings
        let scope = self.scope
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let outcome = Result {
                try settings.importCustomSound(from: url, fallbackName: L10n.Sounds.messageSound, in: scope)
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isAddingSound = false
                switch outcome {
                case .success:
                    self.reload()
                    self.selectMessageSound(.custom)
                case .failure(let error):
                    self.addSoundError = Self.message(for: error)
                }
            }
        }
    }

    func deleteCustomSound() {
        stopPreview()
        settings.removeCustomSound(in: scope)
        reload()
    }

    func stopPreview() {
        previewPlayer?.stop()
        previewPlayer = nil
    }

    private static let legacyRingtonePrefix = "Ring"

    private func reload() {
        customSound = settings.customSound(in: scope)
        messageSound = settings.messageSound(in: scope)
        ringtone = settings.ringtone(in: scope)
    }

    private func preview(_ url: URL?) {
        stopPreview()
        guard let url = url, callsManager?.hasActiveCalls() != true else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        previewPlayer = try? AVAudioPlayer(contentsOf: url)
        previewPlayer?.play()
    }

    private static func message(for error: Error) -> String {
        switch error as? SoundImportError {
        case .tooLarge:
            return L10n.Sounds.fileTooBig
        case .tooLong:
            return L10n.Sounds.soundTooLong
        case .saveFailed:
            return L10n.Sounds.saveFailed
        case .unsupported, .none:
            return L10n.Sounds.fileNotSound
        }
    }
}
