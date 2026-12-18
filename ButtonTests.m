// Build as a separate executable. Intercept outgoing events so these tests
// cannot start, pause, or skip the user's music.
#import "Spotify.h"
#import <objc/runtime.h>
static OSType seen = 0;
static int reads = 0;
static AE *intercept(AE *event, SEL method, NSAppleEventSendOptions options, NSTimeInterval timeout, NSError **error) {
    if (event.eventClass == 'core') {
        reads++;
        AE *reply = [AE appleEventWithEventClass:'aevt' eventID:'ansr' targetDescriptor:nil returnID:kAutoGenerateReturnID transactionID:kAnyTransactionID];
        [reply setParamDescriptor:[AE descriptorWithEnumCode:'kPSp'] forKeyword:keyDirectObject];
        return reply;
    }
    assert(event.eventClass == 'spfy');
    seen = event.eventID;
    return nil;
}
#define main productionMain
#include "main.m"
#undef main

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        TrackBar *controller = [TrackBar new];
        PlayerRow *testRow = [[PlayerRow alloc] initWithTarget:controller];
        NSButton *cover = (NSButton *)[testRow hitTest:NSMakePoint(595,15)];
        assert(cover == testRow.coverButton && cover.enabled && !cover.continuous);
        assert(cover.action == @selector(showSpotify:) && cover.target == controller);
        assert([testRow hitTest:NSMakePoint(580.5,1)] == cover);
        assert([testRow hitTest:NSMakePoint(609.5,29)] == cover);
        assert([testRow hitTest:NSMakePoint(619,15)] != cover);
        if ([NSProcessInfo.processInfo.arguments containsObject:@"--live-cover"]) {
            NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
            NSRunningApplication *before = workspace.frontmostApplication;
            NSRunningApplication *app = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.spotify.client"].firstObject;
            if (!app || app.active) { puts("Needs Spotify running in the background"); return 2; }
            [controller setValue:@(app.processIdentifier) forKey:@"spotify"];
            [cover performClick:nil];
            NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:4];
            while (limit.timeIntervalSinceNow > 0 && workspace.frontmostApplication.processIdentifier != app.processIdentifier)
                [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
            assert(workspace.frontmostApplication.processIdentifier == app.processIdentifier);
            puts("Passed: simulated cover tap brought the existing Spotify process to the foreground");
            [before activateWithOptions:0];
            return 0;
        }
        Method send = class_getInstanceMethod([AE class], @selector(sendEventWithOptions:timeout:error:));
        method_setImplementation(send, (IMP)intercept);
        [controller setValue:@(getpid()) forKey:@"spotify"];
        dispatch_queue_t queue = dispatch_queue_create("local.vish.TrackBar.tests",DISPATCH_QUEUE_SERIAL);
        [controller setValue:queue forKey:@"player"];
        [cover performClick:nil];
        dispatch_sync(queue, ^{});
        assert(seen == 0);
        OSType expected[] = {'Prev', 'PlPs', 'Next', 'PlPs'};
        CGFloat centers[] = {871,925,978,925};
        for (int i=0;i<4;i++) {
            testRow.info = @{@"playing":@(i==3)};
            assert([testRow.toggle.accessibilityLabel isEqualToString:i==3 ? @"Pause":@"Play"]);
            NSButton *button = (NSButton *)[testRow hitTest:NSMakePoint(centers[i],15)];
            assert([button isKindOfClass:NSButton.class] && button.enabled);
            seen = 0;
            [button performClick:nil];
            dispatch_sync(queue, ^{});
            assert(seen == expected[i]);
        }
        CGFloat keys[] = {37,114,205,282,373,450,526};
        for (NSInteger k=0;k<7;k++) {
            NSButton *button = (NSButton *)[testRow hitTest:NSMakePoint(keys[k],15)];
            assert(button.action == @selector(adjust:) && button.tag == k);
            assert(button.image && button.enabled && button.continuous == (k != Mute));
        }
        assert(stepLevel(0,NO)==0 && stepLevel(1,YES)==1 && stepLevel(.5,YES)==.5625);
        // Burst notifications supersede the command fallback and yield one metadata read.
        for (int n=0;n<10;n++) [controller changed:nil];
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.65]];
        assert(reads == 4);
        assert(![controller valueForKey:@"scheduledRead"]);
        [controller setValue:@0 forKey:@"spotify"];
        [controller changed:nil];
        assert(![controller valueForKey:@"scheduledRead"]);
        puts("Passed: one refresh for ten notifications, no repeating refresh or reads when closed");
        puts("Passed: cover hit area, previous, play, next, pause, seven system targets and level bounds");
    }
    return 0;
}
