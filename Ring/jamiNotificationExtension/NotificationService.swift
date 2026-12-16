/*
 * Copyright (C) 2021-2025 Savoir-faire Linux Inc.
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

import UserNotifications
import UIKit
import CallKit
import Foundation
import CoreFoundation
import os
import Darwin
import Contacts
import Atomics

/*
 * This class is responsible for handling incoming notifications from the DHT proxy server.
 * The steps are as follows:
 *  1. The notification request is received as a JSON object and is processed to extract the necessary data
 *  2. If the main app is active, the notification data is saved and the app is notified to handle synchronization
 *     instead of the extension
 *  3. If the main app is not active, the notification data is used to start a data stream from the proxy server
 *     over HTTP
 *  4. The data stream is processed line by line, and each line is decrypted and processed
 *  5. The decrypted data is used to obtain the information needed to determine the action to take
 *  6. The action is taken, which may involve presenting a local notification or stopping the current backend
 *     instance and handing off control the foreground app (in the case of an incoming call)
 *
 * The class also handles asynchronous contact-name retrieval for message and active-call notifications.
 * Direct incoming calls use only locally cached names and are handed to the app immediately; a network lookup
 * must never delay CallKit presentation.
 *
 * The actions taken based on the notification data are as follows:
 *  - If the data is a call, the call is presented (the extension can be stopped as the foreground app will take over)
 *  - If the data is a message, the backend is started (if not already active) and events are parsed until the message
 *    body is received and enqueue for presentation
 *  - If the data is a file, the backend is started (if not already active) and events are parsed until the file is
 *    downloaded and the notification is enqueued for presentation
 *  - If the data is a clone request, the backend is started and events are parsed until the clone is completed
 *
 * Backend event handling is kept alive using a simple reference counting mechanism `itemsToPresent` and `syncCompleted`
 * which are incremented and decremented as events are processed and completed. When all events are processed and the
 * clone is completed, the backend is stopped. The HTTP stream is cancelled once all value IDs are processed or the
 * notification times out (25 seconds).
 */

// swiftlint:disable file_length

protocol DarwinNotificationHandler {
    func checkDarwinNotificationResponse(
        queryNotification: CFString,
        responseNotification: CFString,
        localNotificationName: Notification.Name,
        setupAction: (() -> Void)?
    ) -> Bool

    func listenForNotificationResponse(responseNotification: CFString, localNotificationName: NSNotification.Name, completion: @escaping (Bool) -> Void) -> NSObjectProtocol
}

enum NotificationField: String {
    case key
    case accountId = "to"
    case aps
}

enum LocalNotificationType: String {
    case message
    case file
}

struct NotificationConfig {
    let from: String
    var url: URL?
    let body: String
    let conversationId: String
    let groupTitle: String
}

private let notificationLogger = Logger(subsystem: Constants.appIdentifier, category: "NotificationExtension")

func log(_ messages: String...) {
    let message = messages.joined(separator: " ")
    notificationLogger.debug("\(message, privacy: .private)")
}

// MARK: AutoDispatchGroup helper
class AutoDispatchGroup {
    private var taskIds = Set<String>()
    private let group = DispatchGroup()
    private let tasksQueue = DispatchQueue(label: Constants.appIdentifier + ".AutoDispatchGroup.queue")

    func enter(id: String) {
        tasksQueue.sync {
            if taskIds.contains(id) {
                log("Task with ID \(id) already exists")
            } else {
                log("AutoDispatchGroup entering new task: \(id)")
                taskIds.insert(id)
                group.enter()
            }
        }
    }

    func leave(id: String) {
        tasksQueue.sync {
            guard taskIds.contains(id) else { return }
            log("AutoDispatchGroup leaving task: \(id)")
            taskIds.remove(id)
            group.leave()
        }
    }

    func wait(timeout: DispatchTime = .distantFuture) -> DispatchTimeoutResult {
        group.wait(timeout: timeout)
    }
}

private enum ProxyFetchError: Error {
    case status(Int)
    case valuesMissing(Int)
}

class ProxyValueFetcher {
    private static let attemptTimeout: TimeInterval = 10
    private let maxRetries = 1
    private let retryDelay: TimeInterval = 1
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = ProxyValueFetcher.attemptTimeout
        config.timeoutIntervalForResource = ProxyValueFetcher.attemptTimeout
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    func invalidateAndCancelSession() {
        session.invalidateAndCancel()
    }

    func fetch(from url: URL, deadline: Date, onLine: (String) -> Bool, missingValues: () -> Int) async throws -> Int {
        var attempt = 0
        while true {
            do {
                try await streamLines(from: url, onLine: onLine)
                let missing = missingValues()
                guard missing > 0 else { return attempt + 1 }
                throw ProxyFetchError.valuesMissing(missing)
            } catch {
                if Task.isCancelled || !isTransient(error) || !canRetry(after: attempt, before: deadline) {
                    throw error
                }
                log("Retrying value fetch after error: \(error)")
            }
            attempt += 1
            try await Task.sleep(nanoseconds: UInt64(retryDelay * 1_000_000_000))
        }
    }

    private func isTransient(_ error: Error) -> Bool {
        switch error {
        case ProxyFetchError.status(let code):
            return code >= 500
        case ProxyFetchError.valuesMissing:
            return true
        case let urlError as URLError:
            return [.timedOut, .networkConnectionLost, .notConnectedToInternet,
                    .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed].contains(urlError.code)
        default:
            return false
        }
    }

    static func failureDescription(_ error: Error) -> String {
        switch error {
        case ProxyFetchError.status(let code):
            return "status: \(code)"
        case ProxyFetchError.valuesMissing(let count):
            return "values missing: \(count)"
        default:
            let nsError = error as NSError
            return "error domain: \(nsError.domain) code: \(nsError.code)"
        }
    }

    private func canRetry(after attempt: Int, before deadline: Date) -> Bool {
        return attempt < maxRetries && Date().addingTimeInterval(retryDelay + Self.attemptTimeout) <= deadline
    }

    private func streamLines(from url: URL, onLine: (String) -> Bool) async throws {
        log("Starting URL Stream: \(url)")
        let (bytes, response) = try await session.bytes(from: url)
        defer { bytes.task.cancel() }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw ProxyFetchError.status(status) }
        for try await line in bytes.lines {
            guard onLine(line) else { return }
        }
    }
}

private enum FinishReason: String {
    case completed
    case timedOut
    case systemExpiry
    case call
}

private enum PushType: String {
    case resubscribe
    case expired
    case value

    init(data: [String: String]) {
        if let timeout = data["timeout"], timeout != "<null>" {
            self = .resubscribe
        } else if data["exp"] != nil {
            self = .expired
        } else {
            self = .value
        }
    }
}

