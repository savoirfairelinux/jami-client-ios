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

enum CameraError: Error {
    case permissionDenied
    case deviceUnavailable
    case configurationFailed
}

enum CameraDevice {
    static let id = "camera"
}

/// A capture size, written as libjami's "<width>x<height>".
struct CaptureSize: Hashable {
    let width: Int32
    let height: Int32

    static let preferred = CaptureSize(width: 1280, height: 720)
    static let choices = [CaptureSize(width: 640, height: 480),
                          preferred,
                          CaptureSize(width: 1920, height: 1080)]

    init(width: Int32, height: Int32) {
        self.width = width
        self.height = height
    }

    init?(name: String) {
        let parts = name.split(separator: "x")
        guard parts.count == 2, let width = Int32(parts[0]), let height = Int32(parts[1]) else {
            return nil
        }
        self.init(width: width, height: height)
    }

    var name: String { "\(width)x\(height)" }

    func distance(to other: CaptureSize) -> Int32 {
        abs(width - other.width) + abs(height - other.height)
    }
}

struct CameraFormatCandidate: Equatable {
    let size: CaptureSize
    let maxFrameRate: Double
    let fieldOfView: Float
    let isVideoRange: Bool
}

enum CaptureFormatSelection {
    static let frameRate: Double = 30

    /// The 30 fps format closest to `target`; ties keep the widest view,
    /// then the video-range pixel format the capture output delivers.
    static func closestFormat(to target: CaptureSize, in candidates: [CameraFormatCandidate]) -> Int? {
        candidates.indices
            .filter { candidates[$0].maxFrameRate >= frameRate }
            .min { lhs, rhs in
                let left = candidates[lhs]
                let right = candidates[rhs]
                let leftDistance = left.size.distance(to: target)
                let rightDistance = right.size.distance(to: target)
                if leftDistance != rightDistance { return leftDistance < rightDistance }
                if left.fieldOfView != right.fieldOfView { return left.fieldOfView > right.fieldOfView }
                return left.isVideoRange && !right.isVideoRange
            }
    }

    /// The choices both cameras capture exactly, so switching cameras keeps
    /// the size libjami encodes.
    static func offeredSizes(front: [CameraFormatCandidate],
                             back: [CameraFormatCandidate]) -> [CaptureSize] {
        let cameras = [front, back].filter { !$0.isEmpty }
        let offered = CaptureSize.choices.filter { choice in
            cameras.allSatisfy { formats in
                formats.contains { $0.size == choice && $0.maxFrameRate >= frameRate }
            }
        }
        if !offered.isEmpty || cameras.isEmpty { return offered }
        return closestFormat(to: .preferred, in: cameras[0]).map { [cameras[0][$0].size] } ?? []
    }

    /// The saved size while it is still offered, otherwise the offered size
    /// closest to 720p.
    static func initialSize(saved: String?, offered: [CaptureSize]) -> CaptureSize? {
        if let saved = saved.flatMap(CaptureSize.init(name:)), offered.contains(saved) {
            return saved
        }
        return offered.min { $0.distance(to: .preferred) < $1.distance(to: .preferred) }
    }
}

/// Owns the AVCaptureSession. All session work runs asynchronously on one
/// serial queue.
final class CameraCapturer: NSObject, @unchecked Sendable {

    /// Captured frames, delivered on the session queue.
    var onFrame: ((_ imageBuffer: CVImageBuffer?, _ sampleBuffer: CMSampleBuffer) -> Void)?
    var onPositionChanged: ((AVCaptureDevice.Position) -> Void)?

    private let sessionQueue = DispatchQueue(label: "com.savoirfairelinux.jami.camera")
    private let captureSession = AVCaptureSession()
    private var systemPressureObservation: NSKeyValueObservation?

    private var targetSize = CaptureSize.preferred
    private var position = AVCaptureDevice.Position.front
    private let connectionOrientation = AVCaptureVideoOrientation.landscapeLeft

    // MARK: - Permission

