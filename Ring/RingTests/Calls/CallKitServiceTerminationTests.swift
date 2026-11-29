/*
 * Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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
import CallKit
import XCTest
@testable import Ring

private final class MockCXProvider: CXProvider {

    private(set) var invalidateCount = 0
    private(set) var outgoingCallUUIDs: [UUID] = []
    private(set) var endedCalls: [(uuid: UUID, reason: CXCallEndedReason)] = []
    var incomingCallError: Error?

    init() {
        super.init(configuration: CXProviderConfiguration())
    }

    override func invalidate() {
        invalidateCount += 1
    }

    private var pendingReports: [(Error?) -> Void] = []

    override func reportNewIncomingCall(with uuid: UUID, update: CXCallUpdate,
                                        completion: @escaping (Error?) -> Void) {
        pendingReports.append(completion)
    }

    /// CallKit answers a report on its delegate queue, after the submit returned.
    func completeReport(at index: Int) {
        pendingReports[index](incomingCallError)
    }

    override func reportCall(with uuid: UUID, endedAt dateEnded: Date?,
                             reason endedReason: CXCallEndedReason) {
        endedCalls.append((uuid, endedReason))
    }

    override func reportOutgoingCall(with uuid: UUID, startedConnectingAt dateStartedConnecting: Date?) {
        outgoingCallUUIDs.append(uuid)
    }
}

private final class MockCXCallController: CXCallController {

    private var completions: [(Error?) -> Void] = []

    override func request(_ transaction: CXTransaction,
                          completion: @escaping (Error?) -> Void) {
        completions.append(completion)
    }

    func completeRequest(at index: Int, error: Error? = nil) {
        completions[index](error)
    }
}

final class CallKitServiceTerminationTests: XCTestCase {

    private var provider = MockCXProvider()
    private var service: CallKitService!

    override func setUp() {
        super.setUp()
        provider = MockCXProvider()
        service = CallKitService(provider: provider)
    }

    /// The placeholder is recorded on the main queue, after the report is submitted.
    private func drainMainQueue() {
        let drained = expectation(description: "pending main-queue work ran")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 1)
    }

    func testEndAllCallsOnTerminationStopsPendingCallsAndInvalidatesProvider() {
        service.previewPendingCall(peerId: CallTestFixtures.peerUri, accountId: accountId1,
                                   displayName: profileName1, hasVideo: false, completion: nil)
        drainMainQueue()
        XCTAssertFalse(service.directory.allPlaceholderUUIDs().isEmpty)

        service.endAllCallsOnTermination()

        XCTAssertTrue(service.directory.allPlaceholderUUIDs().isEmpty,
                      "placeholders dropped before the process leaves")
        XCTAssertEqual(provider.invalidateCount, 1,
                       "provider invalidated so CallKit ends its calls synchronously")
    }

    func testFailedPendingCallReportDeclinesMatchingIncomingCall() throws {
        provider.incomingCallError = NSError(domain: "CallKit", code: 1)
        let call = CallTestFixtures.call(direction: .incoming, status: .ringing)
        var endedCallIds: [CallId] = []
        service.onAction = { action in
            guard case .end(let callId) = action else {
                XCTFail("a rejected report must only end the matching call")
                return
            }
            endedCallIds.append(callId)
        }

        service.previewPendingCall(peerId: call.peerHash, accountId: call.accountId,
                                   displayName: profileName1, hasVideo: false, completion: nil)
        drainMainQueue()
        provider.completeReport(at: 0)

        let uuid = try XCTUnwrap(service.directory.placeholderUUID(peerId: call.peerHash,
                                                                   accountId: call.accountId))
        XCTAssertEqual(service.directory.placeholder(uuid: uuid)?.decision, .declined)
        XCTAssertTrue(endedCallIds.isEmpty,
                      "the decline waits until libjami reports the call")

        let handle = CallKitHandle(value: call.peerUri, displayName: profileName1,
                                   isPhoneNumber: false)
        service.reportIncomingCall(call, handle: handle)

        XCTAssertEqual(endedCallIds, [call.id])
        XCTAssertEqual(service.directory.uuid(for: call.id), uuid,
                       "the matching call reuses the rejected placeholder")
        XCTAssertTrue(service.directory.allPlaceholderUUIDs().isEmpty,
                      "the placeholder is consumed when the call arrives")
    }

    func testCompletedStartTransactionDoesNotReviveEndedOutgoingCall() {
        let callController = MockCXCallController()
        service = CallKitService(provider: provider, callController: callController)
        let call = CallTestFixtures.call(direction: .outgoing, status: .connecting)
        let handle = CallKitHandle(value: call.peerUri, displayName: profileName1,
                                   isPhoneNumber: false)

        service.reportOutgoingCallStarted(call, handle: handle)
        service.reportCallEnded(call, isRemoteEnd: false)
        callController.completeRequest(at: 0)

        XCTAssertTrue(provider.outgoingCallUUIDs.isEmpty,
                      "a completed start transaction must not revive an ended call")
        XCTAssertEqual(provider.endedCalls.map(\.reason), [.failed])
    }

    func testFailedStartReleasesAudio() {
        let controller = MockCXCallController()
        service = CallKitService(provider: provider, callController: controller)
        let call = CallTestFixtures.call(direction: .outgoing, status: .connecting)
        let handle = CallKitHandle(value: call.peerUri, displayName: profileName1, isPhoneNumber: false)
        var ended: [CallId] = []
        service.onAction = { action in
            if case let .end(id) = action { ended.append(id) }
        }
        service.reportOutgoingCallStarted(call, handle: handle)
        controller.completeRequest(at: 0, error: NSError(domain: "CallKit", code: 1))

        XCTAssertEqual(ended, [call.id], "CallKit cannot activate audio for a rejected call")
        XCTAssertTrue(service.directory.isEmpty)
    }

    func testAnswerPendingPreparesAudio() throws {
        let call = CallTestFixtures.call(direction: .incoming, status: .incoming)
        var actions: [String] = []
        service.onAction = { action in
            switch action {
            case .prepareAudioSession: actions.append("prepare")
            case .answerPending: actions.append("pending")
            case .answer: actions.append("answer")
            default: XCTFail("unexpected action")
            }
        }
        service.previewPendingCall(peerId: call.peerHash, accountId: call.accountId,
                                   displayName: profileName1, hasVideo: false, completion: nil)
        drainMainQueue()
        let uuid = try XCTUnwrap(service.directory.placeholderUUID(peerId: call.peerHash, accountId: call.accountId))
        service.provider(provider, perform: CXAnswerCallAction(call: uuid))
        XCTAssertEqual(actions, ["prepare", "pending"])

        let handle = CallKitHandle(value: call.peerUri, displayName: profileName1, isPhoneNumber: false)
        service.reportIncomingCall(call, handle: handle)
        XCTAssertEqual(actions, ["prepare", "pending", "answer"])
    }

    func testLocalEndBeforeMatchDoesNotReplayAnswer() throws {
        service = CallKitService(provider: provider, callController: MockCXCallController())
        let incoming = CallTestFixtures.call(direction: .incoming, status: .incoming)
        var local = CallTestFixtures.call(id: .local(), direction: .incoming, status: .connecting)
        service.previewPendingCall(peerId: incoming.peerHash, accountId: incoming.accountId,
                                   displayName: profileName1, hasVideo: false, completion: nil)
        drainMainQueue()
        let uuid = try XCTUnwrap(service.directory.placeholderUUID(peerId: incoming.peerHash,
                                                                   accountId: incoming.accountId))
        service.provider(provider, perform: CXAnswerCallAction(call: uuid))
        local.callKitUUID = uuid
        service.reportCallEnded(local, isRemoteEnd: false)

        var ended: [CallId] = []
        service.onAction = { action in
            guard case let .end(id) = action else { return XCTFail("must not accept a cancelled call") }
            ended.append(id)
        }
        let handle = CallKitHandle(value: incoming.peerUri, displayName: profileName1, isPhoneNumber: false)
        service.reportIncomingCall(incoming, handle: handle)
        XCTAssertEqual(ended, [incoming.id])
    }

    func testProviderResetReleasesAudio() {
        let call = CallTestFixtures.call(direction: .incoming, status: .incoming)
        let handle = CallKitHandle(value: call.peerUri, displayName: profileName1, isPhoneNumber: false)
        var reset = false
        service.onAction = { action in
            if case .providerReset = action { reset = true }
        }
        service.reportIncomingCall(call, handle: handle)
        service.providerDidReset(provider)

        XCTAssertTrue(reset)
        XCTAssertTrue(service.directory.isEmpty)
        service.onAction = { _ in XCTFail("a late activation cannot restart a reset provider") }
        service.provider(provider, didActivate: AVAudioSession.sharedInstance())
    }
}
