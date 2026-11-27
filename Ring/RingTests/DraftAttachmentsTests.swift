/*
 *  Copyright (C) 2026-2026 Savoir-faire Linux Inc.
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

import XCTest
import RxSwift
import Combine
@testable import Ring

final class DraftAttachmentStripTests: XCTestCase {
    private let tileSize: CGFloat = 64
    private let spacing: CGFloat = 12

    private func attachments(_ count: Int, status: DraftAttachment.Status = .loading) -> [DraftAttachment] {
        (0..<count).map { DraftAttachment(displayName: "\($0).jpeg", kind: .image, status: status) }
    }

    private func width(forTiles tiles: Int) -> CGFloat {
        CGFloat(tiles) * tileSize + CGFloat(tiles - 1) * spacing
    }

    private func strip(_ attachments: [DraftAttachment], width: CGFloat) -> DraftAttachmentStrip {
        DraftAttachmentStrip(attachments: attachments, availableWidth: width, tileSize: tileSize, spacing: spacing)
    }

    func testShowsEveryAttachmentWhenAllFit() {
        let all = attachments(3)

        let result = strip(all, width: width(forTiles: 3))

        XCTAssertEqual(result.visible.map(\.id), all.map(\.id))
        XCTAssertNil(result.overflow)
    }

    func testOverflowTakesTheLastSlotWhenAttachmentsDoNotFit() {
        let all = attachments(5)

        let result = strip(all, width: width(forTiles: 3))

        XCTAssertEqual(result.visible.map(\.id), all.prefix(2).map(\.id))
        XCTAssertEqual(result.overflow?.cover.id, all[2].id)
        XCTAssertEqual(result.overflow?.count, 3)
    }

    func testOverflowNeverHidesASingleAttachment() {
        let result = strip(attachments(4), width: width(forTiles: 3))

        XCTAssertEqual(result.visible.count, 2)
        XCTAssertEqual(result.overflow?.count, 2)
    }

    func testPartialTileWidthDoesNotAddASlot() {
        let result = strip(attachments(4), width: width(forTiles: 4) - 1)

        XCTAssertEqual(result.visible.count, 2)
        XCTAssertEqual(result.overflow?.count, 2)
    }

    func testWiderStripShowsMoreAttachments() {
        let result = strip(attachments(6), width: width(forTiles: 4))

        XCTAssertEqual(result.visible.count, 3)
        XCTAssertEqual(result.overflow?.count, 3)
    }

    func testNarrowStripKeepsTwoSlots() {
        let narrow = width(forTiles: 1)

        XCTAssertEqual(strip(attachments(2), width: narrow).visible.count, 2)
        XCTAssertNil(strip(attachments(2), width: narrow).overflow)
        XCTAssertEqual(strip(attachments(3), width: narrow).visible.count, 1)
        XCTAssertEqual(strip(attachments(3), width: narrow).overflow?.count, 2)
    }

    func testUnmeasurableWidthKeepsTwoSlots() {
        for width in [0, -10, .infinity, .nan] as [CGFloat] {
            let result = strip(attachments(3), width: width)

            XCTAssertEqual(result.visible.count, 1)
            XCTAssertEqual(result.overflow?.count, 2)
        }
    }

    func testEmptyDraftHasNoTiles() {
        let result = strip([], width: width(forTiles: 3))

        XCTAssertTrue(result.visible.isEmpty)
        XCTAssertNil(result.overflow)
    }

    func testOverflowReportsOnlyHiddenAttachmentStates() {
        let content = OutgoingMessage.Content.text("ready")
        var all = attachments(5, status: .ready(content))
        all[0].status = .loading
        all[1].status = .failed

        let ready = strip(all, width: width(forTiles: 3)).overflow
        XCTAssertEqual(ready?.isLoading, false)
        XCTAssertEqual(ready?.hasFailure, false)

        all[3].status = .loading
        all[4].status = .failed
        let pending = strip(all, width: width(forTiles: 3)).overflow
        XCTAssertEqual(pending?.isLoading, true)
        XCTAssertEqual(pending?.hasFailure, true)
    }
}

final class MessagePanelDraftAttachmentsTests: XCTestCase {
    private var panelState: PublishSubject<State>!
    private var panel: MessagePanelVM!
    private var sent: [[OutgoingMessage]] = []
    private let disposeBag = DisposeBag()

    override func setUp() {
        super.setUp()
        panelState = PublishSubject<State>()
        panel = MessagePanelVM(messagePanelState: panelState)
        sent = []
        panelState
            .subscribe(onNext: { [weak self] state in
                if case .send(let messages)? = state as? MessagePanelState {
                    self?.sent.append(messages)
                }
            })
            .disposed(by: disposeBag)
    }

    private func attachReadyImage(named name: String = "photo.jpeg") {
        panel.attach(displayName: name, kind: .image) { completion in
            completion(.data(displayName: name, data: Data()))
        }
        let loaded = expectation(description: "Attachment finishes loading")
        let subscription = panel.$attachments
            .filter { $0.contains { $0.displayName == name && !$0.isLoading } }
            .prefix(1)
            .sink { _ in loaded.fulfill() }
        wait(for: [loaded], timeout: 2)
        subscription.cancel()
    }

    private func replyTarget() -> MessageContentVM {
        let message = MessageModel(withId: UUID().uuidString, receivedDate: Date(),
                                   content: "Hello", authorURI: "author", incoming: true)
            .updating { $0.id = UUID().uuidString }
        return MessageContentVM(message: message, contextMenuState: PublishSubject<State>(),
                                transferState: PublishSubject<State>(), isHistory: false,
                                preferencesColor: .defaultSwarmColor)
    }

    private func quote() -> MessageReplyTargetVM {
        MessageReplyTargetVM(contextMenuState: PublishSubject<State>(), localJamiId: "local", isIncoming: true)
    }

    func testAttachingWithoutReplyDraftsInsteadOfSending() {
        attachReadyImage()

        XCTAssertEqual(panel.attachments.count, 1)
        XCTAssertNotNil(panel.attachments.first?.readyContent)
        XCTAssertTrue(sent.isEmpty)
    }

    func testFailedLoadStaysInDraft() {
        panel.attach(displayName: "broken.jpeg", kind: .image) { completion in
            completion(nil)
        }
        let failed = expectation(description: "Attachment reports failure")
        let subscription = panel.$attachments
            .filter { $0.first?.isFailed == true }
            .prefix(1)
            .sink { _ in failed.fulfill() }
        wait(for: [failed], timeout: 2)
        subscription.cancel()

        XCTAssertTrue(sent.isEmpty)
    }

    func testSendingDraftSendsEveryAttachmentWithoutParent() {
        attachReadyImage(named: "a.jpeg")
        attachReadyImage(named: "b.jpeg")

        panel.sendDraft(text: "")

        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent.first?.count, 2)
        XCTAssertEqual(sent.first?.map(\.parentId), ["", ""])
        XCTAssertTrue(panel.attachments.isEmpty)
    }

    func testStartingReplyKeepsDraftAttachments() {
        attachReadyImage()
        let target = replyTarget()

        panel.configureReplyTo(message: target, quote: quote())
        panel.sendDraft(text: "")

        XCTAssertEqual(sent.first?.count, 1)
        XCTAssertEqual(sent.first?.first?.parentId, target.message.id)
    }

    func testStartingReplyDiscardsAttachmentsRepliesCannotCarry() {
        attachReadyImage()
        panel.permissions = ConversationPermissions(names: [ConversationPermission.file.rawValue,
                                                            ConversationPermission.textReply.rawValue])

        panel.configureReplyTo(message: replyTarget(), quote: quote())

        XCTAssertTrue(panel.attachments.isEmpty)
    }

    func testSwitchingReplyTargetDiscardsDraftAttachments() {
        panel.configureReplyTo(message: replyTarget(), quote: quote())
        attachReadyImage()

        panel.configureReplyTo(message: replyTarget(), quote: quote())

        XCTAssertTrue(panel.attachments.isEmpty)
    }

    func testCancellingReplyDiscardsDraftAttachments() {
        attachReadyImage()
        panel.configureReplyTo(message: replyTarget(), quote: quote())

        panel.cancelReply()

        XCTAssertTrue(panel.attachments.isEmpty)
        XCTAssertTrue(sent.isEmpty)
    }

    func testReviewStartsAtTheChosenAttachment() {
        attachReadyImage(named: "a.jpeg")
        attachReadyImage(named: "b.jpeg")

        panel.reviewAttachments(from: panel.attachments[1])

        XCTAssertTrue(panel.isReviewingAttachments)
        XCTAssertEqual(panel.reviewedAttachmentId, panel.attachments[1].id)
    }

    func testRemovingLastAttachmentEndsReview() {
        attachReadyImage(named: "a.jpeg")
        attachReadyImage(named: "b.jpeg")
        panel.reviewAttachments(from: panel.attachments[0])

        panel.removeAttachment(panel.attachments[0])
        XCTAssertTrue(panel.isReviewingAttachments)

        panel.removeAttachment(panel.attachments[0])
        XCTAssertFalse(panel.isReviewingAttachments)
    }

    func testSendingDraftEndsReview() {
        attachReadyImage()
        panel.reviewAttachments(from: panel.attachments[0])

        panel.sendDraft(text: "")

        XCTAssertFalse(panel.isReviewingAttachments)
    }
}
