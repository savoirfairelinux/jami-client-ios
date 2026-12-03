/*
 * Copyright (C) 2018-2026 Savoir-faire Linux Inc.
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

import Foundation
import AVFoundation
import UIKit

/// Coordinates the video path: camera capture toward libjami, decoded
/// sinks toward renderers, hardware-acceleration setup
final class VideoPipeline: NSObject {

    let capturer = CameraCapturer()
    let sinkRegistry = VideoSinkRegistry()
    private let video: LibJamiVideoAPI

    let localFrames = FrameDistributor(source: .localCamera)
    /// Transform preview layers must apply to local frames (orientation
    /// + front-camera mirroring), updated on rotation/camera switch.
    var localLayerTransform: CGAffineTransform { locked { orientationState.layerTransform } }
    var localImageOrientation: UIImage.Orientation { locked { orientationState.imageOrientation } }

    /// libjami media player reported a file opened (media messages).
    var onFileOpened: ((String, [String: String]) -> Void)?

    private let stateLock = NSLock()
    private var orientationState = CameraOrientationState.make(orientation: .portrait,
                                                               cameraPosition: .front)
    private var offeredSizes: [CaptureSize] = []

    private func locked<T>(_ body: () -> T) -> T {
        stateLock.lock()
        defer { stateLock.unlock() }
        return body()
    }

    init(video: LibJamiVideoAPI) {
        self.video = video
        super.init()

        capturer.onFrame = { [weak self] imageBuffer, sampleBuffer in
            self?.handleCapturedFrame(imageBuffer: imageBuffer, sampleBuffer: sampleBuffer)
        }
        capturer.onPositionChanged = { [weak self] position in
            guard let self = self else { return }
            self.locked {
                self.orientationState = .make(orientation: self.orientationState.orientation,
                                              cameraPosition: position)
            }
        }
        sinkRegistry.onListenersChanged = { [weak self] sinkId, hasListeners in
            self?.video.setHasListeners(hasListeners, sinkId: sinkId)
        }
    }

    func attachToAdapter() {
        VideoAdapter.videoDelegate = self
        VideoAdapter.decodingDelegate = self
    }

    // MARK: - Device setup

    /// Requests camera permission and registers the camera with libjami,
    /// one entry per offered size, then applies the stored
    /// hardware-acceleration preference.
    func setupDevices() {
        Task {
            guard await capturer.ensurePermission() else { return }
            do {
                try await capturer.configure()
                let cameras = await capturer.formatCandidates()
                registerCamera(offered: CaptureFormatSelection.offeredSizes(front: cameras.front,
                                                                            back: cameras.back))
                applyStoredAccelerationPreference()
            } catch {
                NSLog("VideoPipeline: device setup failed: %@", error.localizedDescription)
            }
        }
    }

    /// libjami stores the chosen size; it is read before registering, because
    /// registering stores libjami's own default for an unknown device.
    func registerCamera(offered: [CaptureSize]) {
        let saved = video.deviceSettings(CameraDevice.id)["size"]
        guard let size = CaptureFormatSelection.initialSize(saved: saved, offered: offered) else {
            return
        }
        video.addVideoDevice(name: CameraDevice.id, infos: offered.map { option in
            ["format": "BGRA",
             "width": String(option.width),
             "height": String(option.height),
             "rate": String(Int(CaptureFormatSelection.frameRate))]
        })
        locked { offeredSizes = offered }
        setCaptureSize(size)
        video.setDefaultDevice(CameraDevice.id)
    }

    // MARK: - Capture size

    var captureSizes: [CaptureSize] { locked { offeredSizes } }

    var captureSize: CaptureSize? {
        video.deviceSettings(CameraDevice.id)["size"].flatMap(CaptureSize.init(name:))
    }

    /// Takes effect at the next capture start.
    func setCaptureSize(_ size: CaptureSize) {
        guard captureSizes.contains(size) else { return }
        var settings = video.deviceSettings(CameraDevice.id)
        if settings["size"] != size.name {
            settings["size"] = size.name
            settings["rate"] = String(Int(CaptureFormatSelection.frameRate))
            video.applyDeviceSettings(settings, name: CameraDevice.id)
        }
        capturer.setTargetSize(size)
    }

    /// Hardware acceleration defaults to on unless the user disabled it.
    private func applyStoredAccelerationPreference() {
        let keyExists = UserDefaults.standard.object(forKey: hardareAccelerationKey) != nil
        let enable = keyExists ? UserDefaults.standard.bool(forKey: hardareAccelerationKey) : true
        setHardwareAccelerated(enable)
    }

    func setHardwareAccelerated(_ enabled: Bool) {
        video.setDecodingAccelerated(enabled)
        video.setEncodingAccelerated(enabled)
    }

    // MARK: - Capture

    /// Video source URI for media lists.
    func videoSource() -> String {
        return Self.cameraSourceURI(from: CameraDevice.id)
    }

    static func cameraSourceURI(from source: String) -> String {
        return source.hasPrefix("camera://") ? source : "camera://" + source
    }

    func startPreviewCapture() {
        localFrames.clearCachedFrame()
        capturer.start()
    }

    func stopPreviewCapture() {
        capturer.stop()
        localFrames.clearCachedFrame()
    }

    /// Switches the capture device. On return the local preview transform
    /// (`localLayerTransform`/`localImageOrientation`) has already been
    /// recomputed for the new camera position, so callers can refresh any
    /// cached transform (e.g. the canvas preview tile) immediately after.
    func switchCamera() async {
        do {
            _ = try await capturer.switchCamera()
        } catch {
            NSLog("VideoPipeline: camera switch failed: %@", error.localizedDescription)
        }
    }

    func resetCameraPosition() async {
        await capturer.resetToFrontCamera()
    }

    @discardableResult
    func setOrientation(_ input: DeviceOrientationInput) -> Bool {
        guard let orientation = AVCaptureVideoOrientation.resolve(input) else { return false }
        return locked {
            guard orientation != orientationState.orientation else { return false }
            orientationState = .make(orientation: orientation,
                                     cameraPosition: orientationState.cameraPosition)
            return true
        }
    }

    private func handleCapturedFrame(imageBuffer: CVImageBuffer?, sampleBuffer: CMSampleBuffer) {
        sampleBuffer.markForImmediateDisplay()
        localFrames.distribute(VideoFrame(sampleBuffer: sampleBuffer, rotation: 0))
        if let imageBuffer = imageBuffer {
            let angle = locked { orientationState.outgoingAngle }
            video.writeOutgoingFrame(imageBuffer, angle: angle, videoInputId: videoSource())
        }
    }

    // MARK: - Local recorder / player passthroughs (media messages)

    func startLocalRecorder(audioOnly: Bool, path: String) -> String? {
        let input = audioOnly ? "" : Self.cameraSourceURI(from: CameraDevice.id)
        return video.startLocalRecording(videoInputId: input, path: path)
    }

    func stopLocalRecorder(path: String) {
        video.stopLocalRecording(path: path)
    }

    func openCameraInput() {
        video.openVideoInput(Self.cameraSourceURI(from: CameraDevice.id))
    }

    func closeCameraInput() {
        video.closeVideoInput(Self.cameraSourceURI(from: CameraDevice.id))
    }

    func createPlayer(path: String) -> String? {
        return video.createMediaPlayer(path: path)
    }

    func pausePlayer(playerId: String, pause: Bool) {
        video.pausePlayer(playerId: playerId, pause: pause)
    }

    func closePlayer(playerId: String) {
        video.closePlayer(playerId: playerId)
    }

    func mutePlayerAudio(playerId: String, mute: Bool) {
        video.mutePlayerAudio(playerId: playerId, mute: mute)
    }

    func seekPlayer(to time: Int, playerId: String) {
        video.playerSeek(to: time, playerId: playerId)
    }

    func playerPosition(playerId: String) -> Int64 {
        return video.playerPosition(playerId: playerId)
    }
}

// MARK: - VideoAdapterDelegate (libjami → capture control)

extension VideoPipeline: VideoAdapterDelegate {

    func startCapture(withDevice device: String) {
        Task {
            if let size = video.deviceSettings(device)["size"].flatMap(CaptureSize.init(name:)) {
                capturer.setTargetSize(size)
            }
            capturer.start()
        }
    }

    func stopCapture(withDevice device: String) {
        guard !device.isEmpty && device != MediaNegotiator.mutedCameraSource else { return }
        capturer.stop()
    }

    func setDecodingAccelerated(withState state: Bool) {
        video.setDecodingAccelerated(state)
    }

    func fileOpened(for playerId: String, fileInfo: [String: String]) {
        onFileOpened?(playerId, fileInfo)
    }

    func writeFrame(withBuffer buffer: CVPixelBuffer?, sinkId: String, rotation: Int) {
        sinkRegistry.handleFrame(buffer: buffer, sinkId: SinkId(raw: sinkId),
                                 rotation: rotation)
    }
}

// MARK: - DecodingAdapterDelegate (libjami → sinks)

extension VideoPipeline: DecodingAdapterDelegate {

    func decodingStarted(withSinkId sinkId: String, withWidth width: Int, withHeight height: Int) {
        let sink = SinkId(raw: sinkId)
        sinkRegistry.handleDecodingStarted(sinkId: sink)

        video.registerSink(sink, width: width, height: height,
                           hasListeners: sinkRegistry.hasListeners(sink))
        sinkRegistry.publishListenerState(for: sink)
    }

    func decodingStopped(withSinkId sinkId: String) {
        let sink = SinkId(raw: sinkId)
        sinkRegistry.handleDecodingStopped(sinkId: sink)
        video.removeSink(sink)
    }
}
