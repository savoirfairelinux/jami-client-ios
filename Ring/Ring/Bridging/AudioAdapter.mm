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
#import "Ring-Swift.h"

@implementation AudioAdapter

using namespace libjami;

static id <AudioAdapterDelegate> _delegate;

+ (id <AudioAdapterDelegate>)delegate {
    return _delegate;
}

+ (void)setDelegate:(id <AudioAdapterDelegate>)delegate {
    _delegate = delegate;
}

- (instancetype)init {
    if (self = [super init]) {
        std::map<std::string, std::shared_ptr<CallbackWrapperBase>> handlers;
        handlers.insert(exportable_callback<AudioSignal::DeviceEvent>([] {
            [AudioAdapter.delegate audioDevicesChanged];
        }));
        handlers.insert(exportable_callback<ConfigurationSignal::Error>([](int error) {
            if (error == ConfigurationSignal::Error::CALL_AUDIO_START_FAILED)
                NSLog(@"Call audio could not start after retrying");
        }));
        registerSignalHandlers(handlers);
    }
    return self;
}

- (void)setCallAudioRoute:(NSString*)output {
    setCallAudioRoute(std::string([output UTF8String]));
}

- (void)setCallAudioSessionManaged:(BOOL)managed {
    libjami::setCallAudioSessionManaged(managed);
}

- (void)setCallAudioSessionActive:(BOOL)active {
    libjami::setCallAudioSessionActive(active);
}

- (NSArray<NSString*>*)audioOutputDevices {
    NSMutableArray<NSString*>* devices = [NSMutableArray array];
    for (const auto& device : getAudioOutputDeviceList())
        [devices addObject:[NSString stringWithUTF8String:device.c_str()]];
    return devices;
}

- (NSInteger)currentAudioOutputIndex {
    auto indexes = getCurrentAudioDevicesIndex();
    if (indexes.empty())
        return -1;
    char* end = nullptr;
    long index = std::strtol(indexes[0].c_str(), &end, 10);
    return end != indexes[0].c_str() && *end == '\0' ? index : -1;
}

- (void)setAudioInputDevice:(NSInteger)index {
    setAudioInputDevice((int32_t)index);
}

- (void)setAudioRingtoneDevice:(NSInteger)index {
    setAudioRingtoneDevice((int32_t)index);
}

@end