private enum RequestExit: String {
    case invalidRequest
    case appActive
    case shareExtensionActive
    case resubscribed
    case appGroupUnavailable
    case proxyURLUnavailable
    case deviceLocked
    case streaming
}

private enum ProcessMapExit: String {
    case callAccepted
    case callRejected
    case gitMessage
    case gitMessageAll
    case fileRequest
    case clone
    case unknown
}

// MARK: NotificationService
class NotificationService: UNNotificationServiceExtension {
    typealias LocalNotification = (content: UNMutableNotificationContent, type: LocalNotificationType)
    typealias PendingDocumentNotification = (conversationId: String, documentId: String, config: NotificationConfig)

    private static let localNotificationName = Notification.Name(Constants.appIdentifier + ".appActive.internal")
    private static let localShareExtensionNotificationName = Notification.Name(Constants.appIdentifier + ".shareExtensionActive.internal")

    private let notificationTimeout = DispatchTimeInterval.seconds(25)
    private let streamDeadline: TimeInterval = 15
    private let notificationCenter = CFNotificationCenterGetDarwinNotifyCenter()
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttemptContent = UNMutableNotificationContent()

    // All asynchronous tasks are managed using the AutoDispatchGroup which tracks tasks using
    // IDs. Both the streaming and Jami backend tasks will be waited upon using this group.
    private let autoDispatchGroup = AutoDispatchGroup()
    private let valueFetcher = ProxyValueFetcher()
    private var streamTask: Task<Void, Never>?

    // The following objects are used to manage access to the Jami backend for synchronization
    private var accountIsActive = ManagedAtomic<Bool>(false)
    private var accountId: String = ""
    private var adapterService: AdapterService = AdapterService(withAdapter: Adapter())
    private var jamiTaskId: String = ""
    private var idsToProcess: Set<String> = []
    private var processedIds: Set<String> = []
    private var processAll: Bool = false
    private let taskPropertyQueue = DispatchQueue(label: Constants.appIdentifier + ".TaskProperty.queue")
    private var originalNotificationData: [String: String] = [:]
    // The following describe scheduled events and will be synchronized with the DispatchQueue
    private var itemsToPresent = 0
    private var syncCompleted = false
    private var waitForCloning = false
    // Documents announced while syncing. The daemon downloads each one right after
    // its announcement, so its notification is held until the download ends:
    // presenting it on the announcement would leave the daemon running behind a
    // presented notification. Notifications still held when the extension
    // finishes are presented after the daemon stops.
    private var documentDownloads = CollabDocumentDownloads()
    private var documentNotifications = [PendingDocumentNotification]()
    private var fileUploads = FileUploadHold()

    // A queue of pending message and active-call notifications waiting for a name lookup.
    private let notificationQueue = DispatchQueue(label: Constants.appIdentifier + ".Notification.queue")
    private var pendingLocalNotifications = [String: [LocalNotification]]() // local notification waiting for name lookup
    private var pendingActiveCallNotifications = [String: (notification: LocalNotification, participants: [String])]() // active call notifications waiting for name lookup
    private var names = [String: String]() // map of peerId and best name
    private let thumbnailSize = 100
    private let didFinish = ManagedAtomic<Bool>(false)
    private var receivedAt = Date()

    deinit {
        removeNotificationExtensionQueryListener()
        valueFetcher.invalidateAndCancelSession()
    }

    // Entry point for processing incoming notification requests.
    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        self.contentHandler = contentHandler
        self.receivedAt = Date()
        setupNotificationExtensionQueryListener()

