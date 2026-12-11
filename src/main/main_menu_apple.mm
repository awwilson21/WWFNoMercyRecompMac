// Native macOS menu bar for the SDL app. SDL does not create one, so a
// bundled launch showed only the system Apple menu and no app menus.
// Called from create_gfx() after SDL_Init; installs on the main thread.
// The menus are retained by NSApp for the process lifetime.
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>
#include <SDL.h>
#include <cstdio>

// Quit must go through SDL_QUIT (the window-close path): input_events turns
// it into the quit prompt -> ultramodern::quit() -> clean shutdown, which
// parks the game threads and flushes the save buffer to disk. Plain
// [NSApp terminate:] can exit the process first and lose the last writes.
static void wcw_post_quit_event() {
    SDL_Event event;
    SDL_zero(event);
    event.type = SDL_QUIT;
    SDL_PushEvent(&event);
    fprintf(stderr, "[wcw] quit requested (menu/Dock): posting SDL_QUIT so saves flush on clean shutdown\n");
}

extern "C" void wcw_return_to_launcher();
extern "C" void wcw_open_settings();

@interface WCWMenuHandler : NSObject
- (void)quitApp:(id)sender;
- (void)returnToLauncher:(id)sender;
- (void)openSettings:(id)sender;
- (void)handleQuitAppleEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)reply;
@end

@implementation WCWMenuHandler
- (void)quitApp:(id)sender {
    (void)sender;
    wcw_post_quit_event();
}

- (void)returnToLauncher:(id)sender {
    (void)sender;
    wcw_return_to_launcher();
}

- (void)openSettings:(id)sender {
    (void)sender;
    wcw_open_settings();
}

// Dock Quit and AppleScript "tell application to quit" arrive as an
// kAEQuitApplication AppleEvent, which this SDL build does not handle by
// default (sender sees -1708). Answer it with the same SDL_QUIT post.
- (void)handleQuitAppleEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)reply {
    (void)event;
    (void)reply;
    wcw_post_quit_event();
}
@end

static WCWMenuHandler *wcwMenuHandler = nil;

static NSInteger wcw_applicationShouldTerminate(id self, SEL _cmd, id sender) {
    (void)self;
    (void)_cmd;
    (void)sender;
    wcw_post_quit_event();
    return NSTerminateCancel;
}

