/*
 *  Copyright (C) 2022 - 2025 Savoir-faire Linux Inc.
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

// step 1 -- Create a shape view which can give shape
struct CornerRadiusShape: Shape {
    var radius = CGFloat.infinity
    var corners = UIRectCorner.allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
    }
}

// step 2 - embed shape in viewModifier to help use with ease
struct CornerRadiusStyle: ViewModifier {
    var radius: CGFloat
    var corners: UIRectCorner

    func body(content: Content) -> some View {
        content
            .clipShape(CornerRadiusShape(radius: radius, corners: corners))
    }
}

// step 3 - crate a polymorphic view with same name as swiftUI's cornerRadius
extension View {
    func cornerRadius(radius: CGFloat, corners: UIRectCorner) -> some View {
        ModifiedContent(content: self, modifier: CornerRadiusStyle(radius: radius, corners: corners))
    }
}

extension View {
    /// Applies the given transform if the given condition evaluates to `true`.
    /// - Parameters:
    ///   - condition: The condition to evaluate.
    ///   - transform: The transform to apply to the source `View`.
    /// - Returns: Either the original `View` or the modified `View` if the condition is `true`.
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

struct MessageRowView: View {
    let messageModel: MessageContainerModel
    var onLongPress: MessageMenuPresenter
    @ObservedObject var model: MessageRowVM
    @Environment(\.avatarProviderFactory)
    var avatarFactory: AvatarProviderFactory?
    @Environment(\.messageListWidth)
    private var messageListWidth
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let daySeparatorText = model.daySeparatorText {
                daySeparator(daySeparatorText)
            }
            Group {
                if model.centeredMessage {
                    centeredEvent()
                } else {
                    bubbleRow()
                }
            }
            .padding(.top, model.topSpace)
            ReadReceiptsView(model: model)
            ThreadDividerView(model: model)
        }
        .padding(.bottom, model.bottomSpace)
        .padding(.horizontal, Layout.rowHorizontalPadding)
    }

    private func bubbleRow() -> some View {
        HStack(alignment: .messageBubbleBottom, spacing: 0) {
            if model.incoming && model.reservesAvatarSlot {
                avatarSlot()
                    .padding(.horizontal, Layout.avatarHorizontalPadding)
            }
            MessageStackView(messageModel: messageModel, model: messageModel.stackViewModel, onLongPress: onLongPress)
                .environment(\.messageReactionsMaxWidth, reactionsMaxWidth)
            if !model.incoming {
                SentStatusView(model: model)
                    .padding(.leading, Layout.sentStatusSpacing)
            }
        }
        .padding(.leading, bubbleRowLeadingInset)
        .padding(.trailing, model.incoming ? Layout.oppositeSideInset : 0)
    }

    private var bubbleRowLeadingInset: CGFloat {
        if !model.incoming {
            return Layout.oppositeSideInset
        }
        return model.reservesAvatarSlot ? 0 : Layout.oneToOneLeadingSpace
    }

    private var reactionsMaxWidth: CGFloat {
        guard messageListWidth > 0 else { return 0 }
        let anchoredSideInset: CGFloat
        if !model.incoming {
            anchoredSideInset = Layout.sentStatusSpacing + SentStatusView.size
        } else if model.reservesAvatarSlot {
            anchoredSideInset = Constants.AvatarSize.conversation30.rawValue + 2 * Layout.avatarHorizontalPadding
        } else {
            anchoredSideInset = Layout.oneToOneLeadingSpace
        }
        return max(1, messageListWidth - 2 * Layout.rowHorizontalPadding - anchoredSideInset)
    }

    @ViewBuilder
    private func avatarSlot() -> some View {
        let size = Constants.AvatarSize.conversation30
        if model.shouldDisplayAavatar, let factory = avatarFactory {
            let jamiId = messageModel.message.uri.isEmpty ? messageModel.message.authorId : messageModel.message.uri
            AvatarSwiftUIView(source: factory.provider(for: jamiId, size: size))
        } else {
            Color.clear
                .frame(width: size.rawValue, height: size.rawValue)
        }
    }

    private func centeredEvent() -> some View {
        VStack(spacing: Layout.eventTimeSpacing) {
            // The rows drawn across the conversation rather than as a
            // bubble. Which one it is follows from the message; that it is
            // one of them at all is the flag's to say.
            Group {
                if let collabDoc = messageModel.collabDocViewModel {
                    HStack(spacing: 0) {
                        Spacer(minLength: Layout.centeredMessageMargin)
                        CollabDocMessageView(model: collabDoc, content: messageModel.messageContent)
                            .layoutPriority(1)
                        Spacer(minLength: Layout.centeredMessageMargin)
                    }
                } else {
                    ContactMessageView(model: messageModel.contactViewModel)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            if let eventGroupTimeText = model.eventGroupTimeText {
                MessageTimeView(text: eventGroupTimeText,
                                color: Color(UIColor.tertiaryLabel),
                                accessibilityText: model.eventGroupAccessibilityText)
            }
        }
    }

    private func daySeparator(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundColor(.conversationSecondaryText)
            .padding(.horizontal, Layout.daySeparatorHorizontalPadding)
            .padding(.vertical, Layout.daySeparatorVerticalPadding)
            .conversationContentMaterial(tint: messageModel.messageContent.receivedBubbleColor, in: Capsule())
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, Layout.daySeparatorOuterPadding)
            .accessibilityAddTraits(.isHeader)
    }

    private enum Layout {
        static let oneToOneLeadingSpace: CGFloat = 12
        static let avatarHorizontalPadding: CGFloat = 10
        static let oppositeSideInset: CGFloat = 50
        static let sentStatusSpacing: CGFloat = 2
        static let rowHorizontalPadding: CGFloat = 5
        static let centeredMessageMargin: CGFloat = 30
        static let daySeparatorHorizontalPadding: CGFloat = 10
        static let daySeparatorVerticalPadding: CGFloat = 4
        static let daySeparatorOuterPadding: CGFloat = 14
        static let eventTimeSpacing: CGFloat = 6
    }
}

/// Whether a sent message is still being sent or was delivered.
struct SentStatusView: View {
    @ObservedObject var model: MessageRowVM

    static let size: CGFloat = 13

    var body: some View {
        if model.showReciveIndicator {
            Image("messageSentIndicator")
                .resizable()
                .frame(width: Self.size, height: Self.size)
                .accessibilityLabel(L10n.Accessibility.messageSentDate)
        } else if model.showSentIndicator {
            Circle()
                .strokeBorder(Color.gray, lineWidth: 1)
                .frame(width: 12, height: 12)
                .accessibilityElement()
                .accessibilityLabel(L10n.ShareExtension.sending)
        } else {
            Color.clear
                .frame(width: Self.size, height: Self.size)
        }
    }
}

/// The avatars of the members who have read up to this message.
struct ReadReceiptsView: View {
    @ObservedObject var model: MessageRowVM
    /// Readers beyond the limit are shown as a count.
    var limit = Int.max
    @Environment(\.avatarProviderFactory)
    private var avatarFactory: AvatarProviderFactory?

    private let topSpacing: CGFloat = 4
    private let hiddenCountSpacing: CGFloat = 6

    var body: some View {
        if let readIds = model.readIds, !readIds.isEmpty {
            let shownIds = readIds.prefix(limit)
            HStack(alignment: .top, spacing: -3) {
                Spacer()
                ForEach(shownIds.indices, id: \.self) { index in
                    if let factory = avatarFactory {
                        AvatarSwiftUIView(source: factory.provider(for: shownIds[index],
                                                                   size: Constants.AvatarSize.conversation20))
                            .overlay(Circle().stroke(lineWidth: 2).blendMode(.destinationOut))
                            .zIndex(Double(shownIds.count - index))
                    }
                }
                if readIds.count > shownIds.count {
                    Text(verbatim: "+\(readIds.count - shownIds.count)")
                        .font(.caption)
                        .foregroundColor(.conversationSecondaryText)
                        .padding(.leading, hiddenCountSpacing)
                }
            }
            .compositingGroup()
            .offset(x: 1)
            .padding(.top, topSpacing)
            .accessibilityHidden(true)
        }
    }
}

/// Where a thread's replies start under its root: a hairline led by the count,
/// plain so it does not read as a date.
struct ThreadDividerView: View {
    @ObservedObject var model: MessageRowVM
    @Environment(\.displayScale)
    private var displayScale

    private let leadingSpace: CGFloat = 12
    private let spacing: CGFloat = 8
    private let verticalPadding: CGFloat = 10

    var body: some View {
        if let text = model.threadDividerText {
            HStack(spacing: spacing) {
                Text(text)
                    .font(.footnote)
                    .foregroundColor(.conversationSecondaryText)
                    .fixedSize()
                Rectangle()
                    .fill(Color(UIColor.separator))
                    .frame(height: 1 / max(displayScale, 1))
            }
            .padding(.leading, leadingSpace)
            .padding(.vertical, verticalPadding)
            .accessibilityAddTraits(.isHeader)
        }
    }
}