        Task {
            self.processNotificationRequest(request)
            let waitResult = autoDispatchGroup.wait(timeout: .now() + notificationTimeout)
            self.finish(reason: waitResult == .timedOut ? .timedOut : .completed)
        }
    }

    // Handles the initial processing of the notification request.
    private func processNotificationRequest(_ request: UNNotificationRequest) {
        let requestData = requestToDictionary(request: request)
        guard !requestData.isEmpty,
              let accountId = requestData[NotificationField.accountId.rawValue] else {
            logRequestExit(.invalidRequest, data: requestData)
            return
        }

        // Save notification data so that if the main app or share extension is active, the extension can let them handle notification
        saveDataIfNeeded(data: requestData)
        guard !appIsActive() else {
            logRequestExit(.appActive, data: requestData)
            return
        }

        guard !shareExtensionHasAccountActive(accountId: accountId) else {
            logRequestExit(.shareExtensionActive, data: requestData)
            return
        }

        guard !isResubscribe(accountId: accountId, data: requestData) else {
            logRequestExit(.resubscribed, data: requestData)
            return
        }

        log("Handling new notification (app in background)")

        self.accountId = accountId
        self.originalNotificationData = requestData
        let exit = prepareAndStartStreaming(for: request, with: requestData)
        logRequestExit(exit, data: requestData)
    }

    private func logRequestExit(_ exit: RequestExit, data: [String: String]) {
        let pushType = PushType(data: data)
        let idsCount = data["ids"].map { $0.split(separator: ",").count } ?? 0
        let pushTypes = data["pt"] ?? ""
        notificationLogger.notice("""
            processNotificationRequest exit: \(exit.rawValue, privacy: .public) push: \(pushType.rawValue, privacy: .public) \
            ids: \(idsCount, privacy: .public) pt: \(pushTypes, privacy: .public)
            """)
    }

    // Prepares for and starts the data stream based on notification data.
    private func prepareAndStartStreaming(for request: UNNotificationRequest, with requestData: [String: String]) -> RequestExit {
        guard let keyURL = getKeyURL(data: requestData),
              let treatedMessagesURL = getTreatedMessagesURL(data: requestData),
              let proxyURL = getProxyCaches(data: requestData) else {
            return .appGroupUnavailable
        }
        let proxyCache: Data
        switch ProtectedFileReader.read(proxyURL) {
        case .data(let data):
            proxyCache = data
            removeDeviceLockedNotice()
        case .locked:
            // Files stay encrypted until the first unlock after a restart:
            // nothing can be decrypted, so tell the user to unlock instead.
            presentDeviceLockedNoticeIfNeeded()
            return .deviceLocked
        case .missing:
            return .proxyURLUnavailable
        case .failed(let domain, let code):
            notificationLogger.notice("Proxy cache read failed domain: \(domain, privacy: .public) code: \(code, privacy: .public)")
            return .proxyURLUnavailable
        }
        guard let url = getRequestURL(data: requestData, proxyCache: proxyCache) else {
            return .proxyURLUnavailable
        }

        // Transform the comma-separated ids string
        if let idsString = requestData["ids"] {
            self.idsToProcess = Set(idsString.split(separator: ",").map { String($0) })
        }
        self.processAll = self.idsToProcess.isEmpty

        startStreaming(from: url, for: request, keyURL: keyURL, treatedMessagesURL: treatedMessagesURL)
        return .streaming
    }

    // Starts streaming data from a specified URL and processes received lines.
    private func startStreaming(from url: URL, for request: UNNotificationRequest, keyURL: URL, treatedMessagesURL: URL) {
        let taskId = UUID().uuidString
        autoDispatchGroup.enter(id: taskId)
        let startedAt = Date()

        let task = Task { [weak self] in
            guard let self = self else { return }
            defer { self.autoDispatchGroup.leave(id: taskId) }
            do {
                let deadline = self.receivedAt.addingTimeInterval(self.streamDeadline)
                let attempts = try await self.valueFetcher.fetch(from: url, deadline: deadline, onLine: { line in
                    self.processStreamLine(line, with: request, keyURL: keyURL, treatedMessagesURL: treatedMessagesURL)
                }, missingValues: {
                    self.didFinish.load(ordering: .relaxed) || self.processAll ? 0 : self.idsToProcess.count
                })
                self.logStreamingExit("completed attempts: \(attempts)", startedAt: startedAt)
            } catch {
                if Task.isCancelled || (error as? URLError)?.code == .cancelled {
                    self.logStreamingExit("cancelled", startedAt: startedAt)
                } else {
                    self.logStreamingExit(ProxyValueFetcher.failureDescription(error), startedAt: startedAt)
                }
            }
        }
        taskPropertyQueue.sync { streamTask = task }
    }

    private func logStreamingExit(_ outcome: String, startedAt: Date) {
        notificationLogger.notice("startStreaming exit: \(outcome, privacy: .public) duration: \(Date().timeIntervalSince(startedAt), format: .fixed(precision: 2), privacy: .public)s")
    }

    // Processes each line received from the data stream.
    private func processStreamLine(_ line: String, with request: UNNotificationRequest, keyURL: URL, treatedMessagesURL: URL) -> Bool {
        guard !didFinish.load(ordering: .relaxed) else { return false }
        do {
            guard let jsonData = line.data(using: .utf8),
                  let map = try JSONSerialization.jsonObject(with: jsonData, options: .allowFragments) as? [String: Any],
                  let id = map["id"] as? String,
                  map["cypher"] != nil else {
                log("Line doesn't contain a valid schema")
                return true
            }

            guard (idsToProcess.contains(id) || processAll) && processedIds.insert(id).inserted else {
                log("Skipping line; ID is not in the list or already processed: \(id)")
                return true
            }

            log("Processing ID: \(id)")
            idsToProcess.remove(id)
            processMap(map: map, keyURL: keyURL, treatedMessagesURL: treatedMessagesURL, userInfo: request.content.userInfo)
            if didFinish.load(ordering: .relaxed) {
                return false
            }
            if !processAll && idsToProcess.isEmpty {
                log("All IDs processed; Finishing stream")
                return false
            }
        } catch {
            log("Stream decoding error: \(error) line: \(line)")
        }
        return true
    }

    private func processMap(map: [String: Any], keyURL: URL, treatedMessagesURL: URL, userInfo: [AnyHashable: Any]) {
        let result = adapterService.decrypt(keyPath: keyURL.path, accountId: self.accountId, messagesPath: treatedMessagesURL.path, value: map)
        log("Notification type: \(result)")
        switch result {
        case .call(let peerId, let hasVideo):
            guard self.shouldAcceptIncomingCall(peerId: peerId) else {
                logProcessMapExit(.callRejected)
                return
            }
            logProcessMapExit(.callAccepted)
            let name = self.bestName(accountId: self.accountId, contactId: peerId)
            let info = IncomingCallPayloadBuilder.build(
                originalData: self.originalNotificationData,
                peerId: peerId,
                hasVideo: hasVideo,
                accountId: self.accountId,
                cachedDisplayName: name
            )
            self.finish(reason: .call, callInfo: info)
            return
        case .gitMessage(let convId):
            logProcessMapExit(convId.isEmpty ? .gitMessageAll : .gitMessage)
            self.handleGitMessage(convId: convId, loadAll: convId.isEmpty) // async
        case .fileRequest(let convId):
            logProcessMapExit(.fileRequest)
            self.taskPropertyQueue.sync { self.fileUploads.requested(conversationId: convId, at: ProcessInfo.processInfo.systemUptime) }
            DispatchQueue.global().asyncAfter(deadline: .now() + FileUploadHold.requestTimeout) { [weak self] in
                self?.verifyTasksStatus()
            }
            self.handleGitMessage(convId: convId, loadAll: false) // async
        case .clone:
            logProcessMapExit(.clone)
            // Should start daemon and wait until clone completed
            self.taskPropertyQueue.sync { self.waitForCloning = true }
            self.handleGitMessage(convId: "", loadAll: false) // async
        case .unknown:
            logProcessMapExit(.unknown)
        }
    }

    private func logProcessMapExit(_ exit: ProcessMapExit) {
        notificationLogger.notice("processMap exit: \(exit.rawValue, privacy: .public)")
    }

    private func shouldAcceptIncomingCall(peerId: String) -> Bool {
        let filter = IncomingCallFilter(
            allowUnknown: self.adapterService.allowsIncomingCallsFromUnknown(accountId: self.accountId),
            contactDetails: self.adapterService.getContacts(accountId: self.accountId)
        )
        return filter.shouldAccept(peerId: peerId)
    }

    override func serviceExtensionTimeWillExpire() {
        finish(reason: .systemExpiry)
    }

    private func isResubscribe(accountId: String, data: [String: String]) -> Bool {
        guard PushType(data: data) == .resubscribe else {
            return false
        }
        self.accountIsActive.store(true, ordering: .relaxed)
        self.adapterService.startAccount(accountId: accountId, convId: "", loadAll: false)
        self.adapterService.pushNotificationReceived(accountId: accountId, data: data)
        // TODO: comment this a bit more
        // wait to proceed pushNotificationReceived
        sleep(10)
        return true
    }

    private func handleGitMessage(convId: String, loadAll: Bool) {
        // If the account is already active, return, otherwise we set it to active and continue
        if self.accountIsActive.compareExchange(expected: false, desired: true, ordering: .relaxed).original {
            return
        }

        if !self.originalNotificationData.isEmpty {
            self.adapterService.pushNotificationReceived(accountId: self.accountId, data: self.originalNotificationData)
        }

        let accountJamiId = self.adapterService.getAccountJamiId(accountId: self.accountId)

        jamiTaskId = UUID().uuidString
        self.autoDispatchGroup.enter(id: jamiTaskId)
        self.adapterService.startAccountsWithListener(accountId: self.accountId, convId: convId, loadAll: loadAll) { [weak self] event, eventData in
            guard let self = self else {
                return
            }

            // Plain-text stripping only; avoid MessageMarkdown (SwiftUI bubble rendering) in this extension target.
            var notifConfig = NotificationConfig(from: eventData.jamiId, url: nil, body: MessageMarkdownPlainText.display(from: eventData.content),
                                                 conversationId: eventData.conversationId, groupTitle: eventData.groupTitle)

            switch event {
            case .message:
                CommonHelpers.setUpdatedConversations(accountId: self.accountId, conversationId: eventData.conversationId)
                if accountJamiId == eventData.jamiId {
                    return
                }
                self.taskPropertyQueue.sync { self.itemsToPresent += 1 }
                self.configureAndPresentNotification(config: notifConfig, type: LocalNotificationType.message)
            case .fileTransferDone:
                CommonHelpers.setUpdatedConversations(accountId: self.accountId, conversationId: eventData.conversationId)
                if accountJamiId == eventData.jamiId {
                    self.verifyTasksStatus()
                    return
                }
                // If the content is a URL then we have already downloaded the file and can present the notification,
                // otherwise we need to download the file first, so add it to the items to present
                if let url = URL(string: eventData.content) {
                    notifConfig.url = url
                    self.configureAndPresentNotification(config: notifConfig, type: LocalNotificationType.file)
                } else {
                    self.taskPropertyQueue.sync { self.itemsToPresent -= 1 }
                    self.verifyTasksStatus()
                }
            case .syncCompleted:
                self.taskPropertyQueue.sync { self.syncCompleted = true }
                self.verifyTasksStatus()
            case .fileTransferInProgress:
                if accountJamiId == eventData.jamiId {
                    return
                }
                self.taskPropertyQueue.sync { self.itemsToPresent += 1 }
            case .invitation:
                CommonHelpers.setUpdatedConversations(accountId: self.accountId, conversationId: eventData.conversationId)
                self.taskPropertyQueue.sync {
                    self.syncCompleted = true
                    if accountJamiId != eventData.jamiId {
                        self.itemsToPresent += 1
                    }
                }
                if accountJamiId != eventData.jamiId {
                    self.configureAndPresentNotification(config: notifConfig, type: LocalNotificationType.message)
                }
            case .conversationCloned:
                self.taskPropertyQueue.sync { self.waitForCloning = false }
                self.verifyTasksStatus()
            case .activeCall:
                guard let calls = eventData.calls, !calls.isEmpty else { return }
                CommonHelpers.setUpdatedConversations(accountId: self.accountId, conversationId: eventData.conversationId)
                self.taskPropertyQueue.sync { self.itemsToPresent += 1 }
                self.configureAndPresentCallNotification(config: notifConfig, calls: calls, accountId: eventData.accountId)
            case .documentShared, .documentReplicated:
                self.handleDocumentEvent(event, eventData: eventData, accountJamiId: accountJamiId)
            case .fileUploadStarted, .fileUploadEnded:
                self.handleFileUploadEvent(event, eventData: eventData)
            case .conversationUpdated, .memberJoined:
                self.handleConversationUpdate(event, eventData: eventData, accountJamiId: accountJamiId)
            }
        }
    }

    private func verifyTasksStatus() {
        // waiting for lookup
        self.notificationQueue.sync {
            if !pendingLocalNotifications.isEmpty {
                return
            }
        }
        self.taskPropertyQueue.sync {
            // We could finish in two cases:
            // 1. we did not start account we are not waiting for the signals from the daemon
            // 2. conversation synchronization completed, all files downloaded and all documents replicated
            if !self.accountIsActive.load(ordering: .relaxed) ||
                (self.syncCompleted && self.itemsToPresent == 0 && !self.waitForCloning && !self.documentDownloads.isAwaiting &&
                    !self.fileUploads.isHolding(at: ProcessInfo.processInfo.systemUptime)) {
                self.autoDispatchGroup.leave(id: jamiTaskId)
            }
        }
    }

    private func finish(reason: FinishReason, callInfo: [AnyHashable: Any]? = nil) {
        let elapsed = Date().timeIntervalSince(self.receivedAt)
        let result = didFinish.compareExchange(
            expected: false,
            desired: true,
            ordering: .acquiringAndReleasing
        )
        guard result.exchanged else {
            notificationLogger.notice("finish exit: alreadyFinished reason: \(reason.rawValue, privacy: .public) elapsed: \(elapsed, format: .fixed(precision: 2), privacy: .public)s")
            return
        }
        self.taskPropertyQueue.sync { self.streamTask }?.cancel()
        removeNotificationExtensionQueryListener()
        let heldDocumentConfigs = self.taskPropertyQueue.sync { () -> [NotificationConfig] in
            defer { self.documentNotifications.removeAll() }
            return self.documentNotifications.map { $0.config }
        }
        let heldDocumentNotifications = heldDocumentConfigs.map { self.configureNotification(config: $0, type: .message) }
        let accountWasActive = self.accountIsActive.compareExchange(expected: true, desired: false, ordering: .relaxed).original
        if accountWasActive {
            self.adapterService.stop(accountId: self.accountId)
        } else {
            self.adapterService.removeDelegate()
        }
        // cleanup pending notifications
        self.notificationQueue.sync {
            let pendingCount = pendingLocalNotifications.values.reduce(0) { $0 + $1.count }
            notificationLogger.notice("""
                finish exit: \(reason.rawValue, privacy: .public) elapsed: \(elapsed, format: .fixed(precision: 2), privacy: .public)s \
                accountWasActive: \(accountWasActive, privacy: .public) pending: \(pendingCount, privacy: .public)
                """)
            if let info = callInfo {
                self.presentCall(info: info)
            } else {
                for notifications in pendingLocalNotifications {
                    for notification in notifications.value {
                        self.presentLocalNotification(notification: notification)
                    }
                }
                pendingLocalNotifications.removeAll()
                for notification in heldDocumentNotifications {
                    self.presentLocalNotification(notification: notification)
                }
            }
        }
        if let contentHandler = contentHandler {
            contentHandler(self.bestAttemptContent)
        }
        log("Finished handling notification")
    }

    private func appIsActive() -> Bool {
        return checkDarwinNotificationResponse(
            queryNotification: Constants.notificationReceived,
            responseNotification: Constants.notificationAppIsActive,
            localNotificationName: NotificationService.localNotificationName,
            setupAction: nil
        )
    }

    private func shareExtensionHasAccountActive(accountId: String) -> Bool {
        return checkDarwinNotificationResponse(
            queryNotification: Constants.notificationShareExtensionIsActive,
            responseNotification: Constants.notificationShareExtensionResponse,
            localNotificationName: NotificationService.localShareExtensionNotificationName,
            setupAction: nil
        )
    }

    private func setupNotificationExtensionQueryListener() {
        // If we currently process notification, we should prevent share extension from set account
        // active, or both, share extension and notification extension will have incorrect state.
        let observer = Unmanaged.passUnretained(self).toOpaque()

        CFNotificationCenterAddObserver(notificationCenter,
                                        observer, { (_, observer, _, _, _) in
                                            guard let observer = observer else { return }
                                            let notificationService = Unmanaged<NotificationService>.fromOpaque(observer).takeUnretainedValue()
                                            notificationService.handleNotificationExtensionQuery()
                                        },
                                        Constants.notificationExtensionIsActive,
                                        nil,
                                        .deliverImmediately)
    }

    private func removeNotificationExtensionQueryListener() {
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterRemoveObserver(notificationCenter, observer, CFNotificationName(Constants.notificationExtensionIsActive), nil)
    }

    private func handleNotificationExtensionQuery() {
        // Respond if we have an active account
        if accountIsActive.load(ordering: .relaxed) {
            CFNotificationCenterPostNotification(notificationCenter,
                                                 CFNotificationName(Constants.notificationExtensionResponse),
                                                 nil,
                                                 nil,
                                                 true)
        }
    }
}

