/*
 *  Copyright (C) 2018-2019 Savoir-faire Linux Inc.
 *
 *  Author: Andreas Traczyk <andreas.traczyk@savoirfairelinux.com>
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

#import <Foundation/Foundation.h>
#import <AVFoundation/AVCaptureOutput.h>
#import <AVFoundation/AVFoundation.h>

@protocol VideoAdapterDelegate;
@protocol DecodingAdapterDelegate;

@interface VideoAdapter : NSObject

@property (class, nonatomic, weak) id <VideoAdapterDelegate> videoDelegate;
@property (class, nonatomic, weak) id <DecodingAdapterDelegate> decodingDelegate;

- (void)addVideoDeviceWithName:(NSString*)deviceName withDevInfos:(NSArray<NSDictionary*>*)deviceInfos;
- (NSDictionary<NSString*, NSString*>*)getSettingsForDevice:(NSString*)deviceName;
- (void)applySettings:(NSDictionary<NSString*, NSString*>*)settings forDevice:(NSString*)deviceName;
- (void)setDefaultDevice:(NSString*)deviceName;
- (NSString*)getDefaultDevice;
- (void)registerSinkTargetWithSinkId:sinkId
                           withWidth:(NSInteger)w
                          withHeight:(NSInteger)h
                         hasListeners:(BOOL)hasListeners;
- (void)removeSinkTargetWithSinkId:(NSString*)sinkId;
- (void)writeOutgoingFrameWithBuffer:(CVImageBufferRef)image
                               angle:(int)angle
                        videoInputId:(NSString*)videoInputId;
- (void)setDecodingAccelerated:(BOOL)state;
- (BOOL)getDecodingAccelerated;
- (void)setEncodingAccelerated:(BOOL)state;
- (BOOL)getEncodingAccelerated;
- (void)stopAudioDevice;
- (NSString*)startLocalRecording:(NSString*)videoInputId path:(NSString*)path;
- (void)stopLocalRecording:(NSString*) path;
- (void)openVideoInput:(NSString*)path;
- (void)closeVideoInput:(NSString*)path;
- (NSString*)createMediaPlayer:(NSString*)path;
- (bool)pausePlayer:(NSString*)playerId pause:(BOOL)pause;
- (bool)closePlayer:(NSString*)playerId;
- (bool)mutePlayerAudio:(NSString*)playerId mute:(BOOL)mute;
- (bool)playerSeekToTime:(int)time playerId:(NSString*)playerId;
- (int64_t)getPlayerPosition:(NSString*)playerId;
-(CGSize)getRenderSize:(NSString* )sinkId;
- (void)setHasListeners:(BOOL)hasListeners forSinkId:(NSString*)sinkId;

@end
