// Minimal macOS URL-event shim for OrcaBridge.
//
// The Blood executable is placed directly in OrcaBridge.app/Contents/MacOS and registered as
// the handler for bambustudio:// and bambustudioopen://. LaunchServices starts it and delivers
// the clicked link as a kAEGetURL Apple Event. This file initializes NSApplication, hands the
// URL to the exported Blood callback, and exits shortly after the last URL is handled.

#import <Cocoa/Cocoa.h>
#import <CoreServices/CoreServices.h>
#include <stddef.h>

extern void orca_bridge_on_url(const unsigned char *ptr, size_t len);

@interface OrcaBridgeDelegate : NSObject <NSApplicationDelegate>
@property(nonatomic, copy) NSString *lastURL;
@property(nonatomic) NSTimeInterval lastTime;
@end

@implementation OrcaBridgeDelegate

- (void)scheduleQuitAfter:(NSTimeInterval)delay {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(quitNow) object:nil];
    [self performSelector:@selector(quitNow) withObject:nil afterDelay:delay];
}

- (void)quitNow {
    [NSApp terminate:nil];
}

- (void)deliver:(NSString *)urlString {
    if (urlString.length == 0) return;
    // AppKit can route one kAEGetURL event through both the delegate and the legacy Apple Event
    // handler. Deliver a URL that arrives through both paths only once.
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (self.lastURL && [self.lastURL isEqualToString:urlString] && now - self.lastTime < 0.25) {
        return;
    }
    self.lastURL = urlString;
    self.lastTime = now;
    NSData *utf8 = [urlString dataUsingEncoding:NSUTF8StringEncoding];
    if (utf8.length == 0) return;
    orca_bridge_on_url((const unsigned char *)utf8.bytes, (size_t)utf8.length);
}

- (void)handleGetURL:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)replyEvent {
    (void)replyEvent;
    NSString *urlString = [[event paramDescriptorForKeyword:keyDirectObject] stringValue];
    [self deliver:urlString];
    [self scheduleQuitAfter:0.8];
}

- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)urls {
    (void)application;
    for (NSURL *url in urls) {
        [self deliver:url.absoluteString];
    }
    [self scheduleQuitAfter:0.8];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    // A normal double-click (or a LaunchServices race where the URL event arrives late) must
    // not leave a headless process behind. A delivered URL reschedules this to 0.8 seconds.
    [self scheduleQuitAfter:2.5];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    (void)sender;
    return NO;
}

@end

static OrcaBridgeDelegate *g_delegate = nil;

int orca_bridge_run_app(void) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyProhibited];
        g_delegate = [[OrcaBridgeDelegate alloc] init];
        [app setDelegate:g_delegate];
        [[NSAppleEventManager sharedAppleEventManager]
            setEventHandler:g_delegate
                andSelector:@selector(handleGetURL:withReplyEvent:)
              forEventClass:kInternetEventClass
                 andEventID:kAEGetURL];
        [app run];
    }
    return 0;
}

// Ask LaunchServices to route both Bambu Studio URL schemes to this bundle. Returns 0 when both
// calls succeed. The installer calls this after registering the app; ignoring a non-zero result is
// harmless because the app still claims the schemes in its Info.plist.
int orca_bridge_claim(const unsigned char *ptr, size_t len) {
    @autoreleasepool {
        NSString *identifier = [[NSString alloc] initWithBytes:ptr length:len encoding:NSUTF8StringEncoding];
        if (identifier.length == 0) return 1;
        CFStringRef bundleID = (__bridge CFStringRef)identifier;
        OSStatus first = LSSetDefaultHandlerForURLScheme(CFSTR("bambustudio"), bundleID);
        OSStatus second = LSSetDefaultHandlerForURLScheme(CFSTR("bambustudioopen"), bundleID);
        return (first == noErr && second == noErr) ? 0 : 1;
    }
}

void orca_bridge_alert(const unsigned char *ptr, size_t len) {
    @autoreleasepool {
        NSString *message = [[NSString alloc] initWithBytes:ptr length:len encoding:NSUTF8StringEncoding];
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"OrcaBridge could not open the model";
        alert.informativeText = message.length ? message : @"Unknown error";
        [alert addButtonWithTitle:@"OK"];
        [NSApp activateIgnoringOtherApps:YES];
        [alert runModal];
    }
}