// MARK: Request data
extension NotificationService {
    private func saveDataIfNeeded(data: [String: String]) {
        guard let userDefaults = UserDefaults(suiteName: Constants.appGroupIdentifier) else {
            return
        }
        var notificationData = [[String: String]]()
        if let existingData = userDefaults.object(forKey: Constants.notificationData) as? [[String: String]] {
            notificationData = existingData
        }
        notificationData.append(data)
        userDefaults.set(notificationData, forKey: Constants.notificationData)
    }

    private func requestToDictionary(request: UNNotificationRequest) -> [String: String] {
        var dictionary = [String: String]()
        let userInfo = request.content.userInfo
        for key in userInfo.keys {
            /// "aps" is a field added for alert notification type, so it could be received in the extension. This field is not needed by dht
            if String(describing: key) == NotificationField.aps.rawValue {
                continue
            }
            if let value = userInfo[key] {
                let keyString = String(describing: key)
                let valueString = String(describing: value)
                dictionary[keyString] = valueString
            }
        }
        return dictionary
    }
}

// MARK: Name retrieval
extension NotificationService {
    private func bestName(accountId: String, contactId: String) -> String {
        if let name = self.names[contactId], !name.isEmpty {
            return name
        }
        if let contactProfileName = self.contactProfileName(accountId: accountId, contactId: contactId),
           !contactProfileName.isEmpty {
            self.names[contactId] = contactProfileName
            return contactProfileName
        }
        let registeredName = self.adapterService.getNameFor(address: contactId, accountId: accountId)
        if !registeredName.isEmpty {
            self.names[contactId] = registeredName
        }
        return registeredName
    }

