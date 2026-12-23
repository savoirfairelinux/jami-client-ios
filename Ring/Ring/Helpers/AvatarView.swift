/*
 *  Copyright (C) 2016-2025 Savoir-faire Linux Inc.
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

import UIKit
import SwiftUI
import RxSwift

class AvatarView: UIView {
    init(profileImageData: Data?,
         username: String,
         isGroup: Bool,
         size: CGFloat = 32.0,
         offset: CGPoint = .zero,
         labelFontSize: CGFloat? = nil) {

        let frame = CGRect(x: 0, y: 0, width: size, height: size)
        super.init(frame: frame)

        if let imageData = profileImageData, !imageData.isEmpty,
           let image = UIImage(data: imageData) {
            let imageView = UIImageView(frame: frame)
            imageView.image = image
            imageView.layer.cornerRadius = size / 2
            imageView.clipsToBounds = true
            imageView.contentMode = .scaleAspectFill
            addSubview(imageView)
        } else {
            let bgColor = avatarBackgroundColor(for: username)
            let centerPoint = CGPoint(x: size / 2, y: size / 2)

            let circle = UIView(frame: CGRect(x: offset.x, y: offset.y, width: size, height: size))
            circle.center = centerPoint
            circle.layer.cornerRadius = size / 2
            circle.backgroundColor = bgColor
            circle.clipsToBounds = true
            addSubview(circle)

            if !username.isSHA1() && !username.isEmpty && !isGroup {
                let label = UILabel(frame: CGRect(x: offset.x, y: offset.y, width: size, height: size))
                label.center = centerPoint
                label.text = username.prefixString().capitalized
                label.font = UIFont.systemFont(ofSize: labelFontSize ?? AvatarMetrics.monogramFontSize(for: size), weight: .semibold)
                label.textColor = .white
                label.textAlignment = .center
                addSubview(label)
            } else {
                let symbolSize = AvatarMetrics.iconSize(for: size)
                let config = UIImage.SymbolConfiguration(pointSize: symbolSize, weight: .semibold)
                let symbolName = isGroup ? "person.2.fill" : "person.fill"
                if let image = UIImage(systemName: symbolName, withConfiguration: config) {
                    let iconView = UIImageView(frame: frame)
                    iconView.image = image
                    iconView.tintColor = .white
                    iconView.contentMode = .center
                    addSubview(iconView)
                }
            }
        }
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
}

class AvatarProvider: ObservableObject {
    @Published var avatar: UIImage?
    @Published private(set) var isAvatarResolved = true
    @Published var profileName: String = ""
    @Published var registeredName: String = ""
    @Published private(set) var isGroup: Bool = false
    @Published private(set) var isFeed: Bool = false
    @Published var jamiId: String = ""
    @Published var displayParticipants: [ParticipantInfo] = []
    @Published var overflowCount: Int = 0
    @Published var hasCustomAvatar: Bool = false
    @Published var groupAvatarSnapshot: UIImage?
    @Published private(set) var expandedAvatar: UIImage?
    @Published private(set) var avatarRevision: Int = 0
    let size: Constants.AvatarSize
    let isLocalParticipant: Bool

    private let supportsExpansion: Bool
    private let profileService: ProfilesService
    private let disposeBag = DisposeBag()
    private var snapshotBag = DisposeBag()
    private var expandedBag = DisposeBag()
    private var avatarDataForExpansion: Data?
    private var expandedAvatarPixels: CGFloat = 0
    private var hasReceivedParticipants = false

    init(profileService: ProfilesService,
         size: Constants.AvatarSize,
         avatar avatarStream: Observable<Data?>,
         displayName nameStream: Observable<String>,
         isGroup: Bool,
         waitForFirstAvatar: Bool = false,
         isLocalParticipant: Bool = false,
         supportsExpansion: Bool = false) {
        self.size = size
        self.profileService = profileService
        self.isLocalParticipant = isLocalParticipant
        self.supportsExpansion = supportsExpansion
        self.isAvatarResolved = !waitForFirstAvatar
        self.subscribeAvatar(observable: avatarStream,
                             resolvesOnFirstEmission: waitForFirstAvatar,
                             clearsWhenRemoved: isGroup)
        self.subscribeProfileName(observable: nameStream.map { Optional($0) })
        self.isGroup = isGroup
    }

    init(profileService: ProfilesService,
         size: Constants.AvatarSize) {
        self.size = size
        self.profileService = profileService
        self.isLocalParticipant = false
        self.supportsExpansion = false
    }

    convenience init(jamiId: String, account: AccountModel, size: Constants.AvatarSize,
                     profileService: ProfilesService, nameService: NameService) {
        self.init(profileService: profileService, size: size)
        self.jamiId = jamiId
        self.subscribeAvatar(observable: ContactsUtils.avatarData(of: jamiId, account: account, profileService: profileService))
        self.subscribeProfileName(observable: ContactsUtils.profileName(of: jamiId, account: account, profileService: profileService)
                                    .map { Optional($0) })
        ContactsUtils.registeredName(of: jamiId, account: account, nameService: nameService)
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] name in
                self?.registeredName = name
            })
            .disposed(by: disposeBag)
    }

    private func subscribeAvatar(observable: Observable<Data?>,
                                 resolvesOnFirstEmission: Bool = false,
                                 clearsWhenRemoved: Bool = false) {
        observable
            .filter { resolvesOnFirstEmission || clearsWhenRemoved || $0 != nil }
            .distinctUntilChanged()
            .observe(on: ConcurrentDispatchQueueScheduler(qos: .userInitiated))
            .map { [weak self] data -> (data: Data?, image: UIImage?) in
                guard let self = self, let data = data else { return (nil, nil) }
                let decodeSize = max(self.size.points * 2, Constants.defaultAvatarSize * 2)
                return (data, self.profileService.getAvatarFor(data, size: decodeSize))
            }
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] decoded in
                guard let self = self else { return }
                self.avatarDataForExpansion = self.supportsExpansion ? decoded.data : nil
                self.releaseExpandedAvatar()
                self.avatar = decoded.image
                self.avatarRevision &+= 1
                if resolvesOnFirstEmission, !self.isAvatarResolved {
                    self.isAvatarResolved = true
                }
            })
            .disposed(by: disposeBag)
    }

    private func subscribeProfileName(observable: Observable<String?>) {
        observable
            .compactMap { $0 }
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] name in
                self?.profileName = name
            })
            .disposed(by: disposeBag)
    }

    var canExpand: Bool { avatar != nil && avatarDataForExpansion != nil }

    func loadExpandedAvatar(maxPixels: CGFloat) {
        guard maxPixels > expandedAvatarPixels,
              let data = avatarDataForExpansion else { return }
        let decodedPixels = avatar.map { max($0.size.width, $0.size.height) } ?? 0
        expandedBag = DisposeBag()
        Observable.just(data)
            .observe(on: ConcurrentDispatchQueueScheduler(qos: .userInitiated))
            .map { data -> UIImage? in
                let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
                guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions),
                      UIImage.pixelSize(imageSource: source) > decodedPixels else { return nil }
                return UIImage.createResizedImage(imageSource: source, size: maxPixels)
            }
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] image in
                guard let self = self else { return }
                self.expandedAvatarPixels = maxPixels
                guard let image = image else { return }
                self.expandedAvatar = image
            })
            .disposed(by: expandedBag)
    }

    func releaseExpandedAvatar() {
        expandedBag = DisposeBag()
        expandedAvatarPixels = 0
        if expandedAvatar != nil {
            expandedAvatar = nil
        }
    }

    private func subscribeFeed(swarmInfo: SwarmInfoProtocol) {
        swarmInfo.type
            .map { $0 == .feed }
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] isFeed in
                self?.isFeed = isFeed
            })
            .disposed(by: disposeBag)
    }

    var usesMemberCollage: Bool {
        return isGroup && !isFeed
    }

    private func subscribeGroupParticipants(swarmInfo: SwarmInfoProtocol) {
        swarmInfo.avatarData.asObservable()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] data in
                self?.hasCustomAvatar = data.map({ !$0.isEmpty }) ?? false
            })
            .disposed(by: disposeBag)

        Observable.combineLatest(
            swarmInfo.participants.asObservable(),
            swarmInfo.participantsAvatars.asObservable()
        )
        .observe(on: MainScheduler.instance)
        .subscribe(onNext: { [weak self] (participants, _) in
            self?.updateDisplay(participants: participants)
        })
        .disposed(by: disposeBag)
    }

    private func updateDisplay(participants: [ParticipantInfo]) {
        let candidates = participants.map { participant in
            GroupAvatarCandidate(
                member: GroupAvatarMember(image: participant.provider.avatar, name: participant.finalName.value),
                role: participant.role
            )
        }
        let selection = GroupAvatarRenderer.selectForDisplay(from: candidates)
        let visible = selection.selectedIndices.map { participants[$0] }

        let visibleIds = visible.map { $0.jamiId }
        let currentIds = displayParticipants.map { $0.jamiId }
        let isFirstUpdate = !hasReceivedParticipants && !participants.isEmpty
        hasReceivedParticipants = hasReceivedParticipants || !participants.isEmpty
        guard visibleIds != currentIds || selection.overflowCount != overflowCount || isFirstUpdate else { return }
        self.displayParticipants = visible
        self.overflowCount = selection.overflowCount
        renderGroupSnapshot()
        subscribeVisibleParticipantsForSnapshot()
    }

    private func subscribeVisibleParticipantsForSnapshot() {
        snapshotBag = DisposeBag()
        let participants = displayParticipants
        guard !participants.isEmpty else { return }

        let observables = participants.map { participant in
            Observable.merge(
                participant.avatarData.asObservable().map { _ in },
                participant.finalName.asObservable().skip(1).map { _ in }
            )
        }

        Observable.merge(observables)
            .debounce(.milliseconds(50), scheduler: MainScheduler.instance)
            .subscribe(onNext: { [weak self] in
                self?.renderGroupSnapshot()
            })
            .disposed(by: snapshotBag)
    }

    func renderGroupSnapshot() {
        dispatchPrecondition(condition: .onQueue(.main))
        let members = displayParticipants.map { participant in
            GroupAvatarMember(image: participant.provider.avatar,
                              name: participant.finalName.value)
        }
        groupAvatarSnapshot = GroupAvatarRenderer.render(
            members: members,
            overflowCount: overflowCount,
            totalSize: size.points
        )
    }

}

// MARK: - Builders for common contexts
extension AvatarProvider {
    static func from(participant: ParticipantInfo, size: Constants.AvatarSize) -> AvatarProvider {
        return AvatarProvider(
            profileService: participant.profileService,
            size: size,
            avatar: participant.avatarData.asObservable(),
            displayName: participant.finalName.asObservable(),
            isGroup: false
        )
    }

    static func from(swarmInfo: SwarmInfoProtocol,
                     profileService: ProfilesService,
                     size: Constants.AvatarSize,
                     supportsExpansion: Bool = false) -> AvatarProvider {
        let isGroup = !swarmInfo.conversation.isCoredialog()
        let provider = AvatarProvider(
            profileService: profileService,
            size: size,
            avatar: swarmInfo.finalAvatarData,
            displayName: swarmInfo.finalTitle.asObservable(),
            isGroup: isGroup,
            supportsExpansion: supportsExpansion
        )
        if isGroup {
            provider.subscribeFeed(swarmInfo: swarmInfo)
            provider.subscribeGroupParticipants(swarmInfo: swarmInfo)
        }
        return provider
    }
}

struct AvatarSwiftUIView: View {
    @ObservedObject var source: AvatarProvider
    @Environment(\.colorScheme)
    var colorScheme
    var sizeOverride: CGFloat?

    private var effectiveSize: CGFloat { sizeOverride ?? source.size.points }

    /// An avatar drawn at the size it was decoded for needs no resampling; drawn at any
    /// other size, nearest-neighbour is visibly ragged.
    private var interpolation: Image.Interpolation {
        effectiveSize == source.size.points ? .none : .medium
    }

    var body: some View {
        if source.usesMemberCollage && !source.hasCustomAvatar, let snapshot = source.groupAvatarSnapshot {
            Image(uiImage: snapshot)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fill)
                .frame(width: effectiveSize, height: effectiveSize)
                .clipShape(Circle())
                .fixedSize()
                .onChange(of: colorScheme) { _ in
                    source.renderGroupSnapshot()
                }
        } else {
            singleAvatarView
        }
    }

    private var singleAvatarView: some View {
        ZStack {
            if let image = source.avatar {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(interpolation)
                    .aspectRatio(contentMode: .fill)
            } else {
                monogramView
            }
        }
        .frame(width: effectiveSize, height: effectiveSize)
        .clipShape(Circle())
        .fixedSize()
    }

    @ViewBuilder private var monogramView: some View {
        let displayText = resolvedDisplayText
        let bgColor = avatarBackgroundColor(for: displayText)
        let borderColor = Color(bgColor.darker(by: 1) ?? bgColor)

        ZStack {
            Color(bgColor)
            Circle()
                .stroke(borderColor, lineWidth: AvatarMetrics.borderWidth)

            if !displayText.isSHA1() && !displayText.isEmpty && !source.usesMemberCollage {
                Text(String(displayText.prefix(1)).uppercased())
                    .font(.system(size: AvatarMetrics.monogramFontSize(for: effectiveSize), weight: .semibold))
                    .foregroundColor(.white)
            } else {
                Image(systemName: source.isGroup ? "person.2.fill" : "person.fill")
                    .font(.system(size: AvatarMetrics.iconSize(for: effectiveSize), weight: .semibold))
                    .foregroundColor(.white)
            }
        }
    }

    private var resolvedDisplayText: String {
        if !source.profileName.isEmpty { return source.profileName }
        if !source.registeredName.isEmpty { return source.registeredName }
        return source.jamiId
    }

}

final class AvatarProviderFactory {
    let accountId: String
    private let accountService: AccountsService
    private let profileService: ProfilesService
    private let nameService: NameService
    private var cache: [String: AvatarProvider] = [:] // key: "<jamiId>|<Int(size)>"

    init(accountId: String, accountService: AccountsService,
         profileService: ProfilesService, nameService: NameService) {
        self.accountId = accountId
        self.accountService = accountService
        self.profileService = profileService
        self.nameService = nameService
    }

    func provider(for jamiId: String, size: Constants.AvatarSize) -> AvatarProvider {
        guard let account = accountService.getAccount(fromAccountId: accountId) else {
            return AvatarProvider(profileService: profileService, size: size)
        }
        let key = "\(jamiId)|\(Int(size.points))"
        if let existing = cache[key] { return existing }
        let provider = AvatarProvider(jamiId: jamiId, account: account, size: size,
                                      profileService: profileService, nameService: nameService)
        cache[key] = provider
        return provider
    }
}

private struct AvatarProviderFactoryKey: EnvironmentKey {
    static let defaultValue: AvatarProviderFactory? = nil
}

extension EnvironmentValues {
    var avatarProviderFactory: AvatarProviderFactory? {
        get { self[AvatarProviderFactoryKey.self] }
        set { self[AvatarProviderFactoryKey.self] = newValue }
    }
}
