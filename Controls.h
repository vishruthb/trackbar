#import <Cocoa/Cocoa.h>
#import <AudioToolbox/AudioToolbox.h>
#import <dlfcn.h>

typedef NS_ENUM(NSInteger, ControlKey) {
    ScreenDown, ScreenUp, KeysDown, KeysUp, Mute, VolumeDown, VolumeUp
};

@protocol KeyLights
- (NSArray<NSNumber *> *)copyKeyboardBacklightIDs;
- (float)brightnessForKeyboard:(uint64_t)keyboard;
- (BOOL)setBrightness:(float)level forKeyboard:(uint64_t)keyboard;
@end

static float stepLevel(float value, BOOL increase) {
    return fmaxf(0,fminf(1,value+(increase ? 1 : -1)/16.f));
}
static BOOL screenStep(BOOL up) {
    static void *ds;
    static int (*get)(CGDirectDisplayID,float *);
    static int (*set)(CGDirectDisplayID,float);
    static dispatch_once_t once;
    dispatch_once(&once,^{
        ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",RTLD_LAZY);
        if (ds) {
            get = dlsym(ds,"DisplayServicesGetBrightness");
            set = dlsym(ds,"DisplayServicesSetBrightness");
        }
    });
    CGDirectDisplayID ids[16]; uint32_t count = 0;
    if (!get || !set || CGGetOnlineDisplayList(16,ids,&count)) return NO;
    for (uint32_t i=0;i<count;i++) {
        float value;
        if (CGDisplayIsBuiltin(ids[i]) && get(ids[i],&value)==0)
            return set(ids[i],stepLevel(value,up))==0;
    }
    return NO;
}
static BOOL keyStep(BOOL up) {
    static id<KeyLights> client;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness",RTLD_LAZY);
        id object = [NSClassFromString(@"KeyboardBrightnessClient") new];
        if ([object respondsToSelector:@selector(copyKeyboardBacklightIDs)] &&
            [object respondsToSelector:@selector(brightnessForKeyboard:)] &&
            [object respondsToSelector:@selector(setBrightness:forKeyboard:)]) client = object;
    });
    NSNumber *key = [client copyKeyboardBacklightIDs].firstObject;
    if (!key) return NO;
    float level = [client brightnessForKeyboard:key.unsignedLongLongValue];
    return level >= 0 && [client setBrightness:stepLevel(level,up) forKeyboard:key.unsignedLongLongValue];
}
static BOOL audioStep(ControlKey key) {
    AudioDeviceID output;
    AudioObjectPropertyAddress device = {kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    UInt32 size = sizeof(output);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject,&device,0,NULL,&size,&output)) return NO;
    AudioObjectPropertyAddress mute = {kAudioDevicePropertyMute,kAudioDevicePropertyScopeOutput,kAudioObjectPropertyElementMain};
    UInt32 muted = 0;
    size = sizeof(muted);
    BOOL hasMute = AudioObjectGetPropertyData(output,&mute,0,NULL,&size,&muted)==0;
    if (key == Mute) {
        muted = !muted;
        return hasMute && AudioObjectSetPropertyData(output,&mute,0,NULL,sizeof(muted),&muted)==0;
    }
    AudioObjectPropertyAddress volume = {kAudioHardwareServiceDeviceProperty_VirtualMainVolume,kAudioDevicePropertyScopeOutput,kAudioObjectPropertyElementMain};
    Float32 value;
    size = sizeof(value);
    if (AudioObjectGetPropertyData(output,&volume,0,NULL,&size,&value)) return NO;
    value = stepLevel(value,key==VolumeUp);
    if (AudioObjectSetPropertyData(output,&volume,0,NULL,sizeof(value),&value)) return NO;
    if (hasMute && muted && key==VolumeUp) {
        muted = 0;
        return AudioObjectSetPropertyData(output,&mute,0,NULL,sizeof(muted),&muted)==0;
    }
    return YES;
}
static BOOL adjustControl(ControlKey key) {
    switch (key) {
        case ScreenDown: case ScreenUp: return screenStep(key==ScreenUp);
        case KeysDown: case KeysUp: return keyStep(key==KeysUp);
        case Mute: case VolumeDown: case VolumeUp: return audioStep(key);
    }
    return NO;
}
