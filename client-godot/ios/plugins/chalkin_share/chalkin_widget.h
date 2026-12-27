// Home Screen widget bridge: handles .widget_request (game -> native) and chalkin://paint
// deep-link taps (native -> game via .widget_tap).
//
// Godot 4.7 uses UIScene lifecycle; GDTApplicationDelegate forwards both
// scene:willConnectToSession:options: (cold launch) and scene:openURLContexts: (running)
// to registered services added via +[GDTApplicationDelegate addService:].
// We register from an __attribute__((constructor)) function so +[GDTApplicationDelegate load]
// has already initialized the services list.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <errno.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <unistd.h>

#ifdef __cplusplus
extern "C" {
#endif
void chalkin_widget_apply_request(const uint8_t *bytes, long length);
#ifdef __cplusplus
}
#endif

static NSString *const kChalkinWidgetRequestName = @".widget_request";
static NSString *const kChalkinWidgetClaimedPrefix = @".widget_request.claimed.";

static NSString *s_widget_dir = nil;
static NSString *s_widget_pending_tap = nil;

static BOOL chalkin_widget_is_valid_token(NSString *value) {
    if (![value isKindOfClass:[NSString class]]) return NO;
    NSUInteger len = value.length;
    if (len < 1 || len > 80) return NO;
    for (NSUInteger i = 0; i < len; i++) {
        unichar c = [value characterAtIndex:i];
        BOOL ok = (c >= 'A' && c <= 'Z')
               || (c >= 'a' && c <= 'z')
               || (c >= '0' && c <= '9')
               || c == '_'
               || c == '-';
        if (!ok) return NO;
    }
    return YES;
}

static void chalkin_widget_flush_tap(void) {
    @synchronized([NSFileManager class]) {
        if (s_widget_dir != nil && s_widget_pending_tap != nil) {
            NSString *path = [s_widget_dir stringByAppendingPathComponent:@".widget_tap"];
            [s_widget_pending_tap writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
            s_widget_pending_tap = nil;
        }
    }
}

static void chalkin_widget_handle_url(NSURL *url) {
    if (url == nil) return;
    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if (components == nil) return;
    if (![components.scheme.lowercaseString isEqualToString:@"chalkin"]) return;
    if (![components.host.lowercaseString isEqualToString:@"paint"]) return;

    NSString *pack = nil;
    NSString *paintId = nil;
    NSUInteger packCount = 0;
    NSUInteger idCount = 0;
    for (NSURLQueryItem *item in components.queryItems) {
        if ([item.name isEqualToString:@"pack"]) {
            packCount++;
            pack = item.value;
        } else if ([item.name isEqualToString:@"id"]) {
            idCount++;
            paintId = item.value;
        }
    }
    if (packCount != 1 || idCount != 1) return;
    if (!chalkin_widget_is_valid_token(pack) || !chalkin_widget_is_valid_token(paintId)) return;

    NSData *json = [NSJSONSerialization dataWithJSONObject:@{@"pack": pack, @"id": paintId} options:0 error:nil];
    if (json == nil) return;
    NSString *text = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
    if (text == nil) return;

    @synchronized([NSFileManager class]) {
        s_widget_pending_tap = [text copy];
    }
    chalkin_widget_flush_tap();
}

static void chalkin_widget_handle_url_contexts(NSSet<UIOpenURLContext *> *contexts) {
    for (UIOpenURLContext *ctx in contexts) {
        chalkin_widget_handle_url(ctx.URL);
    }
}

@interface ChalkinWidgetSceneService : NSObject <UISceneDelegate>
@end

@implementation ChalkinWidgetSceneService
- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
                 options:(UISceneConnectionOptions *)connectionOptions {
    if (connectionOptions.URLContexts.count > 0) {
        chalkin_widget_handle_url_contexts(connectionOptions.URLContexts);
    }
}

- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts {
    if (URLContexts.count > 0) {
        chalkin_widget_handle_url_contexts(URLContexts);
    }
}
@end

static ChalkinWidgetSceneService *s_widget_service = nil;

__attribute__((constructor)) static void chalkin_widget_install(void) {
    @autoreleasepool {
        Class delegateClass = NSClassFromString(@"GDTApplicationDelegate");
        SEL addServiceSel = NSSelectorFromString(@"addService:");
        if (delegateClass != Nil && [delegateClass respondsToSelector:addServiceSel]) {
            s_widget_service = [ChalkinWidgetSceneService new];
            ((void (*)(id, SEL, id))objc_msgSend)(delegateClass, addServiceSel, s_widget_service);
        } else {
            NSLog(@"[Chalkin] GDTApplicationDelegate addService: unavailable");
        }
    }
}

static void chalkin_widget_consume_claimed(NSString *claimedPath) {
    NSData *data = [NSData dataWithContentsOfFile:claimedPath];
    unlink(claimedPath.fileSystemRepresentation);
    if (data != nil) {
        chalkin_widget_apply_request((const uint8_t *)data.bytes, (long)data.length);
    }
}

static void chalkin_widget_handle_leftover_claimed(NSString *exportsDir) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSString *> *entries = [fm contentsOfDirectoryAtPath:exportsDir error:nil];
    if (entries.count == 0) return;

    NSString *newestPath = nil;
    NSDate *newestDate = nil;
    NSMutableArray<NSString *> *leftovers = [NSMutableArray array];
    for (NSString *name in entries) {
        if (![name hasPrefix:kChalkinWidgetClaimedPrefix]) continue;
        NSString *fullPath = [exportsDir stringByAppendingPathComponent:name];
        [leftovers addObject:fullPath];
        NSDictionary *attrs = [fm attributesOfItemAtPath:fullPath error:nil];
        NSDate *mtime = attrs[NSFileModificationDate] ?: [NSDate distantPast];
        if (newestDate == nil || [mtime compare:newestDate] == NSOrderedDescending) {
            newestDate = mtime;
            newestPath = fullPath;
        }
    }

    for (NSString *fullPath in leftovers) {
        if ([fullPath isEqualToString:newestPath]) continue;
        unlink(fullPath.fileSystemRepresentation);
    }
    if (newestPath != nil) {
        chalkin_widget_consume_claimed(newestPath);
    }
}

static void chalkin_widget_check_request(NSString *exportsDir) {
    NSString *srcPath = [exportsDir stringByAppendingPathComponent:kChalkinWidgetRequestName];
    const char *src = srcPath.fileSystemRepresentation;
    while (true) {
        NSString *claimedName = [kChalkinWidgetClaimedPrefix stringByAppendingString:NSUUID.UUID.UUIDString];
        NSString *claimedPath = [exportsDir stringByAppendingPathComponent:claimedName];
        if (rename(src, claimedPath.fileSystemRepresentation) != 0) {
            if (errno == ENOENT) {
                return;
            }
            NSLog(@"[Chalkin] widget request claim failed (errno=%d)", errno);
            return;
        }
        chalkin_widget_consume_claimed(claimedPath);
    }
}

static void chalkin_widget_start(NSString *exportsDir) {
    @synchronized([NSFileManager class]) {
        s_widget_dir = [exportsDir copy];
    }
    chalkin_widget_flush_tap();
    chalkin_widget_handle_leftover_claimed(exportsDir);
}
