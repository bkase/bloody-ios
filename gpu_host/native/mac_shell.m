// The window: AppKit on the main thread, and a list of what happened for the app to pick up.
//
// The app runs on a thread of its own (`play.blood`). Nothing here ever calls it: events, messages of the simulator and
// the display's ticks go into lists behind one lock, and `bloody_gpu_shell_wait` wakes it. So the canvas goes on
// moving while AppKit is busy resizing the window or following a menu.
#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <pthread.h>
#include "mac_gpu.h"

// Kinds of events, as `play.blood` knows them.
enum { MOVED = 1, PRESSED, RELEASED, LEFT, SCROLLED, TURNED, MAGNIFIED, KEY_DOWN, KEY_UP, PASTED, RESIZED, OPENED, LOST, MESSAGE, CLOSING };
// What `bloody_gpu_shell_wait` says.
enum { HAS_EVENTS = 1, HAS_DRAWABLE = 2 };
enum { FRAMES_IN_FLIGHT = 3 };

@interface BloodyEvent : NSObject {
    @public
    uint32_t kind;
    double v[7];
    NSData *bytes;
}
@end
@implementation BloodyEvent
@end

@class BloodyView, BloodySocket;

static struct {
    pthread_mutex_t lock;
    pthread_cond_t news;
    bool awake, stopped;
    int cursor;
} S = { PTHREAD_MUTEX_INITIALIZER, PTHREAD_COND_INITIALIZER, true, false, 0 };
static NSMutableArray<BloodyEvent *> *events;
static NSData *payload;
static id<CAMetalDrawable> ready;
static dispatch_semaphore_t in_flight;
static NSWindow *window;
static BloodyView *view;
static CAMetalDisplayLink *display_link;
static BloodySocket *socket_;
static NSURL *address;

double bloody_gpu_shell_now(void) { return CACurrentMediaTime() * 1000; }

static void tell(uint32_t kind, NSData *bytes, double a, double b, double c, double d, double e, double f) {
    BloodyEvent *n = [BloodyEvent new];
    n->kind = kind;
    double v[7] = { a, b, c, d, e, f, bloody_gpu_shell_now() };
    memcpy(n->v, v, sizeof v);
    n->bytes = bytes;
    pthread_mutex_lock(&S.lock);
    // Of a pointer that moves faster than frames are drawn only the last place counts.
    if (kind == MOVED && events.lastObject && events.lastObject->kind == MOVED) [events removeLastObject];
    [events addObject:n];
    pthread_cond_signal(&S.news);
    pthread_mutex_unlock(&S.lock);
}

// ---- the simulator ----

@interface BloodySocket : NSObject <NSURLSessionWebSocketDelegate> {
    NSURLSession *session;
    NSURLSessionWebSocketTask *task;
    bool over;
}
- (void)open;
- (void)send:(NSData *)bytes;
- (void)close;
@end

@implementation BloodySocket
- (void)open {
    NSURLSessionConfiguration *how = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    // The simulator is on this machine or one we were pointed at: never through a proxy.
    how.connectionProxyDictionary = @{};
    session = [NSURLSession sessionWithConfiguration:how delegate:self delegateQueue:nil];
    task = [session webSocketTaskWithURL:address];
    // The files of pictures and fonts come in one message each; usually more than 1 MB is refused.
    task.maximumMessageSize = 128 * 1024 * 1024;
    [task resume];
}
- (void)listen {
    [task receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *m, NSError *e) {
        if (e || !m) { [self end]; return; }
        NSData *d = m.type == NSURLSessionWebSocketMessageTypeData ? m.data : [m.string dataUsingEncoding:NSUTF8StringEncoding];
        tell(MESSAGE, d, 0, 0, 0, 0, 0, 0);
        [self listen];
    }];
}
// Says once that it is over. The app asks for a new one when it is time.
- (void)end {
    @synchronized(self) {
        if (over) return;
        over = true;
    }
    [session invalidateAndCancel];
    tell(LOST, nil, 0, 0, 0, 0, 0, 0);
}
- (void)close {
    @synchronized(self) { over = true; }
    [session invalidateAndCancel];
}
- (void)send:(NSData *)bytes {
    [task sendMessage:[[NSURLSessionWebSocketMessage alloc] initWithData:bytes] completionHandler:^(NSError *e) { if (e) [self end]; }];
}
- (void)URLSession:(NSURLSession *)s webSocketTask:(NSURLSessionWebSocketTask *)t didOpenWithProtocol:(NSString *)p {
    (void)s; (void)t; (void)p;
    tell(OPENED, nil, 0, 0, 0, 0, 0, 0);
    [self listen];
}
- (void)URLSession:(NSURLSession *)s webSocketTask:(NSURLSessionWebSocketTask *)t didCloseWithCode:(NSURLSessionWebSocketCloseCode)c reason:(NSData *)r {
    (void)s; (void)t; (void)c; (void)r;
    [self end];
}
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)e {
    (void)s; (void)t; (void)e;
    [self end];
}
@end

