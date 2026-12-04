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

#import "ConversationsAdapter.h"

NS_ASSUME_NONNULL_BEGIN

@interface ObjCMockConversationsAdapter : ConversationsAdapter
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *info;
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *preferences;
@property (nonatomic, copy) NSArray<NSDictionary<NSString *, NSString *> *> *members;
/// Called for each history request, with the message it loads from and, if any, the one it loads until.
@property (nonatomic, copy, nullable) void (^onLoad)(NSString *from, NSString * _Nullable until);
/// The request id each history request returns; 0, as when the daemon does not send it, by default.
@property (nonatomic) uint32_t requestId;
/// Called for each swarm message sent, with its conversation, text and reply target.
@property (nonatomic, copy, nullable) void (^onSendSwarmMessage)(NSString *conversationId, NSString *message, NSString *parentId);
/// Called for each SIP message sent, with its recipient and text.
@property (nonatomic, copy, nullable) void (^onSendMessage)(NSString *to, NSString *text);
/// Called for each feed created, with its profile and audience; returns the new feed's id.
@property (nonatomic, copy, nullable) NSString * (^onStartFeedConversation)(NSDictionary<NSString *, NSString *> *profile, BOOL inviteAllContacts);
@end

NS_ASSUME_NONNULL_END