    private func startAddressLookup(address: String) {
        var nameServer = self.adapterService.getNameServerFor(accountId: self.accountId)
        nameServer = ensureURLPrefix(urlString: nameServer)
        let urlString = nameServer + "/addr/" + address
        guard let url = URL(string: urlString) else {
            self.lookupCompleted(address: address)
            return
        }
        let defaultSession = URLSession(configuration: .default)
        let task = defaultSession.dataTask(with: url) {[weak self](data, response, _) in
            guard let self = self else { return }
            var name: String?
            defer {
                self.lookupCompleted(address: address)
            }
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200,
                  let data = data else {
                return
            }
            do {
                guard let map = try JSONSerialization.jsonObject(with: data, options: .allowFragments) as? [String: String] else { return }
                if map["name"] != nil {
                    name = map["name"]
                    self.names[address] = name
                }
            } catch {
                log("Serialization failed: \(error)")
            }
        }
        task.resume()
    }

    private func ensureURLPrefix(urlString: String) -> String {
        var urlWithPrefix = urlString
        if !urlWithPrefix.hasPrefix("http://") && !urlWithPrefix.hasPrefix("https://") {
            urlWithPrefix = "http://" + urlWithPrefix
        }
        return urlWithPrefix
    }

    private func lookupCompleted(address: String) {
        let name = self.names[address]
        self.notificationQueue.sync { [weak self] in
            guard let self = self else { return }
            if let (notification, participants) = self.pendingActiveCallNotifications[address],
               let accountId = notification.content.userInfo[Constants.NotificationUserInfoKeys.accountID.rawValue] as? String {
                self.handleActiveCallNotification(notification: notification, participants: participants, accountId: accountId)
                return
            }

            for pending in pendingLocalNotifications where pending.key == address {
                let notifications = pending.value
                for notification in notifications {
                    if let name = name {
                        notification.content.title = name
                    }
                    presentLocalNotification(notification: notification)
                }
                pendingLocalNotifications.removeValue(forKey: address)
            }
        }
    }
}

// MARK: Paths and URLs
extension NotificationService {
    private func getRequestURL(data: [String: String], proxyURL: URL) -> URL? {
        guard let key = data[NotificationField.key.rawValue] else {
            return nil
        }
        return proxyURL.appendingPathComponent(key)
    }

    private func getRequestURL(data: [String: String], proxyCache: Data) -> URL? {
        guard let key = data[NotificationField.key.rawValue] else {
            return nil
        }
        guard let map = try? JSONSerialization.jsonObject(with: proxyCache, options: .allowFragments) as? [String: String],
              var proxyAddress = map.first?.value else {
            return nil
        }

        proxyAddress = ensureURLPrefix(urlString: proxyAddress)
        guard let urlPrpxy = URL(string: proxyAddress) else { return nil }
        return urlPrpxy.appendingPathComponent(key)
    }

    private func getKeyURL(data: [String: String]) -> URL? {
        guard let documentsPath = Constants.documentsPath,
              let accountId = data[NotificationField.accountId.rawValue] else {
            return nil
        }
        return documentsPath.appendingPathComponent(accountId).appendingPathComponent("ring_device.key")
    }

    private func getTreatedMessagesURL(data: [String: String]) -> URL? {
        guard let cachesPath = Constants.cachesPath,
              let accountId = data[NotificationField.accountId.rawValue] else {
            return nil
        }
        return cachesPath.appendingPathComponent(accountId).appendingPathComponent("treatedMessages")
    }

    private func getProxyCaches(data: [String: String]) -> URL? {
        guard let cachesPath = Constants.cachesPath,
              let accountId = data[NotificationField.accountId.rawValue] else {
            return nil
        }
        return cachesPath.appendingPathComponent(accountId).appendingPathComponent("dhtproxy")
    }