// ---- the view ----

static double modifiers(NSEvent *e) {
    NSEventModifierFlags f = e.modifierFlags;
    return (f & NSEventModifierFlagShift ? 1 : 0) | (f & NSEventModifierFlagControl ? 2 : 0) | (f & NSEventModifierFlagOption ? 4 : 0) | (f & NSEventModifierFlagCommand ? 8 : 0);
}

static NSCursor *cursor_for(int n) {
    switch (n) {
        case 1: return NSCursor.pointingHandCursor;
        case 2: return NSCursor.openHandCursor;
        case 3: return NSCursor.closedHandCursor;
        case 4: return NSCursor.crosshairCursor;
        case 5: return NSCursor.IBeamCursor;
        default: return NSCursor.arrowCursor;
    }
}

@interface BloodyView : NSView <CAMetalDisplayLinkDelegate, NSWindowDelegate, NSApplicationDelegate>
@end

@implementation BloodyView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { (void)e; return YES; }
- (BOOL)wantsUpdateLayer { return YES; }
- (CALayer *)makeBackingLayer { return [CAMetalLayer layer]; }

- (void)fit {
    CAMetalLayer *layer = (CAMetalLayer *)self.layer;
    double density = self.window ? self.window.backingScaleFactor : 2;
    NSSize s = self.bounds.size;
    if (s.width < 1 || s.height < 1) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    layer.contentsScale = density;
    layer.drawableSize = CGSizeMake(round(s.width * density), round(s.height * density));
    [CATransaction commit];
    tell(RESIZED, nil, s.width, s.height, density, 0, 0, 0);
}
- (void)setFrameSize:(NSSize)s { [super setFrameSize:s]; [self fit]; }
- (void)viewDidChangeBackingProperties { [super viewDidChangeBackingProperties]; [self fit]; }

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *a in self.trackingAreas) [self removeTrackingArea:a];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingCursorUpdate | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil]];
}
- (void)cursorUpdate:(NSEvent *)e { (void)e; [cursor_for(S.cursor) set]; }

- (void)at:(NSEvent *)e kind:(uint32_t)kind {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    // Buttons as browsers number them: left, middle, right.
    double button = e.buttonNumber == 1 ? 2 : e.buttonNumber == 2 ? 1 : e.buttonNumber;
    tell(kind, nil, p.x, p.y, kind == MOVED ? 0 : button, 0, modifiers(e), 0);
}
- (void)mouseMoved:(NSEvent *)e { [self at:e kind:MOVED]; }
- (void)mouseDragged:(NSEvent *)e { [self at:e kind:MOVED]; }
- (void)rightMouseDragged:(NSEvent *)e { [self at:e kind:MOVED]; }
- (void)otherMouseDragged:(NSEvent *)e { [self at:e kind:MOVED]; }
- (void)mouseDown:(NSEvent *)e { [self at:e kind:PRESSED]; }
- (void)rightMouseDown:(NSEvent *)e { [self at:e kind:PRESSED]; }
- (void)otherMouseDown:(NSEvent *)e { [self at:e kind:PRESSED]; }
- (void)mouseUp:(NSEvent *)e { [self at:e kind:RELEASED]; }
- (void)rightMouseUp:(NSEvent *)e { [self at:e kind:RELEASED]; }
- (void)otherMouseUp:(NSEvent *)e { [self at:e kind:RELEASED]; }
- (void)mouseExited:(NSEvent *)e { (void)e; tell(LEFT, nil, 0, 0, 0, 0, 0, 0); }

- (void)scrollWheel:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    tell(e.hasPreciseScrollingDeltas ? SCROLLED : TURNED, nil, p.x, p.y, -e.scrollingDeltaX, -e.scrollingDeltaY, modifiers(e), 0);
}
- (void)magnifyWithEvent:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    tell(MAGNIFIED, nil, p.x, p.y, 1.0 + e.magnification, 0, modifiers(e), 0);
}