extern "C" void wcw_setup_apple_menu() {
    // create_gfx (our caller, after SDL_Init) may run off the main thread;
    // AppKit only honors setMainMenu: on the main thread, so dispatch there.
    void (^install)(void) = ^{
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        NSString *appName = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleName"];
        if (appName == nil) appName = @"WWE";

        NSMenu *mainMenu = [[NSMenu alloc] init];

        // App menu
        NSMenuItem *appMenuItem = [[NSMenuItem alloc] initWithTitle:appName action:nil keyEquivalent:@""];
        NSMenu *appMenu = [[NSMenu alloc] initWithTitle:appName];
        appMenuItem.submenu = appMenu;
        [mainMenu addItem:appMenuItem];

        [appMenu addItemWithTitle:[NSString stringWithFormat:@"About %@", appName]
                           action:@selector(orderFrontStandardAboutPanel:)
                    keyEquivalent:@""];
        [appMenu addItem:[NSMenuItem separatorItem]];

        NSMenu *servicesMenu = [[NSMenu alloc] initWithTitle:@"Services"];
        NSMenuItem *servicesItem = [[NSMenuItem alloc] initWithTitle:@"Services" action:nil keyEquivalent:@""];
        servicesItem.submenu = servicesMenu;
        [appMenu addItem:servicesItem];
        [app setServicesMenu:servicesMenu];

        [appMenu addItem:[NSMenuItem separatorItem]];
        [appMenu addItemWithTitle:[NSString stringWithFormat:@"Hide %@", appName]
                           action:@selector(hide:)
                    keyEquivalent:@"h"];
        NSMenuItem *hideOthers = [appMenu addItemWithTitle:@"Hide Others"
                                                    action:@selector(hideOtherApplications:)
                                             keyEquivalent:@"h"];
        hideOthers.keyEquivalentModifierMask = NSEventModifierFlagOption | NSEventModifierFlagCommand;
        [appMenu addItemWithTitle:@"Show All"
                           action:@selector(unhideAllApplications:)
                    keyEquivalent:@""];
        [appMenu addItem:[NSMenuItem separatorItem]];
        NSMenuItem *settingsItem = [[NSMenuItem alloc] initWithTitle:@"Settings..."
                                                                action:@selector(openSettings:)
                                                         keyEquivalent:@","];
        settingsItem.target = wcwMenuHandler;
        [appMenu addItem:settingsItem];
        NSMenuItem *launcherItem = [[NSMenuItem alloc] initWithTitle:@"Return to Launcher"
                                                                action:@selector(returnToLauncher:)
                                                         keyEquivalent:@""];
        launcherItem.target = wcwMenuHandler;
        [appMenu addItem:launcherItem];
        [appMenu addItem:[NSMenuItem separatorItem]];
        wcwMenuHandler = [[WCWMenuHandler alloc] init];
        NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"Quit %@", appName]
                                                          action:@selector(quitApp:)
                                                   keyEquivalent:@"q"];
        quitItem.target = wcwMenuHandler;
        [appMenu addItem:quitItem];

        // Edit menu (standard first-responder selectors)
        NSMenuItem *editMenuItem = [[NSMenuItem alloc] initWithTitle:@"Edit" action:nil keyEquivalent:@""];
        NSMenu *editMenu = [[NSMenu alloc] initWithTitle:@"Edit"];
        editMenuItem.submenu = editMenu;
        [mainMenu addItem:editMenuItem];

        [editMenu addItemWithTitle:@"Undo" action:@selector(undo:) keyEquivalent:@"z"];
        NSMenuItem *redoItem = [editMenu addItemWithTitle:@"Redo" action:@selector(redo:) keyEquivalent:@"z"];
        redoItem.keyEquivalentModifierMask = NSEventModifierFlagShift | NSEventModifierFlagCommand;
        [editMenu addItem:[NSMenuItem separatorItem]];
        [editMenu addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
        [editMenu addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
        [editMenu addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
        [editMenu addItemWithTitle:@"Delete" action:@selector(delete:) keyEquivalent:@""];
        [editMenu addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"];

        // Window menu
        NSMenuItem *windowMenuItem = [[NSMenuItem alloc] initWithTitle:@"Window" action:nil keyEquivalent:@""];
        NSMenu *windowMenu = [[NSMenu alloc] initWithTitle:@"Window"];
        windowMenuItem.submenu = windowMenu;
        [mainMenu addItem:windowMenuItem];

        [windowMenu addItemWithTitle:@"Minimize" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
        [windowMenu addItemWithTitle:@"Zoom" action:@selector(performZoom:) keyEquivalent:@""];
        [windowMenu addItem:[NSMenuItem separatorItem]];
        [windowMenu addItemWithTitle:@"Bring All to Front" action:@selector(arrangeInFront:) keyEquivalent:@""];
        [app setWindowsMenu:windowMenu];

        [app setMainMenu:mainMenu];
        fprintf(stderr, "[wcw] apple menu installed (%ld top-level items)\n", (long)[mainMenu numberOfItems]);

        // Dock Quit / AppleScript quit funnel through
        // applicationShouldTerminate: on SDL's app delegate. Replace it so
        // they post SDL_QUIT (clean, save-flushing shutdown) and cancel the
        // immediate termination; the SDL loop then runs the normal quit flow.
        id appDelegate = [app delegate];
        if (appDelegate != nil) {
            Class delegateClass = object_getClass(appDelegate);
            SEL terminateSel = @selector(applicationShouldTerminate:);
            IMP terminateImp = (IMP)wcw_applicationShouldTerminate;
            if (class_getInstanceMethod(delegateClass, terminateSel) != nullptr) {
                class_replaceMethod(delegateClass, terminateSel, terminateImp, "l@:@");
            } else {
                class_addMethod(delegateClass, terminateSel, terminateImp, "l@:@");
            }
            fprintf(stderr, "[wcw] applicationShouldTerminate: -> SDL_QUIT (saves flush on clean shutdown)\n");
        }

        [[NSAppleEventManager sharedAppleEventManager] setEventHandler:wcwMenuHandler
                                                           andSelector:@selector(handleQuitAppleEvent:withReplyEvent:)
                                                          forEventClass:kCoreEventClass
                                                           andEventID:kAEQuitApplication];
        fprintf(stderr, "[wcw] quit AppleEvent handler installed (Dock/AppleScript quit -> SDL_QUIT)\n");
    }
    };
    if ([NSThread isMainThread]) {
        install();
    } else {
        // Async, not sync: during startup the main thread may be blocked in
        // init waiting on this thread, so syncing to its queue could deadlock.
        dispatch_async(dispatch_get_main_queue(), install);
    }
}
