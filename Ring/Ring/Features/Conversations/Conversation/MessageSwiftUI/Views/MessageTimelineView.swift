/*
 *  Copyright (C) 2026 Savoir-faire Linux Inc.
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
import UIKit

/// Stops an in-flight scroll, which would otherwise override a programmatic one.
private final class ScrollHalt {
    weak var anchor: UIView?

    func halt() {
        var ancestor = anchor?.superview
        while let view = ancestor, !(view is UIScrollView) {
            ancestor = view.superview
        }
        guard let scrollView = ancestor as? UIScrollView,
              scrollView.isDragging || scrollView.isDecelerating else { return }
        scrollView.panGestureRecognizer.isEnabled = false
        scrollView.panGestureRecognizer.isEnabled = true
        scrollView.setContentOffset(scrollView.contentOffset, animated: false)
    }
}

private struct ScrollHaltAnchor: UIViewRepresentable {
    let halt: ScrollHalt

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        halt.anchor = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

struct ScrolledToBottomPreferenceKey: PreferenceKey {
    static var defaultValue: Bool?

    static func reduce(value: inout Bool?, nextValue: () -> Bool?) {
        value = value ?? nextValue()
    }
}

/// The messages of a MessageTimelineVM, newest at the bottom. `header` is
/// drawn below the newest message.
struct MessageTimelineView<Header: View>: View {
    @ObservedObject var timeline: MessageTimelineVM
    private let onLongPress: MessageMenuPresenter
    private let header: () -> Header
    private let scrollReserved = ScreenDimensionsManager.shared.adaptiveHeight * 1.5
    @SwiftUI.State private var scrollHalt = ScrollHalt()

    init(timeline: MessageTimelineVM,
         onLongPress: @escaping MessageMenuPresenter,
         @ViewBuilder header: @escaping () -> Header) {
        self.timeline = timeline
        self.onLongPress = onLongPress
        self.header = header
    }

    @ViewBuilder
    private func messageView(for message: MessageContainerModel) -> some View {
        switch timeline.presentation(for: message.id) {
        case .feedPost:
            FeedPostView(container: message, onLongPress: onLongPress)
                .padding(.horizontal, FeedPostView.Layout.listInset)
                .padding(.vertical, FeedPostView.Layout.cardSpacing / 2)
        case .feedComment(let postId):
            FeedCommentView(container: message, postId: postId, onLongPress: onLongPress)
                .padding(.vertical, FeedPostView.Layout.cardSpacing / 2)
        case .bubble:
            MessageRowView(messageModel: message, onLongPress: onLongPress, model: message.messageRow)
        }
    }

    var body: some View {
        ScrollViewReader { scrollView in
            ScrollView(showsIndicators: false) {
                // A Bool, so the preference only changes when crossing the threshold, not on every scrolled frame.
                GeometryReader { proxy in
                    let offset = proxy.frame(in: .named("scroll")).minY
                    Color.clear.preference(key: ScrolledToBottomPreferenceKey.self, value: offset < scrollReserved)
                }
                // The start of the content, so scrolling back lands where the conversation opened.
                .id("lastMessage")
                .background(ScrollHaltAnchor(halt: scrollHalt))
                LazyVStack(spacing: 0) {
                    header()
                    // messages
                    ForEach(timeline.listedMessages) { message in
                        messageView(for: message)
                            .id(message.id)
                            // lazy loading
                            .onAppear(perform: {
                                if message == self.timeline.listedMessages.last {
                                    DispatchQueue.global(qos: .background).async {
                                        self.timeline.loadMore()
                                    }
                                }
                            })
                    }
                    .flipped()
                }
                .listRowBackground(Color.clear)
                .onReceive(timeline.$scrollToId, perform: { (scrollToId) in
                    guard scrollToId != nil else { return }
                    scrollHalt.halt()
                    scrollView.scrollTo("lastMessage", anchor: .top)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        timeline.scrollToId = nil
                    }
                })
                .onReceive(timeline.$scrollToReplyTarget, perform: { (scrollToReplyTarget) in
                    guard scrollToReplyTarget != nil else { return }
                    scrollView.scrollTo(scrollToReplyTarget)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        timeline.scrolledToTargetReply()
                    }
                })
            }
            .onPreferenceChange(ScrolledToBottomPreferenceKey.self) { value in
                DispatchQueue.main.async {
                    let atTheBottom = value ?? true
                    if atTheBottom != timeline.atTheBottom {
                        withAnimation {
                            timeline.atTheBottom = atTheBottom
                        }
                    }
                }
            }
        }
        .flipped()
    }
}