- (void)key:(NSEvent *)e kind:(uint32_t)kind {
    NSString *s = e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl) ? e.charactersIgnoringModifiers : e.characters;
    for (NSUInteger i = 0; i < s.length;) {
        uint32_t c = [s characterAtIndex:i++];
        if (c >= 0xd800 && c < 0xdc00 && i < s.length) c = 0x10000 + ((c - 0xd800) << 10) + ([s characterAtIndex:i++] - 0xdc00);
        if (c == 0x7f) c = 8; else if (c == NSDeleteFunctionKey) c = 0x7f; else if (c == 13 || c == 3) c = 10; else if (c == 25) c = 9;
        // Of the keys that make no text the app knows only the arrows.
        if (c > 0xf703 && c < 0xf900) continue;
        tell(kind, nil, 0, 0, c, 0, modifiers(e), 0);
    }
}
- (void)keyDown:(NSEvent *)e { [self key:e kind:KEY_DOWN]; }
- (void)keyUp:(NSEvent *)e { [self key:e kind:KEY_UP]; }
- (void)paste:(id)sender {
    (void)sender;
    NSString *s = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
    if (s) tell(PASTED, [s dataUsingEncoding:NSUTF8StringEncoding], 0, 0, 0, 0, 0, 0);
}
// Shortcuts that are in no menu are the app's.
- (BOOL)performKeyEquivalent:(NSEvent *)e {
    if (e.type != NSEventTypeKeyDown || !(e.modifierFlags & NSEventModifierFlagCommand)) return NO;
    if ([NSApp.mainMenu performKeyEquivalent:e]) return YES;
    [self keyDown:e];
    return YES;
}

- (BOOL)windowShouldClose:(NSWindow *)w { (void)w; tell(CLOSING, nil, 0, 0, 0, 0, 0, 0); return NO; }
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)a { (void)a; tell(CLOSING, nil, 0, 0, 0, 0, 0, 0); return NSTerminateCancel; }

- (void)metalDisplayLink:(CAMetalDisplayLink *)l needsUpdate:(CAMetalDisplayLinkUpdate *)u {
    (void)l;
    // Never wait here: when the card is behind, this tick is left out.
    if (dispatch_semaphore_wait(in_flight, DISPATCH_TIME_NOW) != 0) return;
    pthread_mutex_lock(&S.lock);
    // One the app has not picked up is out of date.
    if (ready) dispatch_semaphore_signal(in_flight);
    ready = u.drawable;
    pthread_cond_signal(&S.news);
    pthread_mutex_unlock(&S.lock);
}
@end

// ---- what `play.blood` calls ----

static NSMenu *menu(void) {
    NSMenu *bar = [NSMenu new], *app = [NSMenu new], *edit = [[NSMenu alloc] initWithTitle:@"Edit"];
    [app addItemWithTitle:@"Quit Bloody" action:@selector(terminate:) keyEquivalent:@"q"];
    [edit addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
    for (NSMenu *m in @[ app, edit ]) {
        NSMenuItem *i = [NSMenuItem new];
        i.submenu = m;
        [bar addItem:i];
    }
    return bar;
}

/// Opens the window, on the main thread. `url` is where the simulator listens. 0 if there can be none.
uint32_t bloody_gpu_shell_open(void *gpu, const uint8_t *url, size_t url_count, uint32_t w, uint32_t h) {
    if (!gpu || !NSThread.isMainThread) return 0;
    if (@available(macOS 14.0, *)) {} else return 0;
    @autoreleasepool {
        address = [NSURL URLWithString:[[NSString alloc] initWithBytes:url length:url_count encoding:NSUTF8StringEncoding]];
        if (!address || ![@[ @"ws", @"wss" ] containsObject:address.scheme.lowercaseString]) return 0;
        events = [NSMutableArray new];
        in_flight = dispatch_semaphore_create(FRAMES_IN_FLIGHT);
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSApp.mainMenu = menu();
        window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, w, h) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
        window.title = @"Bloody";
        window.releasedWhenClosed = NO;
        window.contentMinSize = NSMakeSize(320, 240);
        window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
        view = [[BloodyView alloc] initWithFrame:NSMakeRect(0, 0, w, h)];
        view.wantsLayer = YES;
        view.layerContentsRedrawPolicy = NSViewLayerContentsRedrawNever;
        CAMetalLayer *layer = (CAMetalLayer *)view.layer;
        layer.device = (__bridge id<MTLDevice>)bloody_gpu_device_ptr(gpu);
        // Colors are mixed as they are stored, so never a format that turns them into light.
        layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
        CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        layer.colorspace = srgb;
        CGColorSpaceRelease(srgb);
        layer.framebufferOnly = YES;
        layer.maximumDrawableCount = 3;
        layer.presentsWithTransaction = NO;
        layer.contentsGravity = kCAGravityTopLeft;
        layer.opaque = YES;
        window.contentView = view;
        window.delegate = view;
        NSApp.delegate = view;
        [window center];
        [window makeFirstResponder:view];
        display_link = [[CAMetalDisplayLink alloc] initWithMetalLayer:layer];
        display_link.delegate = view;
        display_link.preferredFrameRateRange = CAFrameRateRangeMake(24, 120, 120);
        [display_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
        [view fit];
        return 1;
    }
}

/// Runs AppKit until `bloody_gpu_shell_stop`, on the main thread.
void bloody_gpu_shell_run(void) {
    @autoreleasepool {
        if (S.stopped) return;
        [window makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
        [NSApp run];
        [display_link invalidate];
        [socket_ close];
        [window orderOut:nil];
    }
}
/// Ends `bloody_gpu_shell_run`, from any thread.
void bloody_gpu_shell_stop(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        S.stopped = true;
        [NSApp stop:nil];
        // It only looks after the next event.
        [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:YES];
    });
}