    private func contactProfileName(accountId: String, contactId: String) -> String? {
        guard let documents = Constants.documentsPath else { return nil }
        let path = ProfilePathHelper.existingContactProfilePath(accountId: accountId,
                                                                contactId: contactId,
                                                                documents: documents)
        let customPath = ProfilePathHelper.customProfilePath(accountId: accountId,
                                                             contactId: contactId,
                                                             documents: documents)
        return VCardUtils.nameFromMergedProfile(basePath: path, customPath: customPath)
    }
}

// MARK: DarwinNotificationHandler
extension NotificationService: DarwinNotificationHandler {
    func checkDarwinNotificationResponse(
        queryNotification: CFString,
        responseNotification: CFString,
        localNotificationName: Notification.Name,
        setupAction: (() -> Void)?
    ) -> Bool {
        let group = DispatchGroup()
        var nsObserverToken: NSObjectProtocol?

        defer {
            if let token = nsObserverToken {
                NotificationCenter.default.removeObserver(token)
            }
            let observer = Unmanaged.passUnretained(self).toOpaque()
            CFNotificationCenterRemoveObserver(notificationCenter, observer, CFNotificationName(responseNotification), nil)
            group.leave()
        }

        var hasResponse = false
        group.enter()

        setupAction?()

        nsObserverToken = self.listenForNotificationResponse(responseNotification: responseNotification, localNotificationName: localNotificationName) { _ in
            hasResponse = true
        }

        CFNotificationCenterPostNotification(notificationCenter, CFNotificationName(queryNotification), nil, nil, true)

        _ = group.wait(timeout: .now() + 0.3)

        return hasResponse
    }

    func listenForNotificationResponse(responseNotification: CFString, localNotificationName: NSNotification.Name, completion: @escaping (Bool) -> Void) -> NSObjectProtocol {
        let observer = Unmanaged.passUnretained(self).toOpaque()

        if responseNotification == Constants.notificationAppIsActive {
            CFNotificationCenterAddObserver(notificationCenter,
                                            observer, { (_, _, _, _, _) in
                                                NotificationCenter.default.post(name: NotificationService.localNotificationName,
                                                                                object: nil,
                                                                                userInfo: nil)
                                            },
                                            responseNotification,
                                            nil,
                                            .deliverImmediately)
        } else if responseNotification == Constants.notificationShareExtensionResponse {
            CFNotificationCenterAddObserver(notificationCenter,
                                            observer, { (_, _, _, _, _) in
                                                NotificationCenter.default.post(name: NotificationService.localShareExtensionNotificationName,
                                                                                object: nil,
                                                                                userInfo: nil)
                                            },
                                            responseNotification,
                                            nil,
                                            .deliverImmediately)
        }

        return NotificationCenter.default.addObserver(forName: localNotificationName, object: nil, queue: nil) { _ in
            completion(true)
        }
    }
}

// MARK: Present and update notifications
extension NotificationService {
    private func createAttachment(identifier: String, image: UIImage, options: [NSObject: AnyObject]?) -> UNNotificationAttachment? {
        let fileManager = FileManager.default
        let tmpSubFolderName = ProcessInfo.processInfo.globallyUniqueString
        let tmpSubFolderURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(tmpSubFolderName, isDirectory: true)
        do {
            try fileManager.createDirectory(at: tmpSubFolderURL, withIntermediateDirectories: true, attributes: nil)
            let imageFileIdentifier = identifier
            let fileURL = tmpSubFolderURL.appendingPathComponent(imageFileIdentifier)
            let imageData = image.jpegData(compressionQuality: 0.7)
            try imageData?.write(to: fileURL)
            let imageAttachment = try UNNotificationAttachment.init(identifier: identifier, url: fileURL, options: options)
            return imageAttachment
        } catch {}
        return nil
    }

    func createThumbnailImage(fileURLString: String) -> UIImage? {
        guard let escapedPath = fileURLString.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }

        // Construct the file URL with the correct scheme and path
        guard let fileURL = URL(string: "file://" + escapedPath) else {
            return nil
        }

        let size = CGSize(width: thumbnailSize, height: thumbnailSize)

