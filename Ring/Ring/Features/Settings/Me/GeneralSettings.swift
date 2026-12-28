/*
 *  Copyright (C) 2024 Savoir-faire Linux Inc.
 *
 *  Author: Kateryna Kostiuk <kateryna.kostiuk@savoirfairelinux.com>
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

let hardareAccelerationKey = "HARDWARE_ACCELERATION_KEY"
let automaticDownloadFilesKey = "AUTOMATIC_DOWNLOAD_FILES_KEY"
let acceptTransferLimitKey = "ACCEPT_TRANSFER_LIMIT_KEY"
let defaultAcceptTransferLimitMB = 20
let limitLocationSharingDurationKey = "LIMIT_LOCATION_SHARING_DURATION_KEY"
let locationSharingDurationKey = "LOCATION_SHARING_DURATION_KEY"
let fileRecordingLimitationInBackgroundKey = "FILE_RECORDING_LIMITATION_IN_BACKGROUND"

class GeneralSettings: ObservableObject {
    @Published var automaticlyDownloadIncomingFiles = UserDefaults.standard.bool(forKey: automaticDownloadFilesKey)

    @Published var downloadLimit = String(UserDefaults.standard.integer(forKey: acceptTransferLimitKey))
    @Published var videoAccelerationEnabled: Bool = UserDefaults
        .standard.bool(forKey: hardareAccelerationKey)
    @Published var limitLocationSharing: Bool = UserDefaults.standard.bool(forKey: limitLocationSharingDurationKey)
    @Published var locationSharingDurationString: String = ""
    @Published var locationSharingDuration = UserDefaults.standard.integer(forKey: locationSharingDurationKey) {
        didSet {
            self.locationSharingDurationString = convertMinutesToText(minutes: locationSharingDuration)
        }
    }

    @Published private(set) var captureSize: CaptureSize?
    let captureSizes: [CaptureSize]

    let videoService: VideoService

    init(injectionBag: InjectionBag) {
        self.videoService = injectionBag.videoService
        self.captureSizes = videoService.captureSizes
        self.captureSize = videoService.captureSize
        self.locationSharingDurationString = convertMinutesToText(minutes: locationSharingDuration)
    }

    func enableAutomaticlyDownload(enable: Bool) {
        if automaticlyDownloadIncomingFiles == enable {
            return
        }
        UserDefaults.standard.set(enable, forKey: automaticDownloadFilesKey)
        automaticlyDownloadIncomingFiles = enable
    }

    func enableVideoAcceleration(enable: Bool) {
        if self.videoAccelerationEnabled == enable {
            return
        }
        self.videoService.setHardwareAccelerated(withState: enable)
        UserDefaults.standard.set(enable, forKey: hardareAccelerationKey)
        self.videoAccelerationEnabled = enable
    }

    func title(for size: CaptureSize) -> String {
        let name = self.name(of: size)
        return size == .preferred ? L10n.GeneralSettings.videoResolutionDefault(name) : name
    }

    private func name(of size: CaptureSize) -> String {
        switch size {
        case .vga: return "\(size.height)p"
        case .hd720: return L10n.GeneralSettings.videoResolution720p
        case .fullHD: return L10n.GeneralSettings.videoResolution1080p
        }
    }

    func dimensions(of size: CaptureSize) -> String {
        "\(size.width) × \(size.height)"
    }

    func spokenDimensions(of size: CaptureSize) -> String {
        L10n.GeneralSettings.videoResolutionSize(size.width, size.height)
    }

    func selectCaptureSize(_ size: CaptureSize) {
        guard size != captureSize else { return }
        videoService.setCaptureSize(size)
        captureSize = size
    }

    func enableLocationSharingLimit(enable: Bool) {
        if self.limitLocationSharing == enable {
            return
        }
        UserDefaults.standard.set(enable, forKey: limitLocationSharingDurationKey)
        self.limitLocationSharing = enable
    }

    /// Largest limit that can be converted to bytes without overflow.
    static let maxAcceptTransferLimitMB = Int.max / (1024 * 1024)

    static func validDownloadLimit(_ limit: Int?, fallback: Int = defaultAcceptTransferLimitMB) -> Int {
        guard let limit = limit, limit >= 0 else { return fallback }
        return min(limit, maxAcceptTransferLimitMB)
    }

    func saveDownloadLimit() {
        let savedLimit = UserDefaults.standard.integer(forKey: acceptTransferLimitKey)
        let limit = Self.validDownloadLimit(Int(downloadLimit), fallback: savedLimit)
        downloadLimit = String(limit)
        UserDefaults.standard.set(limit, forKey: acceptTransferLimitKey)
    }

    private func convertMinutesToText(minutes: Int) -> String {
        let hours = minutes / 60
        let remainingMinutes = minutes % 60

        if hours > 0 && remainingMinutes > 0 {
            return "\(hours)h \(remainingMinutes)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(remainingMinutes)m"
        }
    }
}