/// Waits for something to do, at most so many ms: 1 for events, 2 for a drawable, 3 for both.
uint32_t bloody_gpu_shell_wait(double ms) {
    struct timespec until;
    clock_gettime(CLOCK_REALTIME, &until);
    int64_t ns = until.tv_nsec + (int64_t)(MIN(MAX(ms, 0), 1e6) * 1e6);
    until.tv_sec += ns / 1000000000;
    until.tv_nsec = ns % 1000000000;
    pthread_mutex_lock(&S.lock);
    while (!events.count && !ready) if (pthread_cond_timedwait(&S.news, &S.lock, &until)) break;
    uint32_t r = (events.count ? HAS_EVENTS : 0) | (ready ? HAS_DRAWABLE : 0);
    pthread_mutex_unlock(&S.lock);
    return r;
}

/// Takes the next event: its kind or 0, and in `out` x, y, dx, dy, modifiers, nothing, its time in ms, and how many
/// bytes come with it, for `bloody_gpu_shell_bytes`. A key's code is in dx, and so is what to magnify by; a new
/// size is width, height and density.
uint32_t bloody_gpu_shell_event(double *out, size_t count) {
    @autoreleasepool {
        pthread_mutex_lock(&S.lock);
        BloodyEvent *e = events.firstObject;
        if (e) [events removeObjectAtIndex:0];
        pthread_mutex_unlock(&S.lock);
        if (!e || count < 8) return 0;
        memcpy(out, e->v, sizeof e->v);
        out[7] = e->bytes.length;
        payload = e->bytes;
        return e->kind;
    }
}
void bloody_gpu_shell_bytes(uint8_t *out, size_t count) {
    memcpy(out, payload.bytes, MIN(count, payload.length));
    payload = nil;
}

/// The drawable that waits, and its size in pixels. It must go to `bloody_gpu_submit`, and in any case to
/// `bloody_gpu_shell_release`.
void *bloody_gpu_shell_drawable(uint32_t *size, size_t count) {
    pthread_mutex_lock(&S.lock);
    id<CAMetalDrawable> d = ready;
    ready = nil;
    pthread_mutex_unlock(&S.lock);
    if (!d) return NULL;
    if (count >= 2) {
        size[0] = (uint32_t)d.texture.width;
        size[1] = (uint32_t)d.texture.height;
    }
    return (void *)CFBridgingRetain(d);
}
/// `shown`: it went to `bloody_gpu_submit`, which says when the frame is done.
void bloody_gpu_shell_release(void *drawable, uint32_t shown) {
    if (!drawable) return;
    @autoreleasepool { CFBridgingRelease(drawable); }
    if (!shown) dispatch_semaphore_signal(in_flight);
}
/// The card is done with a frame of the window's.
void bloody_gpu_shell_frame_done(void) { if (in_flight) dispatch_semaphore_signal(in_flight); }

/// Whether ticks of the display are wanted. A canvas at rest costs nothing.
void bloody_gpu_shell_awake(uint32_t on) {
    pthread_mutex_lock(&S.lock);
    bool same = S.awake == (on != 0);
    S.awake = on != 0;
    pthread_mutex_unlock(&S.lock);
    if (!same) dispatch_async(dispatch_get_main_queue(), ^{ display_link.paused = !S.awake; });
}
void bloody_gpu_shell_cursor(uint32_t n) {
    if (S.cursor == (int)n) return;
    S.cursor = (int)n;
    dispatch_async(dispatch_get_main_queue(), ^{ if (window.isKeyWindow && NSPointInRect([view convertPoint:window.mouseLocationOutsideOfEventStream fromView:nil], view.bounds)) [cursor_for(S.cursor) set]; });
}
void bloody_gpu_shell_connect(void) {
    @autoreleasepool {
        [socket_ close];
        socket_ = [BloodySocket new];
        [socket_ open];
    }
}
void bloody_gpu_shell_send(const uint8_t *bytes, size_t count) { @autoreleasepool { [socket_ send:[NSData dataWithBytes:bytes length:count]]; } }
