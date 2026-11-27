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
        return title(for: settings.effectiveMessageSound(accountId: nil))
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
        stopPreview()
    }

    func selectRingtone(_ ringtone: Ringtone?) {
        settings.setRingtone(ringtone, in: scope)
        self.ringtone = ringtone
        let previewed = ringtone ?? settings.effectiveRingtone(accountId: nil)
        preview(Bundle.main.url(forResource: previewed.fileName, withExtension: nil))
    }

    func stopPreview() {
        previewPlayer?.stop()
        previewPlayer = nil
    }

    private static let legacyRingtonePrefix = "Ring"

    private func reload() {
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
}