    func ensurePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    continuation.resume(returning: granted)
                }
            }
        default:
            return false
        }
    }

    // MARK: - Configuration

    /// Configures inputs/outputs for the front camera. Runs on the
    /// session queue; awaits completion.
    func configure() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self = self else {
                    return continuation.resume(throwing: CameraError.configurationFailed)
                }
                do {
                    try self.performConfiguration()
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func formatCandidates() async -> (front: [CameraFormatCandidate], back: [CameraFormatCandidate]) {
        await withCheckedContinuation { continuation in
            sessionQueue.async { [weak self] in
                guard let self = self else { return continuation.resume(returning: ([], [])) }
                continuation.resume(returning: (
                    self.selectDevice(position: .front).map(Self.candidates(of:)) ?? [],
                    self.selectDevice(position: .back).map(Self.candidates(of:)) ?? []))
            }
        }
    }

    // MARK: - Start / stop / switch

    func setTargetSize(_ size: CaptureSize) {
        sessionQueue.async { [weak self] in
            self?.targetSize = size
        }
    }

    func start() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if let device = (self.captureSession.inputs.first as? AVCaptureDeviceInput)?.device,
               self.applyTargetFormat(device: device) {
                self.observeSystemPressure(device: device)
            }
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
            }
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self = self, self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
        }
    }

    func switchCamera() async throws -> AVCaptureDevice.Position {
        try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async { [weak self] in
                guard let self = self else {
                    return continuation.resume(throwing: CameraError.configurationFailed)
                }
                do {
                    let position = try self.performSwitchCamera()
                    continuation.resume(returning: position)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Returns capture to the front camera, so a session that ended on the
    /// back camera doesn't carry that choice into the next one.
    func resetToFrontCamera() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            sessionQueue.async { [weak self] in
                guard let self = self, self.position != .front else {
                    return continuation.resume()
                }
                do {
                    try self.performSelectCamera(position: .front)
                } catch {
                    NSLog("CameraCapturer: front camera reset failed: %@",
                          error.localizedDescription)
                }
                continuation.resume()
            }
        }
    }

    // MARK: - Session-queue internals

    private func performConfiguration() throws {
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        captureSession.inputs.forEach(captureSession.removeInput)
        captureSession.outputs.forEach(captureSession.removeOutput)
        if captureSession.canSetSessionPreset(.inputPriority) {
            captureSession.sessionPreset = .inputPriority
        }

        guard let device = selectDevice(position: position) else {
            throw CameraError.deviceUnavailable
        }
        applyTargetFormat(device: device)
        observeSystemPressure(device: device)

        if #available(iOS 16.0, *), captureSession.isMultitaskingCameraAccessSupported {
            captureSession.isMultitaskingCameraAccessEnabled = true
        }

        let input = try AVCaptureDeviceInput(device: device)
        guard captureSession.canAddInput(input) else {
            throw CameraError.configurationFailed
        }
        captureSession.addInput(input)

        let output = AVCaptureVideoDataOutput()
        if output.availableVideoPixelFormatTypes
            .contains(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) {
            output.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ]
        }
        output.setSampleBufferDelegate(self, queue: sessionQueue)
        guard captureSession.canAddOutput(output) else {
            throw CameraError.configurationFailed
        }
        captureSession.addOutput(output)

        try configureOutputConnection()
    }

    private func performSwitchCamera() throws -> AVCaptureDevice.Position {
        guard let currentInput = captureSession.inputs.first as? AVCaptureDeviceInput else {
            throw CameraError.configurationFailed
        }
        let newPosition: AVCaptureDevice.Position =
            currentInput.device.position == .back ? .front : .back
        try performSelectCamera(position: newPosition)
        return newPosition
    }

    private func performSelectCamera(position newPosition: AVCaptureDevice.Position) throws {
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        guard let newDevice = selectDevice(position: newPosition) else {
            throw CameraError.deviceUnavailable
        }
        if let currentInput = captureSession.inputs.first as? AVCaptureDeviceInput {
            captureSession.removeInput(currentInput)
        }
        applyTargetFormat(device: newDevice)
        observeSystemPressure(device: newDevice)

        let newInput = try AVCaptureDeviceInput(device: newDevice)
        guard captureSession.canAddInput(newInput) else {
            throw CameraError.configurationFailed
        }
        captureSession.addInput(newInput)
        try configureOutputConnection()

        position = newPosition
        onPositionChanged?(newPosition)
    }

    /// Pins mirroring so the buffer orientation is deterministic across
    /// camera switches; visual mirroring for the front preview is applied
    /// by the renderer transform.
    private func configureOutputConnection() throws {
        guard let connection = captureSession.outputs.first?.connection(with: .video),
              connection.isVideoOrientationSupported,
              connection.isVideoMirroringSupported else {
            throw CameraError.configurationFailed
        }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = false
        connection.videoOrientation = connectionOrientation
    }

    private func selectDevice(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        return AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera],
                                                mediaType: .video,
                                                position: position).devices.first
    }

    private static func candidates(of device: AVCaptureDevice) -> [CameraFormatCandidate] {
        device.formats.map { format in
            let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return CameraFormatCandidate(
                size: CaptureSize(width: dimensions.width, height: dimensions.height),
                maxFrameRate: format.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() ?? 0,
                fieldOfView: format.videoFieldOfView,
                isVideoRange: CMFormatDescriptionGetMediaSubType(format.formatDescription)
                    == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)
        }
    }

    /// Returns whether the active format changed; a new format resets the
    /// frame duration, so callers re-apply the frame rate.
    @discardableResult
    private func applyTargetFormat(device: AVCaptureDevice) -> Bool {
        guard let index = CaptureFormatSelection.closestFormat(to: targetSize,
                                                               in: Self.candidates(of: device)),
              device.formats[index] != device.activeFormat else { return false }
        do {
            try device.lockForConfiguration()
            device.activeFormat = device.formats[index]
            device.unlockForConfiguration()
            return true
        } catch {
            NSLog("CameraCapturer: format configuration failed: %@", error.localizedDescription)
            return false
        }
    }

    // MARK: - Thermal pressure

    private enum Framerate: CGFloat {
        case high = 30
        case medium = 20
        case low = 15
    }

    private func observeSystemPressure(device: AVCaptureDevice) {
        setFramerate(device: device, framerate: Framerate.high.rawValue)
        systemPressureObservation = device.observe(\.systemPressureState, options: .new) {
            [weak self, weak device] _, change in
            guard let self = self, let device = device,
                  let level = change.newValue?.level else { return }
            self.sessionQueue.async {
                switch level {
                case .nominal:
                    self.setFramerate(device: device, framerate: Framerate.high.rawValue)
                case .fair:
                    self.setFramerate(device: device, framerate: Framerate.medium.rawValue)
                case .serious, .critical:
                    self.setFramerate(device: device, framerate: Framerate.low.rawValue)
                case .shutdown:
                    self.captureSession.stopRunning()
                default:
                    break
                }
            }
        }
    }

    private func setFramerate(device: AVCaptureDevice, framerate: CGFloat) {
        let supported = device.activeFormat.videoSupportedFrameRateRanges.contains {
            $0.maxFrameRate >= framerate && $0.minFrameRate <= framerate
        }
        guard supported else { return }
        let duration = CMTimeMake(value: 1, timescale: Int32(framerate))
        guard device.activeVideoMinFrameDuration != duration
                || device.activeVideoMaxFrameDuration != duration else { return }
        do {
            try device.lockForConfiguration()
            device.activeVideoMinFrameDuration = duration
            device.activeVideoMaxFrameDuration = duration
            device.unlockForConfiguration()
        } catch {
            NSLog("CameraCapturer: framerate configuration failed: %@",
                  error.localizedDescription)
        }
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraCapturer: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        onFrame?(CMSampleBufferGetImageBuffer(sampleBuffer), sampleBuffer)
    }
}

struct CameraOrientationState: Equatable {

    let orientation: AVCaptureVideoOrientation
    let cameraPosition: AVCaptureDevice.Position
    let layerTransform: CGAffineTransform
    let imageOrientation: UIImage.Orientation
    let outgoingAngle: Int

    static func make(orientation: AVCaptureVideoOrientation,
                     cameraPosition: AVCaptureDevice.Position) -> CameraOrientationState {
        let mirrored = cameraPosition == .front
        return CameraOrientationState(
            orientation: orientation,
            cameraPosition: cameraPosition,
            layerTransform: orientation.localPreviewTransform(mirrored: mirrored),
            imageOrientation: orientation.imageOrientation(mirrored: mirrored),
            outgoingAngle: outgoingAngle(orientation: orientation,
                                         cameraPosition: cameraPosition))
    }

    private static func outgoingAngle(orientation: AVCaptureVideoOrientation,
                                      cameraPosition: AVCaptureDevice.Position) -> Int {
        switch orientation {
        case .portrait:
            return cameraPosition == .front ? 270 : 90
        case .portraitUpsideDown:
            return cameraPosition == .front ? 90 : 270
        case .landscapeLeft:
            return 180
        default:
            return 0
        }
    }
}
