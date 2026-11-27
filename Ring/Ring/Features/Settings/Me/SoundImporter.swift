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

enum SoundImportError: Error {
    case tooLarge
    case tooLong
    case unsupported
    case saveFailed
}

struct SoundImporter {
    static let maxFileSize = 10 * 1024 * 1024
    static let maxDuration: TimeInterval = 30
    static let maxNameLength = 64

    private static let sampleRate: Double = 44_100
    private static let readFrameCount: AVAudioFrameCount = 4096

    let directory: URL?

    func importSound(from url: URL, fallbackName: String) throws -> CustomSound {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values?.isRegularFile == true, let fileSize = values?.fileSize else { throw SoundImportError.unsupported }
        guard fileSize <= Self.maxFileSize else { throw SoundImportError.tooLarge }
        guard let directory = directory,
              let source = try? AVAudioFile(forReading: url),
              source.length > 0, source.fileFormat.sampleRate > 0 else {
            throw SoundImportError.unsupported
        }
        guard Double(source.length) / source.fileFormat.sampleRate < Self.maxDuration else { throw SoundImportError.tooLong }

        let sound = CustomSound(id: UUID(), name: displayName(for: url, fallback: fallbackName))
        let temporaryURL = FileManager.default.temporaryDirectory.appendingPathComponent(sound.fileName)
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        try convert(source, to: temporaryURL)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: temporaryURL, to: directory.appendingPathComponent(sound.fileName))
        } catch {
            throw SoundImportError.saveFailed
        }
        return sound
    }

    private func convert(_ source: AVAudioFile, to destination: URL) throws {
        let inputFormat = source.processingFormat
        guard let outputFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Self.sampleRate,
                                               channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inputFormat, to: outputFormat),
              let inputBuffer = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: Self.readFrameCount) else {
            throw SoundImportError.unsupported
        }
        converter.downmix = true
        let output = try makeOutputFile(at: destination)
        let outputCapacity = AVAudioFrameCount(Double(Self.readFrameCount) * Self.sampleRate / inputFormat.sampleRate) + 1
        let maxFrames = AVAudioFramePosition(Self.maxDuration * Self.sampleRate)
        var reachedEnd = false
        var readFailed = false

        while true {
            guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: outputCapacity) else {
                throw SoundImportError.unsupported
            }
            var conversionError: NSError?
            let status = converter.convert(to: outputBuffer, error: &conversionError) { _, inputStatus in
                reachedEnd = reachedEnd || source.framePosition >= source.length
                if !reachedEnd {
                    do {
                        try source.read(into: inputBuffer, frameCount: Self.readFrameCount)
                    } catch {
                        readFailed = true
                    }
                    reachedEnd = readFailed || inputBuffer.frameLength == 0
                }
                inputStatus.pointee = reachedEnd ? .endOfStream : .haveData
                return reachedEnd ? nil : inputBuffer
            }
            guard status != .error, !readFailed else { throw SoundImportError.unsupported }
            if outputBuffer.frameLength > 0 {
                guard (try? output.write(from: outputBuffer)) != nil else { throw SoundImportError.saveFailed }
            }
            guard output.length < maxFrames else { throw SoundImportError.tooLong }
            if status == .endOfStream {
                return
            }
        }
    }

    private func makeOutputFile(at url: URL) throws -> AVAudioFile {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatAppleIMA4,
            AVSampleRateKey: Self.sampleRate,
            AVNumberOfChannelsKey: 1
        ]
        guard let file = try? AVAudioFile(forWriting: url, settings: settings,
                                          commonFormat: .pcmFormatFloat32, interleaved: false) else {
            throw SoundImportError.saveFailed
        }
        return file
    }

    private func displayName(for url: URL, fallback: String) -> String {
        let name = url.deletingPathExtension().lastPathComponent
            .components(separatedBy: .controlCharacters)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : String(name.prefix(Self.maxNameLength))
    }
}

extension SoundSettings {
    /// Records the sound as soon as it is imported, so it is kept even if
    /// the screen that started the import has closed.
    func importCustomSound(from url: URL, fallbackName: String, in scope: SoundScope) throws -> CustomSound {
        let sound = try SoundImporter(directory: soundsDirectory).importSound(from: url, fallbackName: fallbackName)
        setCustomSound(sound, in: scope)
        return sound
    }
}
