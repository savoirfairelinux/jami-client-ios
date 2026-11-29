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

#import "AudioAdapter.h"

#import "jami/configurationmanager_interface.h"
#import "jami/callmanager_interface.h"

@implementation AudioAdapter

using namespace libjami;

- (void)setAudioOutputDevice:(NSInteger)index {
    setAudioOutputDevice((int32_t)index);
}

- (void)setCallAudioRoute:(NSString*)output {
    setCallAudioRoute(std::string([output UTF8String]));
}

- (void)setCallAudioSessionManaged:(BOOL)managed {
    setCallAudioSessionManaged(managed);
}

- (void)setCallAudioSessionActive:(BOOL)active {
    setCallAudioSessionActive(active);
}

- (NSArray<NSString*>*)audioOutputDevices {
    NSMutableArray<NSString*>* devices = [NSMutableArray array];
    for (const auto& device : getAudioOutputDeviceList())
        [devices addObject:[NSString stringWithUTF8String:device.c_str()]];
    return devices;
}

- (NSInteger)currentAudioOutputIndex {
    auto indexes = getCurrentAudioDevicesIndex();
    return indexes.empty() ? -1 : std::stoi(indexes[0]);
}

- (void)setAudioInputDevice:(NSInteger)index {
    setAudioInputDevice((int32_t)index);
}

- (void)setAudioRingtoneDevice:(NSInteger)index {
    setAudioRingtoneDevice((int32_t)index);
}

@end
