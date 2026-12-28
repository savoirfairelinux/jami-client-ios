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

    let videoService: VideoService

    init(injectionBag: InjectionBag) {
        self.videoService = injectionBag.videoService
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

    func enableLocationSharingLimit(enable: Bool) {
        if self.limitLocationSharing == enable {
            return
        }
        UserDefaults.standard.set(enable, forKey: limitLocationSharingDurationKey)
        self.limitLocationSharing = enable
    }

    static let maxAcceptTransferLimitMB = Int.max / (1024 * 1024)

    static func sanitizedDownloadLimit(from text: String, fallback: Int) -> Int {
        let safeFallback = max(0, min(fallback, maxAcceptTransferLimitMB))
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), value >= 0 else {
            return safeFallback
        }
        return min(value, maxAcceptTransferLimitMB)
    }

    func saveDownloadLimit() {
        let currentLimit = UserDefaults.standard.object(forKey: acceptTransferLimitKey) != nil
            ? UserDefaults.standard.integer(forKey: acceptTransferLimitKey)
            : defaultAcceptTransferLimitMB
        let sanitized = Self.sanitizedDownloadLimit(from: self.downloadLimit, fallback: currentLimit)
        self.downloadLimit = String(sanitized)
        UserDefaults.standard.set(sanitized, forKey: acceptTransferLimitKey)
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
