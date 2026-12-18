#import <Cocoa/Cocoa.h>

// These codes are defined in Spotify.app/Contents/Resources/Spotify.sdef.
// Address the running PID so a request racing with Quit never relaunches Spotify.
typedef NSAppleEventDescriptor AE;
static AE *property(OSType code, AE *parent) {
    AE *spec = [AE recordDescriptor];
    [spec setDescriptor:[AE descriptorWithTypeCode:typeProperty] forKeyword:keyAEDesiredClass];
    [spec setDescriptor:[AE descriptorWithEnumCode:formPropertyID] forKeyword:keyAEKeyForm];
    [spec setDescriptor:[AE descriptorWithTypeCode:code] forKeyword:keyAEKeyData];
    [spec setDescriptor:parent ?: [AE nullDescriptor] forKeyword:keyAEContainer];
    return [spec coerceToDescriptorType:typeObjectSpecifier];
}

static AE *sendSpotify(pid_t pid, OSType command, AE *query, NSInteger *errorCode) {
    AE *event = [AE appleEventWithEventClass:query ? 'core' : 'spfy'
                        eventID:query ? 'getd' : command
                        targetDescriptor:[AE descriptorWithProcessIdentifier:pid]
                        returnID:kAutoGenerateReturnID transactionID:kAnyTransactionID];
    if (query) [event setParamDescriptor:query forKeyword:keyDirectObject];
    NSError *error = nil;
    AE *reply = [event sendEventWithOptions:NSAppleEventSendDefaultOptions timeout:1.5 error:&error];
    if (errorCode) *errorCode = error ? error.code : [reply paramDescriptorForKeyword:keyErrorNumber].int32Value;
    return [reply paramDescriptorForKeyword:keyDirectObject];
}

static NSDictionary *readSpotify(pid_t pid) {
    NSInteger error = 0;
    AE *state = sendSpotify(pid, 0, property('pPlS',nil), &error);
    if (!state || error) return @{@"error":@(error ?: -1)};
    AE *track = property('pTrk',nil);
    NSString *title = sendSpotify(pid,0,property('pnam',track),NULL).stringValue;
    if (!title.length) return @{@"title":@"Spotify", @"artist":@"Choose a track", @"playing":@NO};
    NSString *artist = sendSpotify(pid,0,property('pArt',track),NULL).stringValue;
    NSString *imageURL = sendSpotify(pid,0,property('aUrl',track),NULL).stringValue;
    return @{@"title":title, @"artist":artist ?: @"", @"art":imageURL ?: @"",
             @"playing":@(state.enumCodeValue == 'kPSP')};
}