        guard let imageSource = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let imageProperties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
              let pixelWidth = imageProperties[kCGImagePropertyPixelWidth] as? Int,
              let pixelHeight = imageProperties[kCGImagePropertyPixelHeight] as? Int,
              let downsampledImage = createDownsampledImage(imageSource: imageSource,
                                                            targetSize: size,
                                                            pixelWidth: pixelWidth,
                                                            pixelHeight: pixelHeight) else {
            return nil
        }
        return UIImage(cgImage: downsampledImage)
    }

    func createDownsampledImage(imageSource: CGImageSource, targetSize: CGSize, pixelWidth: Int, pixelHeight: Int) -> CGImage? {
        let maxDimension = max(targetSize.width, targetSize.height)
        let options: [CFString: Any] = [
            kCGImageSourceThumbnailMaxPixelSize: maxDimension,
            kCGImageSourceCreateThumbnailFromImageAlways: true
        ]

        return CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary)
    }

    // A generic function that configures a notification with the given content and type, and returns the notification
    private func configureNotification(config: NotificationConfig, type: LocalNotificationType) -> LocalNotification {
        let content = UNMutableNotificationContent()
        content.sound = SoundSettings().notificationSound(accountId: self.accountId)
        var data = [String: String]()
        data[Constants.NotificationUserInfoKeys.participantID.rawValue] = config.from
        data[Constants.NotificationUserInfoKeys.accountID.rawValue] = self.accountId
        data[Constants.NotificationUserInfoKeys.conversationID.rawValue] = config.conversationId
        content.userInfo = data
        switch type {
        case .message:
            content.body = config.body
        case .file:
            if let url = config.url {
                let imageName = url.lastPathComponent
                content.body = imageName
                if let image = createThumbnailImage(fileURLString: url.path),
                   let attachement = createAttachment(identifier: imageName, image: image, options: nil) {
                    content.attachments = [ attachement ]
                }
            }
        }
        if !config.groupTitle.isEmpty {
            content.title = config.groupTitle
        } else {
            content.title = self.bestName(accountId: self.accountId, contactId: config.from)
        }
        if content.title.isEmpty {
            content.title = config.from
        }
        return (content, type)
    }

    private func configureAndPresentNotification(config: NotificationConfig, type: LocalNotificationType) {
        let notif = self.configureNotification(config: config, type: type)
        // If the title is a URI, do a lookup and queue presentation
        if notif.content.title == config.from {
            enqueueNotificationForNameUpdate(notification: notif, peerId: config.from)
        } else {
            self.presentLocalNotification(notification: notif)
        }
    }

    private func presentLocalNotification(notification: LocalNotification) {
        let content = notification.content
        setNotificationCount(notification: content)
        let notificationTrigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.01, repeats: false)
        let notificationRequest = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: notificationTrigger)
        UNUserNotificationCenter.current().add(notificationRequest) { [weak self] (error) in
            if let error = error {
                log("Unable to Add Notification Request: (\(error), \(error.localizedDescription))")
            }
            guard let self = self else { return }
            self.taskPropertyQueue.sync { self.itemsToPresent -= 1 }
            self.verifyTasksStatus()
        }
    }

    // Shown once per locked period: the fixed identifier lets later pushes see
    // that it is already delivered. The extension waits until it is added.
    private func presentDeviceLockedNoticeIfNeeded() {
        let taskId = UUID().uuidString
        autoDispatchGroup.enter(id: taskId)
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { [weak self] delivered in
            guard DeviceLockedNotice.shouldPresent(deliveredIdentifiers: delivered.map { $0.request.identifier }) else {
                self?.autoDispatchGroup.leave(id: taskId)
                return
            }
            let content = UNMutableNotificationContent()
            content.body = L10n.Notifications.deviceLocked
            content.sound = .default
            let request = UNNotificationRequest(identifier: DeviceLockedNotice.identifier, content: content, trigger: nil)
            center.add(request) { error in
                if let error = error as NSError? {
                    notificationLogger.notice("Device locked notice error domain: \(error.domain, privacy: .public) code: \(error.code, privacy: .public)")
                }
                self?.autoDispatchGroup.leave(id: taskId)
            }
        }
    }

    private func removeDeviceLockedNotice() {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [DeviceLockedNotice.identifier])
    }

    private func presentCall(info: [AnyHashable: Any]) {
        CXProvider.reportNewIncomingVoIPPushPayload(info, completion: { error in
            if let error = error as NSError? {
                notificationLogger.notice("VoIP handoff error domain: \(error.domain, privacy: .public) code: \(error.code, privacy: .public)")
            } else {
                notificationLogger.notice("VoIP handoff succeeded")
            }
        })
        self.pendingLocalNotifications.removeAll()
    }

    private func enqueueNotificationForNameUpdate(notification: LocalNotification, peerId: String) {
        self.notificationQueue.sync {
            if var pending = pendingLocalNotifications[peerId] {
                pending.append(notification)
                pendingLocalNotifications[peerId] = pending
            } else {
                pendingLocalNotifications[peerId] = [notification]
            }
        }
        startAddressLookup(address: peerId)
    }

    private func setNotificationCount(notification: UNMutableNotificationContent) {
        guard let userDefaults = UserDefaults(suiteName: Constants.appGroupIdentifier) else {
            return
        }

        if let count = userDefaults.object(forKey: Constants.notificationsCount) as? NSNumber {
            let new: NSNumber = count.intValue + 1 as NSNumber
            notification.badge = new
            userDefaults.set(new, forKey: Constants.notificationsCount)
        }
    }
}

// MARK: active calls
extension NotificationService {
    private func configureAndPresentCallNotification(config: NotificationConfig, calls: [ActiveCall], accountId: String) {
        let notification = configureNotification(config: config, type: .message)
        var info = notification.content.userInfo
        info[Constants.NotificationUserInfoKeys.callURI.rawValue] = calls.first?.constructURI()
        notification.content.userInfo = info
        notification.content.body = L10n.Calls.activeCallInConversation
        configureCallActions(notification: notification, calls: calls, info: &info)

        if let conversationTitle = getConversationTitle(accountId: accountId, conversationId: config.conversationId) {
            notification.content.title = conversationTitle
            presentLocalNotification(notification: notification)
        } else {
            handlePresentationWithoutconverationTitle(notification: notification, accountId: accountId, conversationId: config.conversationId)
        }
    }

    private func getConversationTitle(accountId: String, conversationId: String) -> String? {
        guard let convInfo = adapterService.getConversationInfo(accountId: accountId, conversationId: conversationId),
              let title = convInfo[ConversationAttributes.title.rawValue] else {
            return nil
        }
        return "\(title)"
    }

    private func handlePresentationWithoutconverationTitle(notification: LocalNotification, accountId: String, conversationId: String) {
        guard let participants = adapterService.getConversationMemebers(accountId: accountId, conversationId: conversationId),
              let localJamiId = adapterService.getAccountJamiId(accountId: accountId) else {
            return
        }

        let filteredParticipants = participants.filter { $0 != localJamiId }
        let participantNames = Dictionary(uniqueKeysWithValues: filteredParticipants.map {
            ($0, self.bestName(accountId: accountId, contactId: $0))
        })

        let nonEmptyNames = participantNames.filter { !$0.value.isEmpty }
        let remainingParticipants = participantNames.filter { $0.value.isEmpty }

        if nonEmptyNames.count >= 3 || remainingParticipants.isEmpty {
            buildTitleForNotification(notification: notification, nonEmptyNames: nonEmptyNames, totalCount: participantNames.count)
            self.presentLocalNotification(notification: notification)

            cleanupActiveCallNotifications(for: notification)
        } else {
            lookupParticipants(notification: notification, nonEmptyNames: nonEmptyNames, remainingParticipants: remainingParticipants, filteredParticipants: filteredParticipants)
        }
    }

    private func lookupParticipants(notification: LocalNotification, nonEmptyNames: [String: String], remainingParticipants: [String: String], filteredParticipants: [String]) {
        let neededLookups = min(3 - nonEmptyNames.count, remainingParticipants.count)
        let participantsToLookup = Array(remainingParticipants.keys.prefix(neededLookups))

        if let firstParticipant = participantsToLookup.first {
            storeAndStartLookup(notification: notification, participant: firstParticipant, participants: filteredParticipants)
        }

        participantsToLookup.forEach { startAddressLookup(address: $0) }
    }

    private func storeAndStartLookup(notification: LocalNotification, participant: String, participants: [String]) {
        notificationQueue.sync {
            pendingActiveCallNotifications[participant] = (notification, participants)
        }
        startAddressLookup(address: participant)
    }

