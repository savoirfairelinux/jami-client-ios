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
import XCTest
@testable import Ring

final class SoundImporterTests: XCTestCase {
    private let fallbackName = "Sound"
    private var workDirectory: URL!
    private var inputDirectory: URL!
    private var soundsDirectory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SoundImporterTests-" + UUID().uuidString, isDirectory: true)
        inputDirectory = workDirectory.appendingPathComponent("input", isDirectory: true)
        soundsDirectory = workDirectory.appendingPathComponent("Sounds", isDirectory: true)
        try FileManager.default.createDirectory(at: inputDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: workDirectory)
        try super.tearDownWithError()
    }

    // MARK: - Conversion

    func testWavIsConvertedToMonoIMA4() throws {
        let input = try makeTone(named: "Bell.wav", seconds: 2, settings: wavSettings)

        let sound = try importer().importSound(from: input, fallbackName: fallbackName)

        let output = try AVAudioFile(forReading: soundsDirectory.appendingPathComponent(sound.fileName))
        XCTAssertEqual(output.fileFormat.streamDescription.pointee.mFormatID, kAudioFormatAppleIMA4)
        XCTAssertEqual(output.fileFormat.channelCount, 1)
        XCTAssertEqual(output.fileFormat.sampleRate, 44_100)
        XCTAssertEqual(Double(output.length) / output.fileFormat.sampleRate, 2, accuracy: 0.05)
        XCTAssertEqual(sound.name, "Bell")
    }

    func testImportedSoundIsRecordedInSettings() throws {
        let suiteName = "SoundImporterTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)
        defer { defaults?.removePersistentDomain(forName: suiteName) }
        let settings = SoundSettings(defaults: defaults, soundsDirectory: soundsDirectory)
        let input = try makeTone(named: "Bell.wav", seconds: 2, settings: wavSettings)

        let sound = try settings.importCustomSound(from: input, fallbackName: fallbackName, in: .app)

        XCTAssertEqual(settings.customSound(in: .app), sound)
        XCTAssertEqual(settings.messageSound(in: .app), .custom)
    }

    func testCompressedAudioIsConverted() throws {
        let input = try makeTone(named: "Chime.m4a", seconds: 2, settings: aacSettings)

        let sound = try importer().importSound(from: input, fallbackName: fallbackName)

        let output = try AVAudioFile(forReading: soundsDirectory.appendingPathComponent(sound.fileName))
        XCTAssertEqual(output.fileFormat.streamDescription.pointee.mFormatID, kAudioFormatAppleIMA4)
        XCTAssertEqual(Double(output.length) / output.fileFormat.sampleRate, 2, accuracy: 0.1)
    }

    // MARK: - Limits

    func testSoundUnderLengthLimitIsAccepted() throws {
        let input = try makeTone(named: "Long.wav", seconds: 29, settings: wavSettings)

        XCTAssertNoThrow(try importer().importSound(from: input, fallbackName: fallbackName))
    }

    func testSoundOfThirtySecondsIsRejected() throws {
        let input = try makeTone(named: "TooLong.wav", seconds: 30, settings: wavSettings)

        XCTAssertThrowsError(try importer().importSound(from: input, fallbackName: fallbackName)) {
            XCTAssertEqual($0 as? SoundImportError, .tooLong)
        }
        XCTAssertTrue(savedFiles().isEmpty)
    }

    func testFileOverSizeLimitIsRejected() throws {
        let input = inputDirectory.appendingPathComponent("Big.wav")
        try Data(count: SoundImporter.maxFileSize + 1).write(to: input)

        XCTAssertThrowsError(try importer().importSound(from: input, fallbackName: fallbackName)) {
            XCTAssertEqual($0 as? SoundImportError, .tooLarge)
        }
    }

    // MARK: - Invalid files

    func testTextFileWithAudioExtensionIsRejected() throws {
        let input = inputDirectory.appendingPathComponent("Fake.mp3")
        try Data(String(repeating: "not audio ", count: 100).utf8).write(to: input)

        XCTAssertThrowsError(try importer().importSound(from: input, fallbackName: fallbackName)) {
            XCTAssertEqual($0 as? SoundImportError, .unsupported)
        }
    }

    func testEmptyFileIsRejected() throws {
        let input = inputDirectory.appendingPathComponent("Empty.wav")
        try Data().write(to: input)

        XCTAssertThrowsError(try importer().importSound(from: input, fallbackName: fallbackName)) {
            XCTAssertEqual($0 as? SoundImportError, .unsupported)
        }
    }

    func testFolderIsRejected() throws {
        let input = inputDirectory.appendingPathComponent("Folder.wav", isDirectory: true)
        try FileManager.default.createDirectory(at: input, withIntermediateDirectories: true)

        XCTAssertThrowsError(try importer().importSound(from: input, fallbackName: fallbackName)) {
            XCTAssertEqual($0 as? SoundImportError, .unsupported)
        }
    }

    // MARK: - Saving

    func testSaveFailureIsReportedAndLeavesNoTemporaryFile() throws {
        let input = try makeTone(named: "Bell.wav", seconds: 1, settings: wavSettings)
        let blockedDirectory = workDirectory.appendingPathComponent("Blocked")
        try Data([0]).write(to: blockedDirectory)
        let temporaryFilesBefore = temporaryCafFiles()

        XCTAssertThrowsError(try SoundImporter(directory: blockedDirectory).importSound(from: input, fallbackName: fallbackName)) {
            XCTAssertEqual($0 as? SoundImportError, .saveFailed)
        }
        XCTAssertEqual(temporaryCafFiles(), temporaryFilesBefore)
    }

    // MARK: - Names

    func testNameIsTrimmedAndShortened() throws {
        let longName = String(repeating: "a", count: 80)
        let input = try makeTone(named: "  \(longName)  .wav", seconds: 1, settings: wavSettings)

        let sound = try importer().importSound(from: input, fallbackName: fallbackName)

        XCTAssertEqual(sound.name, String(repeating: "a", count: SoundImporter.maxNameLength))
    }

    func testBlankNameUsesFallback() throws {
        let input = try makeTone(named: "   .wav", seconds: 1, settings: wavSettings)

        let sound = try importer().importSound(from: input, fallbackName: fallbackName)

        XCTAssertEqual(sound.name, fallbackName)
    }

    // MARK: - Helpers

    private var wavSettings: [String: Any] {
        return [AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 48_000.0,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false]
    }

    private var aacSettings: [String: Any] {
        return [AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100.0,
                AVNumberOfChannelsKey: 2]
    }

    private func importer() -> SoundImporter {
        return SoundImporter(directory: soundsDirectory)
    }

    private func makeTone(named name: String, seconds: Double, settings: [String: Any]) throws -> URL {
        let url = inputDirectory.appendingPathComponent(name)
        try writeTone(to: url, seconds: seconds, settings: settings)
        return url
    }

    private func writeTone(to url: URL, seconds: Double, settings: [String: Any]) throws {
        let file = try AVAudioFile(forWriting: url, settings: settings)
        let format = file.processingFormat
        let frameCount = AVAudioFrameCount(seconds * format.sampleRate)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        let channels = try XCTUnwrap(buffer.floatChannelData)
        for channel in 0..<Int(format.channelCount) {
            for frame in 0..<Int(frameCount) {
                channels[channel][frame] = 0.3 * sin(2 * .pi * 440 * Float(frame) / Float(format.sampleRate))
            }
        }
        try file.write(from: buffer)
    }

    private func savedFiles() -> [URL] {
        return (try? FileManager.default.contentsOfDirectory(at: soundsDirectory, includingPropertiesForKeys: nil)) ?? []
    }

    private func temporaryCafFiles() -> Set<String> {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? []
        return Set(files.filter { $0.hasSuffix(".caf") })
    }
}
