#import <ImageIO/ImageIO.h>
#import "Spotify.h"
#import "Strip.h"
#import <ServiceManagement/ServiceManagement.h>

// AppKit exposes the normal bar only to foreground apps. Check that the
// system modal entry points are available before using them.
@interface NSTouchBar (SystemPresentation)
+ (void)presentSystemModalTouchBar:(NSTouchBar *)bar placement:(long long)placement systemTrayItemIdentifier:(NSString *)identifier;
+ (void)dismissSystemModalTouchBar:(NSTouchBar *)bar;
@end

// Decode only the pixels displayed by the 30-point Retina cover.
static NSImage *thumbnail(NSData *data) {
    if (!data.length) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return nil;
    NSDictionary *options = @{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @60,
        (__bridge NSString *)kCGImageSourceShouldCacheImmediately: @YES
    };
    CGImageRef small = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!small) return nil;
    NSImage *image = [[NSImage alloc] initWithCGImage:small size:NSMakeSize(30,30)];
    CGImageRelease(small);
    return image;
}

@interface TrackBar : NSObject <NSApplicationDelegate>
@end
@implementation TrackBar {
    NSCustomTouchBarItem *item;
    PlayerRow *row;
    NSTouchBar *bar;
    NSTimer *restore, *scheduledRead;
    dispatch_queue_t player;
    pid_t spotify;
    BOOL reading, pending, presented, supported, denied;
    NSURLSessionDataTask *download;
    NSString *artwork;
    NSUInteger retries;
    NSTimeInterval retryArt;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    player = dispatch_queue_create("local.vish.TrackBar.spotify",DISPATCH_QUEUE_SERIAL);
    supported = [NSTouchBar respondsToSelector:@selector(presentSystemModalTouchBar:placement:systemTrayItemIdentifier:)] &&
                [NSTouchBar respondsToSelector:@selector(dismissSystemModalTouchBar:)];
    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    for (NSString *name in @[NSWorkspaceDidLaunchApplicationNotification, NSWorkspaceDidTerminateApplicationNotification])
        [workspace addObserver:self selector:@selector(appChanged:) name:name object:nil];
    [workspace addObserver:self selector:@selector(woke:) name:NSWorkspaceDidWakeNotification object:nil];
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(changed:) name:@"com.spotify.client.PlaybackStateChanged" object:nil];
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--enable-login"] &&
        SMAppService.mainAppService.status != SMAppServiceStatusEnabled) {
        NSError *error = nil;
        if (![SMAppService.mainAppService registerAndReturnError:&error])
            NSLog(@"Could not enable Start at Login: %@", error);
    }
    [self sync];
}
- (void)applicationWillTerminate:(NSNotification *)note { [self dismiss]; }
- (void)dismiss {
    if (presented) [NSTouchBar dismissSystemModalTouchBar:bar];
    presented = NO;
}
- (void)present {
    if (spotify && !restore && !presented && supported) {
        [NSTouchBar presentSystemModalTouchBar:bar placement:1 systemTrayItemIdentifier:nil];
        presented = YES;
    }
}
- (void)adjust:(NSButton *)button {
    if (adjustControl(button.tag) || restore) return;
    // Let macOS handle devices without software volume or brightness controls.
    [self dismiss];
    restore = [NSTimer scheduledTimerWithTimeInterval:10 repeats:NO block:^(NSTimer *t) {
        self->restore = nil;
        [self present];
    }];
}
- (void)appChanged:(NSNotification *)n {
    NSRunningApplication *app = n.userInfo[NSWorkspaceApplicationKey];
    if ([app.bundleIdentifier isEqualToString:@"com.spotify.client"]) [self sync];
}
- (void)woke:(NSNotification *)n {
    [self dismiss];
    pid_t before = spotify;
    [self sync];
    if (spotify && before == spotify) {
        [self present];
        [self refresh];
    }
}
- (void)sync {
    pid_t pid = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.spotify.client"].firstObject.processIdentifier;
    if (pid == spotify) return;
    [self dismiss];
    [restore invalidate]; restore = nil;
    [scheduledRead invalidate]; scheduledRead = nil;
    [download cancel]; download = nil; artwork = nil;
    bar = nil; item = nil; row = nil;
    spotify = pid; denied = pending = NO; retries = 0;
    if (!pid || !supported) return;
    row = [[PlayerRow alloc] initWithTarget:self];
    item = [[NSCustomTouchBarItem alloc] initWithIdentifier:@"local.vish.TrackBar.player"];
    item.view = row;
    bar = [NSTouchBar new];
    bar.templateItems = [NSSet setWithObject:item];
    bar.defaultItemIdentifiers = @[item.identifier];
    row.info = @{@"title":@"Spotify", @"artist":@"Connecting…"};
    [self present];
    [self refresh];
}
// No repeating timer. Merge changes during a track transition into one read.
- (void)scheduleRead:(NSTimeInterval)delay {
    if (!spotify) return;
    [scheduledRead invalidate];
    scheduledRead = [NSTimer scheduledTimerWithTimeInterval:delay repeats:NO block:^(NSTimer *t) {
        self->scheduledRead = nil;
        [self refresh];
    }];
}
- (void)changed:(NSNotification *)n {
    if (spotify && !denied) [self scheduleRead:0.08];
}
- (void)refresh {
    if (!spotify) return;
    [scheduledRead invalidate]; scheduledRead = nil;
    if (reading) { pending = YES; return; }
    reading = YES;
    pid_t pid = spotify;
    dispatch_async(player, ^{
        NSDictionary *info = readSpotify(pid);
        dispatch_async(dispatch_get_main_queue(), ^{
            self->reading = NO;
            if (self->spotify == pid) [self update:info];
            if (self->pending) { self->pending = NO; [self refresh]; }
        });
    });
}
- (void)update:(NSDictionary *)info {
    NSInteger err = [info[@"error"] integerValue];
    denied = err == -1743 || err == -1744;
    if (err) {
        if (err == -600) {
            pid_t before = spotify;
            [self sync];
            if (spotify != before) return;
        }
        // A newly launched Spotify process may not be ready for Apple events.
        if (!denied && retries < 4) [self scheduleRead:(1u << retries++)];
        if (denied || !row.info[@"playing"])
            row.info = @{@"title":@"Spotify", @"artist":denied ? @"Needs permission" : @"Connecting…"};
        return;
    }
    retries = 0;
    if (![row.info isEqualToDictionary:info]) row.info = info;
    [self loadImage:info[@"art"]];
}
- (void)loadImage:(NSString *)address {
    if ([artwork isEqualToString:address] && (row.art || download || NSProcessInfo.processInfo.systemUptime < retryArt)) return;
    [download cancel]; download = nil;
    artwork = [address copy];
    row.art = nil;
    NSURL *url = address.length ? [NSURL URLWithString:address] : nil;
    if (![url.scheme.lowercaseString isEqualToString:@"https"]) return;
    retryArt = NSProcessInfo.processInfo.systemUptime + 25;
    download = [NSURLSession.sharedSession dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error.code == NSURLErrorCancelled) return;
        NSImage *image = thumbnail(data);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (![self->artwork isEqualToString:address]) return;
            self->download = nil;
            self->row.art = image;
            [self->row setNeedsDisplayInRect:self->row.coverButton.frame];
        });
    }];
    [download resume];
}
- (void)showSpotify:(id)sender {
    if (!spotify) return;
    NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:spotify];
    if (![app.bundleIdentifier isEqualToString:@"com.spotify.client"] || !app.bundleURL || app.terminated) return;
    // Reopen like a Dock click so Spotify can also restore its window.
    NSWorkspaceOpenConfiguration *config = [NSWorkspaceOpenConfiguration configuration];
    config.activates = YES;
    [NSWorkspace.sharedWorkspace openApplicationAtURL:app.bundleURL configuration:config
        completionHandler:^(NSRunningApplication *opened, NSError *error) {
            if (error) [app activateWithOptions:NSApplicationActivateAllWindows];
        }];
}
- (void)command:(OSType)code {
    pid_t pid = spotify;
    if (!pid) return;
    if (denied) { [self refresh]; return; }
    // A playback notification supersedes this single fallback after a tap.
    [self scheduleRead:0.45];
    dispatch_async(player, ^{
        sendSpotify(pid,code,nil,NULL);
    });
}
- (void)previous:(id)sender { [self command:'Prev']; }
- (void)togglePlayback:(id)sender { [self command:'PlPs']; }
- (void)next:(id)sender { [self command:'Next']; }
@end
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        TrackBar *delegate = [TrackBar new];
        NSApp.delegate = delegate;
        [NSApp run];
    }
    return 0;
}