    private func configureCallActions(notification: LocalNotification, calls: [ActiveCall], info: inout [AnyHashable: Any]) {
        let acceptVideoAction = UNNotificationAction(
            identifier: Constants.NotificationAction.acceptVideo.rawValue,
            title: Constants.NotificationActionTitle.acceptWithVideo.toString(),
            options: [.foreground, .authenticationRequired],
            icon: UNNotificationActionIcon(systemImageName: Constants.NotificationActionIcon.video.rawValue)
        )

        let acceptAudioAction = UNNotificationAction(
            identifier: Constants.NotificationAction.acceptAudio.rawValue,
            title: Constants.NotificationActionTitle.acceptWithAudio.toString(),
            options: [.foreground, .authenticationRequired],
            icon: UNNotificationActionIcon(systemImageName: Constants.NotificationActionIcon.audio.rawValue)
        )

        notification.content.interruptionLevel = .timeSensitive

        let callCategory = UNNotificationCategory(
            identifier: Constants.NotificationCategory.call.rawValue,
            actions: [acceptVideoAction, acceptAudioAction],
            intentIdentifiers: [],
            options: [.customDismissAction, .hiddenPreviewsShowTitle]
        )

        UNUserNotificationCenter.current().setNotificationCategories([callCategory])

        notification.content.categoryIdentifier = Constants.NotificationCategory.call.rawValue
    }

    private func handleActiveCallNotification(notification: LocalNotification, participants: [String], accountId: String) {
        let participantNames = Dictionary(uniqueKeysWithValues: participants.map {
            ($0, self.bestName(accountId: accountId, contactId: $0))
        })

        let nonEmptyNames = participantNames.filter { !$0.value.isEmpty }
        let remainingParticipants = participantNames.filter { $0.value.isEmpty }

        if nonEmptyNames.count >= 3 || remainingParticipants.isEmpty {
            buildTitleForNotification(notification: notification, nonEmptyNames: nonEmptyNames, totalCount: participantNames.count)
            self.presentLocalNotification(notification: notification)

            cleanupActiveCallNotifications(for: notification)
        }
    }

    private func buildTitleForNotification(notification: LocalNotification, nonEmptyNames: [String: String], totalCount: Int) {
        var title: String
        if nonEmptyNames.count == 1 {
            title = nonEmptyNames.first!.value
        } else if nonEmptyNames.count == 2 {
            title = nonEmptyNames.map { $0.value }.joined(separator: " and ")
        } else {
            let firstThree = nonEmptyNames.prefix(3)
            let remainingCount = totalCount - 3
            title = firstThree.map { $0.value }.joined(separator: ", ")
            if remainingCount > 0 {
                title += " and \(remainingCount) others"
            }
        }
        notification.content.title = title
    }

    private func cleanupActiveCallNotifications(for notification: LocalNotification) {
        guard let conversationId = notification.content.userInfo[Constants.NotificationUserInfoKeys.conversationID.rawValue] as? String else { return }
        for (key, _) in self.pendingActiveCallNotifications {
            if let notif = self.pendingActiveCallNotifications[key]?.notification,
               notif.content.userInfo[Constants.NotificationUserInfoKeys.conversationID.rawValue] as? String == conversationId {
                self.pendingActiveCallNotifications.removeValue(forKey: key)
            }
        }
    }

}

// MARK: File uploads
extension NotificationService {
    private func handleFileUploadEvent(_ event: AdapterService.EventType, eventData: EventData) {
        switch event {
        case .fileUploadStarted:
            self.taskPropertyQueue.sync { self.fileUploads.started(conversationId: eventData.conversationId) }
        case .fileUploadEnded:
            self.taskPropertyQueue.sync { self.fileUploads.ended() }
            self.verifyTasksStatus()
        default:
            break
        }
    }
}

// MARK: Conversation updates
extension NotificationService {
    private func handleConversationUpdate(_ event: AdapterService.EventType, eventData: EventData, accountJamiId: String?) {
        CommonHelpers.setUpdatedConversations(accountId: self.accountId, conversationId: eventData.conversationId)
        guard event == .memberJoined,
              accountJamiId != eventData.jamiId,
              self.isOneToOne(accountId: eventData.accountId, conversationId: eventData.conversationId) else {
            return
        }
        let acceptedConfig = NotificationConfig(from: eventData.jamiId, url: nil, body: L10n.Notifications.contactRequestAccepted,
                                                conversationId: eventData.conversationId, groupTitle: "")
        self.taskPropertyQueue.sync { self.itemsToPresent += 1 }
        self.configureAndPresentNotification(config: acceptedConfig, type: LocalNotificationType.message)
    }

    private func isOneToOne(accountId: String, conversationId: String) -> Bool {
        let info = adapterService.getConversationInfo(accountId: accountId, conversationId: conversationId)
        return info?[ConversationAttributes.mode.rawValue] == "0"
    }
}

// MARK: Collaborative documents
extension NotificationService {
    private func handleDocumentEvent(_ event: AdapterService.EventType, eventData: EventData, accountJamiId: String?) {
        switch event {
        case .documentShared:
            self.documentShared(eventData, accountJamiId: accountJamiId)
        case .documentReplicated:
            self.documentReplicated(eventData)
        default:
            break
        }
    }

    private func documentShared(_ eventData: EventData, accountJamiId: String?) {
        CommonHelpers.setUpdatedConversations(accountId: self.accountId, conversationId: eventData.conversationId)
        let conversationId = eventData.conversationId
        let documentId = eventData.documentId
        let name = eventData.content.isEmpty ? L10n.Collab.untitled : eventData.content
        let config = NotificationConfig(from: eventData.jamiId, url: nil, body: L10n.Collab.documentShared(name),
                                        conversationId: conversationId, groupTitle: eventData.groupTitle)
        let presentNow = self.taskPropertyQueue.sync { () -> Bool in
            self.documentDownloads.documentAnnounced(conversationId: conversationId, documentId: documentId)
            if accountJamiId == eventData.jamiId {
                return false
            }
            if self.documentDownloads.isAwaiting(conversationId: conversationId, documentId: documentId) {
                self.documentNotifications.append((conversationId: conversationId, documentId: documentId, config: config))
                return false
            }
            self.itemsToPresent += 1
            return true
        }
        if presentNow {
            self.configureAndPresentNotification(config: config, type: LocalNotificationType.message)
        }
    }

    private func documentReplicated(_ eventData: EventData) {
        let conversationId = eventData.conversationId
        let documentId = eventData.documentId
        let ready = self.taskPropertyQueue.sync { () -> [NotificationConfig] in
            self.documentDownloads.documentReplicated(conversationId: conversationId, documentId: documentId)
            let isThisDocument = { (pending: PendingDocumentNotification) in
                pending.conversationId == conversationId && pending.documentId == documentId
            }
            let configs = self.documentNotifications.filter(isThisDocument).map { $0.config }
            self.documentNotifications.removeAll(where: isThisDocument)
            self.itemsToPresent += configs.count
            return configs
        }
        for config in ready {
            self.configureAndPresentNotification(config: config, type: LocalNotificationType.message)
        }
        self.verifyTasksStatus()
    }
}
