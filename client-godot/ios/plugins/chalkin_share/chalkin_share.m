#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreHaptics/CoreHaptics.h>
#import <StoreKit/StoreKit.h>
#import <ImageIO/ImageIO.h>
// Autolink ImageIO (memory-light photo previews) so an already exported Xcode
// project links it without a re-export; Swift objects autolink the same way.
__asm__(".linker_option \"-framework\", \"ImageIO\"");
#import <objc/runtime.h>
#import "chalkin_photo_seg.h"
#import "chalkin_video.h"
#import "chalkin_notify.h"

#ifdef __cplusplus
extern "C" {
#endif
void chalkin_sk_start(const char *exports_dir);
void chalkin_sk_fetch_products(const char *skus_json, const char *exports_dir);
void chalkin_sk_purchase(const char *sku, const char *exports_dir);
void chalkin_sk_restore(const char *exports_dir);
void chalkin_grants_read(const char *exports_dir);
void chalkin_grants_write(const char *ledger_json, const char *exports_dir);
void chalkin_grants_stop(void);
#ifdef __cplusplus
}
#endif

static dispatch_source_t s_dir_watcher = nil;
// All watcher work (events, restarts) runs on this serial queue.
static dispatch_queue_t s_watch_queue = nil;
static NSString *s_exports_dir = nil;
static BOOL s_defer_bottom_edge = NO;
static UIRectEdge (*s_orig_preferred_edges)(id, SEL) = NULL;
static Class s_swizzled_vc_class = Nil;
static CHHapticEngine *s_haptic_engine = nil;
static BOOL s_haptic_engine_running = NO;
static BOOL s_haptic_engine_checked = NO;
static BOOL s_supports_core_haptics = NO;
static CFTimeInterval s_last_haptic_time = 0.0;
static id s_haptic_bg_observer = nil;
static id s_haptic_mem_observer = nil;
static UIViewController *chalkin_top_view_controller(void);
static UIViewController *chalkin_root_view_controller(void);

static void chalkin_atomic_write_string(NSString *path, NSString *content) {
    NSString *tmpPath = [path stringByAppendingString:@".tmp"];
    if (![content writeToFile:tmpPath atomically:YES encoding:NSUTF8StringEncoding error:nil]) {
        return;
    }
    if (rename(tmpPath.fileSystemRepresentation, path.fileSystemRepresentation) != 0) {
        [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
    }
}

static UIImage *chalkin_downscale_oriented_image(UIImage *img, CGFloat maxDim) {
    if (img == nil) return nil;
    CGSize sz = img.size;
    if (sz.width < 1.0 || sz.height < 1.0) return img;
    CGFloat scale = 1.0;
    CGFloat longest = MAX(sz.width, sz.height);
    if (longest > maxDim) {
        scale = maxDim / longest;
    }
    CGSize target = CGSizeMake(floor(sz.width * scale), floor(sz.height * scale));
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = 1.0;
    fmt.opaque = YES;
    fmt.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:target format:fmt];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull ctx) {
        // Transparent pixels become white paper, never black.
        [[UIColor whiteColor] setFill];
        UIRectFill(CGRectMake(0, 0, target.width, target.height));
        [img drawInRect:CGRectMake(0, 0, target.width, target.height)];
    }];
}

/// Memory-light preview: ImageIO decodes straight to <= maxDim pixels (EXIF
/// orientation applied), so a 48 MP HEIC or a panorama never decodes at full
/// size (~350 MB for 36 MP with UIImage, ~40 MB this way). Returns JPEG data
/// on white paper, or nil if the file is not a decodable image.
static NSData *chalkin_preview_jpeg_from_url(NSURL *url, CGFloat maxDim) {
    if (url == nil) return nil;
    NSDictionary *srcOpts = @{(id)kCGImageSourceShouldCache: @NO};
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)url, (__bridge CFDictionaryRef)srcOpts);
    if (src == NULL) return nil;
    NSDictionary *thumbOpts = @{
        (id)kCGImageSourceThumbnailMaxPixelSize: @(maxDim),
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceShouldCacheImmediately: @YES
    };
    CGImageRef thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)thumbOpts);
    CFRelease(src);
    if (thumb == NULL) return nil;
    // Flatten onto white paper in a plain 8-bit sRGB bitmap (transparent
    // pixels must not turn black in the JPEG). A UIGraphicsImageRenderer here
    // costs ~130 MB more for a 36 MP HEIC thumbnail (measured).
    size_t w = CGImageGetWidth(thumb);
    size_t h = CGImageGetHeight(thumb);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = (cs != NULL) ? CGBitmapContextCreate(NULL, w, h, 8, 0, cs, (CGBitmapInfo)kCGImageAlphaNoneSkipLast) : NULL;
    if (cs != NULL) CGColorSpaceRelease(cs);
    if (ctx == NULL) {
        CGImageRelease(thumb);
        return nil;
    }
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 1.0);
    CGContextFillRect(ctx, CGRectMake(0, 0, w, h));
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), thumb);
    CGImageRelease(thumb);
    CGImageRef flat = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    if (flat == NULL) return nil;
    NSData *jpg = UIImageJPEGRepresentation([UIImage imageWithCGImage:flat], 0.90);
    CGImageRelease(flat);
    return jpg;
}

static NSString *chalkin_one_line(NSString *msg, NSString *fallback) {
    NSString *m = [msg stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (m.length == 0) return fallback;
    return [[m componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
}

@interface ChalkinPhotoPickerBridge : NSObject <PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic, copy) NSString *exportsDir;
@end

static ChalkinPhotoPickerBridge *s_picker_bridge = nil;

@implementation ChalkinPhotoPickerBridge

- (void)clearBridge {
    dispatch_async(dispatch_get_main_queue(), ^{
        s_picker_bridge = nil;
    });
}

- (void)finishWithCancel {
    chalkin_atomic_write_string([self.exportsDir stringByAppendingPathComponent:@".photo_pick_ready"], @"CANCEL\n");
    [self clearBridge];
}

- (void)finishWithError:(NSString *)msg {
    NSString *line = chalkin_one_line(msg, @"This photo couldn't be loaded. If it's in iCloud, check your connection and try again.");
    chalkin_atomic_write_string([self.exportsDir stringByAppendingPathComponent:@".photo_pick_ready"], [NSString stringWithFormat:@"ERR\n%@\n", line]);
    [self clearBridge];
}

- (void)finishWithJPEG:(NSData *)jpg {
    NSString *readyPath = [self.exportsDir stringByAppendingPathComponent:@".photo_pick_ready"];
    NSString *previewPath = [self.exportsDir stringByAppendingPathComponent:@".photo_preview.jpg"];
    if (jpg != nil && [jpg writeToFile:previewPath atomically:YES]) {
        chalkin_atomic_write_string(readyPath, [NSString stringWithFormat:@"OK\n%@\n", previewPath]);
    } else {
        chalkin_atomic_write_string(readyPath, @"ERR\nCould not save preview photo.\n");
    }
    [self clearBridge];
}

/// Camera capture and the UIImage fallback (already decoded, usually 12 MP).
- (void)finishWithImage:(UIImage *)img {
    if (img == nil) {
        [self finishWithError:nil];
        return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @autoreleasepool {
            UIImage *clean = chalkin_downscale_oriented_image(img, 1600.0);
            [self finishWithJPEG:(clean != nil ? UIImageJPEGRepresentation(clean, 0.90) : nil)];
        }
    });
}

- (void)loadImageObjectFrom:(NSItemProvider *)provider fileError:(NSError *)fileError {
    if (![provider canLoadObjectOfClass:[UIImage class]]) {
        [self finishWithError:fileError.localizedDescription];
        return;
    }
    [provider loadObjectOfClass:[UIImage class] completionHandler:^(__kindof id<NSItemProviderReading> _Nullable object, NSError * _Nullable error) {
        if ([object isKindOfClass:[UIImage class]]) {
            [self finishWithImage:(UIImage *)object];
        } else {
            [self finishWithError:(error ?: fileError).localizedDescription];
        }
    }];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (results.count == 0) {
        [self finishWithCancel];
        return;
    }
    NSItemProvider *provider = results.firstObject.itemProvider;
    NSString *imageType = @"public.image";
    if (![provider hasItemConformingToTypeIdentifier:imageType]) {
        [self loadImageObjectFrom:provider fileError:nil];
        return;
    }
    [provider loadFileRepresentationForTypeIdentifier:imageType completionHandler:^(NSURL * _Nullable url, NSError * _Nullable error) {
        // The file only exists until this handler returns: decode it here.
        NSData *jpg = nil;
        @autoreleasepool {
            jpg = chalkin_preview_jpeg_from_url(url, 1600.0);
        }
        if (jpg != nil) {
            [self finishWithJPEG:jpg];
        } else {
            [self loadImageObjectFrom:provider fileError:error];
        }
    }];
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey, id> *)info {
    [picker dismissViewControllerAnimated:YES completion:nil];
    UIImage *img = info[UIImagePickerControllerOriginalImage];
    if (img == nil) {
        [self finishWithError:@"Could not read the photo from the camera."];
        return;
    }
    [self finishWithImage:img];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
    [self finishWithCancel];
}

@end

static void chalkin_present_photo_picker(NSString *source, NSString *exportsDir) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *topVC = chalkin_top_view_controller();
        NSString *readyPath = [exportsDir stringByAppendingPathComponent:@".photo_pick_ready"];
        if (topVC == nil) {
            chalkin_atomic_write_string(readyPath, @"ERR\nNo active view controller.\n");
            return;
        }
        s_picker_bridge = [[ChalkinPhotoPickerBridge alloc] init];
        s_picker_bridge.exportsDir = exportsDir;

        if ([source isEqualToString:@"camera"]) {
            if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
                chalkin_atomic_write_string(readyPath, @"ERR\nCamera is not available on this device.\n");
                s_picker_bridge = nil;
                return;
            }
            AVAuthorizationStatus camStatus = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo];
            if (camStatus == AVAuthorizationStatusDenied || camStatus == AVAuthorizationStatusRestricted) {
                chalkin_atomic_write_string(readyPath, @"ERR\nCamera access is off for Chalkin. You can turn it on in Settings > Chalkin.\n");
                s_picker_bridge = nil;
                return;
            }
            UIImagePickerController *cam = [[UIImagePickerController alloc] init];
            cam.sourceType = UIImagePickerControllerSourceTypeCamera;
            cam.delegate = s_picker_bridge;
            cam.modalPresentationStyle = UIModalPresentationFullScreen;
            [topVC presentViewController:cam animated:YES completion:nil];
        } else {
            PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
            cfg.selectionLimit = 1;
            cfg.filter = [PHPickerFilter imagesFilter];
            PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:cfg];
            picker.delegate = s_picker_bridge;
            [topVC presentViewController:picker animated:YES completion:nil];
        }
    });
}

static UIWindowScene *chalkin_active_window_scene(void) {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            return (UIWindowScene *)scene;
        }
    }
    return nil;
}

static UIViewController *chalkin_root_view_controller(void) {
    UIWindow *keyWindow = nil;
    UIWindow *fallbackWindow = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            for (UIWindow *w in windowScene.windows) {
                if (fallbackWindow == nil && w.rootViewController != nil) {
                    fallbackWindow = w;
                }
                if (w.isKeyWindow) {
                    keyWindow = w;
                    break;
                }
            }
            if (keyWindow != nil) break;
        }
    }
    return (keyWindow != nil ? keyWindow : fallbackWindow).rootViewController;
}

static UIViewController *chalkin_top_view_controller(void) {
    UIViewController *vc = chalkin_root_view_controller();
    while (vc.presentedViewController != nil) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static UIRectEdge chalkin_swizzled_preferred_edges(id self, SEL _cmd) {
    if (s_defer_bottom_edge) {
        return UIRectEdgeBottom;
    }
    if (s_orig_preferred_edges != NULL) {
        return s_orig_preferred_edges(self, _cmd);
    }
    return UIRectEdgeNone;
}

/// Installs the bottom-edge override on the root view controller's class.
/// Godot 4.7 re-installs its own implementation on that class in viewDidAppear
/// and on every screen_set_orientation, so this is re-checked on every toggle
/// instead of once: if the current IMP is not ours, it becomes the new original.
static void chalkin_ensure_edge_swizzle(void) {
    UIViewController *rootVC = chalkin_root_view_controller();
    if (rootVC == nil) {
        return;
    }
    Class cls = [rootVC class];
    SEL sel = @selector(preferredScreenEdgesDeferringSystemGestures);
    Method method = class_getInstanceMethod(cls, sel);
    if (method == NULL) {
        return;
    }
    IMP current = method_getImplementation(method);
    if (cls == s_swizzled_vc_class && current == (IMP)chalkin_swizzled_preferred_edges) {
        return;
    }
    if (current != (IMP)chalkin_swizzled_preferred_edges) {
        s_orig_preferred_edges = (UIRectEdge (*)(id, SEL))current;
    }
    if (!class_addMethod(cls, sel, (IMP)chalkin_swizzled_preferred_edges, method_getTypeEncoding(method))) {
        method_setImplementation(class_getInstanceMethod(cls, sel), (IMP)chalkin_swizzled_preferred_edges);
    }
    s_swizzled_vc_class = cls;
}

static void chalkin_set_edge_defer(BOOL enabled) {
    dispatch_async(dispatch_get_main_queue(), ^{
        s_defer_bottom_edge = enabled;
        chalkin_ensure_edge_swizzle();
        UIViewController *rootVC = chalkin_root_view_controller();
        if (rootVC != nil) {
            [rootVC setNeedsUpdateOfScreenEdgesDeferringSystemGestures];
        }
        UIViewController *topVC = chalkin_top_view_controller();
        if (topVC != nil && topVC != rootVC) {
            [topVC setNeedsUpdateOfScreenEdgesDeferringSystemGestures];
        }
    });
}

static BOOL s_fast_display = YES;

/// Godot asks its display link for 120 frames with the older `preferredFramesPerSecond`,
/// and ProMotion phones often settle on 60 for that. The frame rate range asks properly.
/// Runs on the main queue. The engine makes a new link when the app comes back, so this
/// is applied again each time.
static void chalkin_apply_display_rate(void) {
    if (@available(iOS 15.0, *)) {
        UIView *view = chalkin_root_view_controller().view;
        if (![view respondsToSelector:@selector(displayLink)]) return;
        id link = [view valueForKey:@"displayLink"];
        if (![link isKindOfClass:[CADisplayLink class]]) return;
        float top = (float)[UIScreen mainScreen].maximumFramesPerSecond;
        CAFrameRateRange range = (s_fast_display && top > 60.0f) ? CAFrameRateRangeMake(80.0f, top, top) : CAFrameRateRangeMake(30.0f, 60.0f, 60.0f);
        ((CADisplayLink *)link).preferredFrameRateRange = range;
    }
}

static NSMutableArray *s_system_observers = nil;

/// What the player set in iOS, and whether another app is playing. Runs on the main queue.
static void chalkin_write_system_state(void) {
    if (s_exports_dir == nil) return;
    BOOL otherAudio = [AVAudioSession sharedInstance].secondaryAudioShouldBeSilencedHint;
    BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    chalkin_atomic_write_string([s_exports_dir stringByAppendingPathComponent:@".system_state"],
                                [NSString stringWithFormat:@"%d\n%d\n", otherAudio ? 1 : 0, reduceMotion ? 1 : 0]);
}

static void chalkin_watch_system_state(void) {
    if (s_system_observers != nil) return;
    s_system_observers = [NSMutableArray array];
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    for (NSNotificationName name in @[AVAudioSessionSilenceSecondaryAudioHintNotification,
                                      UIAccessibilityReduceMotionStatusDidChangeNotification,
                                      UIApplicationDidBecomeActiveNotification]) {
        [s_system_observers addObject:[nc addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification * _Nonnull note) {
            (void)note;
            chalkin_write_system_state();
            // After the engine has restarted its own drawing.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                chalkin_apply_display_rate();
            });
        }]];
    }
    chalkin_write_system_state();
    // The first drawing starts while the plugin does.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        chalkin_apply_display_rate();
    });
}

static void chalkin_request_review(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindowScene *windowScene = chalkin_active_window_scene();
        if (windowScene == nil) {
            return;
        }
        if (@available(iOS 14.0, *)) {
            [SKStoreReviewController requestReviewInScene:windowScene];
        }
    });
}

static void chalkin_release_haptic_engine(void) {
    if (@available(iOS 13.0, *)) {
        if (s_haptic_engine != nil) {
            [s_haptic_engine stopWithCompletionHandler:nil];
            s_haptic_engine = nil;
        }
    }
    s_haptic_engine_running = NO;
}

static CHHapticEngine *chalkin_ensure_haptic_engine(void) {
    if (!s_haptic_engine_checked) {
        s_haptic_engine_checked = YES;
        if (@available(iOS 13.0, *)) {
            s_supports_core_haptics = [CHHapticEngine capabilitiesForHardware].supportsHaptics;
        }
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        s_haptic_bg_observer = [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification * _Nonnull note) {
            (void)note;
            chalkin_release_haptic_engine();
        }];
        s_haptic_mem_observer = [nc addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification * _Nonnull note) {
            (void)note;
            chalkin_release_haptic_engine();
        }];
    }
    if (!s_supports_core_haptics) {
        return nil;
    }
    if (@available(iOS 13.0, *)) {
        if (s_haptic_engine == nil) {
            NSError *err = nil;
            s_haptic_engine = [[CHHapticEngine alloc] initAndReturnError:&err];
            if (err != nil || s_haptic_engine == nil) {
                s_haptic_engine = nil;
                s_haptic_engine_running = NO;
                return nil;
            }
            s_haptic_engine.playsHapticsOnly = YES;
            s_haptic_engine.resetHandler = ^{
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (s_haptic_engine != nil) {
                        NSError *rErr = nil;
                        s_haptic_engine_running = [s_haptic_engine startAndReturnError:&rErr] && rErr == nil;
                    }
                });
            };
            s_haptic_engine.stoppedHandler = ^(CHHapticEngineStoppedReason reason) {
                (void)reason;
                dispatch_async(dispatch_get_main_queue(), ^{
                    s_haptic_engine_running = NO;
                    s_haptic_engine = nil;
                });
            };
            s_haptic_engine_running = NO;
        }
        if (!s_haptic_engine_running) {
            NSError *startErr = nil;
            if (![s_haptic_engine startAndReturnError:&startErr] || startErr != nil) {
                s_haptic_engine_running = NO;
                return nil;
            }
            s_haptic_engine_running = YES;
        }
        return s_haptic_engine;
    }
    return nil;
}

static BOOL chalkin_play_haptic_events(CHHapticEngine *engine, NSArray<CHHapticEvent *> *events) {
    if (engine == nil || events.count == 0) {
        return NO;
    }
    if (@available(iOS 13.0, *)) {
        NSError *err = nil;
        CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithEvents:events parameters:@[] error:&err];
        if (err != nil || pattern == nil) {
            return NO;
        }
        id<CHHapticPatternPlayer> player = [engine createPlayerWithPattern:pattern error:&err];
        if (err != nil || player == nil) {
            return NO;
        }
        [player startAtTime:CHHapticTimeImmediate error:&err];
        return err == nil;
    }
    return NO;
}

static CHHapticEvent *chalkin_transient_event(NSTimeInterval time, float intensity, float sharpness) {
    CHHapticEventParameter *pInt = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:intensity];
    CHHapticEventParameter *pSharp = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:sharpness];
    return [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticTransient
                                         parameters:@[pInt, pSharp]
                                       relativeTime:time];
}

static void chalkin_trigger_haptic(NSString *kind) {
    NSString *k = kind.lowercaseString ?: @"tap";
    dispatch_async(dispatch_get_main_queue(), ^{
        // Only light ticks are rate-limited: success, region_complete,
        // wax_seal, error and medium always play, even right after a tap.
        BOOL lightTick = [k isEqualToString:@"fill_soft"] || [k isEqualToString:@"tap"] ||
                         [k isEqualToString:@"light"] || [k isEqualToString:@"palette_tick"] ||
                         [k isEqualToString:@"selection"];
        CFTimeInterval now = CACurrentMediaTime();
        if (lightTick && now - s_last_haptic_time < 0.04) {
            return;
        }
        s_last_haptic_time = now;
        CHHapticEngine *engine = chalkin_ensure_haptic_engine();
        BOOL played = NO;

        if ([k isEqualToString:@"fill_soft"] || [k isEqualToString:@"tap"] || [k isEqualToString:@"light"]) {
            if (engine != nil) {
                played = chalkin_play_haptic_events(engine, @[
                    chalkin_transient_event(0.0, 0.35f, 0.3f)
                ]);
            }
            if (!played) {
                UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
                [gen impactOccurred];
            }
        } else if ([k isEqualToString:@"palette_tick"] || [k isEqualToString:@"selection"]) {
            if (engine != nil) {
                played = chalkin_play_haptic_events(engine, @[
                    chalkin_transient_event(0.0, 0.50f, 0.85f)
                ]);
            }
            if (!played) {
                UISelectionFeedbackGenerator *gen = [[UISelectionFeedbackGenerator alloc] init];
                [gen selectionChanged];
            }
        } else if ([k isEqualToString:@"region_complete"] || [k isEqualToString:@"success"]) {
            if (engine != nil) {
                played = chalkin_play_haptic_events(engine, @[
                    chalkin_transient_event(0.0, 0.45f, 0.4f),
                    chalkin_transient_event(0.09, 0.7f, 0.55f)
                ]);
            }
            if (!played) {
                UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
                [gen notificationOccurred:UINotificationFeedbackTypeSuccess];
            }
        } else if ([k isEqualToString:@"canvas_complete"]) {
            // Three rising taps, then a swell that fades with the music.
            if (engine != nil) {
                CHHapticEvent *swell = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous parameters:@[
                    [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:0.55f],
                    [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:0.12f],
                    [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDAttackTime value:0.12f],
                    [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDDecayTime value:0.8f],
                    [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDSustained value:0.0f]
                ] relativeTime:0.42 duration:1.0];
                played = chalkin_play_haptic_events(engine, @[
                    chalkin_transient_event(0.0, 0.4f, 0.4f),
                    chalkin_transient_event(0.13, 0.6f, 0.45f),
                    chalkin_transient_event(0.28, 0.9f, 0.5f),
                    swell
                ]);
            }
            if (!played) {
                UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
                [gen notificationOccurred:UINotificationFeedbackTypeSuccess];
            }
        } else if ([k isEqualToString:@"wax_seal"]) {
            if (engine != nil) {
                played = chalkin_play_haptic_events(engine, @[
                    chalkin_transient_event(0.0, 0.95f, 0.35f),
                    chalkin_transient_event(0.08, 0.40f, 0.2f)
                ]);
            }
            if (!played) {
                UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleHeavy];
                [gen impactOccurred];
            }
        } else if ([k isEqualToString:@"medium"]) {
            UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
            [gen impactOccurred];
        } else if ([k isEqualToString:@"error"]) {
            UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
            [gen notificationOccurred:UINotificationFeedbackTypeError];
        } else {
            UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
            [gen impactOccurred];
        }
    });
}

// replyPath (may be nil) gets "OK" when an activity finished, "CANCEL" when the sheet was closed.
static void chalkin_present_share_items(NSArray *items, NSString *replyPath) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *topVC = chalkin_top_view_controller();
        if (topVC == nil) {
            return;
        }
        UIActivityViewController *activityVC = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
        if (replyPath != nil) {
            activityVC.completionWithItemsHandler = ^(UIActivityType _Nullable type, BOOL completed, NSArray * _Nullable returned, NSError * _Nullable error) {
                // A cancelled extension keeps the sheet open: wait for the final answer.
                if (completed || type == nil) {
                    chalkin_atomic_write_string(replyPath, completed ? @"OK\n" : @"CANCEL\n");
                }
            };
        }
        UIPopoverPresentationController *popover = activityVC.popoverPresentationController;
        if (popover != nil) {
            popover.sourceView = topVC.view;
            CGRect bounds = topVC.view.bounds;
            popover.sourceRect = CGRectMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds), 1.0, 1.0);
            popover.permittedArrowDirections = 0;
        }
        [topVC presentViewController:activityVC animated:YES completion:nil];
    });
}

// NO when no video could be made; YES once the share sheet is on its way.
static BOOL chalkin_export_and_share_video(NSString *framesDir, NSString *outMp4Path, int fps, NSString *musicPath) {
    if (!chalkin_encode_video(framesDir, outMp4Path, fps, musicPath)) {
        return NO;
    }
    chalkin_present_share_items(@[[NSURL fileURLWithPath:outMp4Path]], nil);
    return YES;
}

static unsigned long long chalkin_parse_tar_octal(const char *buf, size_t len) {
    unsigned long long val = 0;
    for (size_t i = 0; i < len; i++) {
        char c = buf[i];
        if (c == '\0' || c == ' ') {
            if (val > 0) break;
            continue;
        }
        if (c >= '0' && c <= '7') {
            val = (val << 3) | (unsigned long long)(c - '0');
        }
    }
    return val;
}

static BOOL chalkin_is_safe_tar_path(NSString *relPath) {
    if (relPath.length == 0 || [relPath hasPrefix:@"/"]) {
        return NO;
    }
    NSArray<NSString *> *parts = [relPath pathComponents];
    for (NSString *part in parts) {
        if ([part isEqualToString:@".."] || [part isEqualToString:@"."]) {
            return NO;
        }
    }
    return YES;
}

static BOOL chalkin_write_tar_entry(const uint8_t *bytes, NSUInteger offset, NSUInteger size, NSString *fullPath, NSString **outError) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *parentDir = [fullPath stringByDeletingLastPathComponent];
    if (![fm createDirectoryAtPath:parentDir withIntermediateDirectories:YES attributes:nil error:nil]) {
        if (outError) *outError = @"Could not create pack subdirectory.";
        return NO;
    }
    NSData *fileData = [NSData dataWithBytesNoCopy:(void *)(bytes + offset) length:size freeWhenDone:NO];
    NSError *writeErr = nil;
    if (![fileData writeToFile:fullPath options:NSDataWritingAtomic error:&writeErr]) {
        if (outError) *outError = writeErr.localizedDescription ?: @"Could not write pack file.";
        return NO;
    }
    return YES;
}

/// Extracts a ustar archive. Godot treats a canvas as installed once its
/// meta.json exists, so every meta.json is written only after all other files
/// succeeded: a download cut short (disk full, app killed) never leaves a
/// canvas that looks installed but has no line art or id map.
static BOOL chalkin_extract_ustar_data(NSData *tarData, NSString *destDir, NSString **outError) {
    const uint8_t *bytes = (const uint8_t *)tarData.bytes;
    NSUInteger totalLen = tarData.length;
    NSUInteger offset = 0;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSArray *> *deferredMeta = [NSMutableArray array];

    if (![fm createDirectoryAtPath:destDir withIntermediateDirectories:YES attributes:nil error:nil]) {
        if (outError) *outError = @"Could not create destination packs directory.";
        return NO;
    }

    while (offset + 512 <= totalLen) {
        const uint8_t *hdr = bytes + offset;
        BOOL allZero = YES;
        for (int i = 0; i < 512; i++) {
            if (hdr[i] != 0) {
                allZero = NO;
                break;
            }
        }
        if (allZero) {
            break;
        }

        char nameBuf[101];
        memcpy(nameBuf, hdr, 100);
        nameBuf[100] = '\0';

        char prefixBuf[156];
        memcpy(prefixBuf, hdr + 345, 155);
        prefixBuf[155] = '\0';

        unsigned long long fileSize = chalkin_parse_tar_octal((const char *)(hdr + 124), 12);
        char typeflag = (char)hdr[156];
        offset += 512;

        if (offset + fileSize > totalLen) {
            if (outError) *outError = @"Corrupted pack archive (truncated entry).";
            return NO;
        }

        NSString *name = [NSString stringWithUTF8String:nameBuf] ?: @"";
        NSString *prefix = [NSString stringWithUTF8String:prefixBuf] ?: @"";
        NSString *relPath = (prefix.length > 0) ? [NSString stringWithFormat:@"%@/%@", prefix, name] : name;

        if (typeflag == '0' || typeflag == '\0') {
            if (!chalkin_is_safe_tar_path(relPath)) {
                if (outError) *outError = @"Unsafe path in pack archive.";
                return NO;
            }
            NSString *fullPath = [destDir stringByAppendingPathComponent:relPath];
            if ([relPath.lastPathComponent isEqualToString:@"meta.json"]) {
                [deferredMeta addObject:@[fullPath, @(offset), @((NSUInteger)fileSize)]];
            } else if (!chalkin_write_tar_entry(bytes, offset, (NSUInteger)fileSize, fullPath, outError)) {
                return NO;
            }
        } else if (typeflag == '5') {
            if (chalkin_is_safe_tar_path(relPath)) {
                NSString *fullDir = [destDir stringByAppendingPathComponent:relPath];
                [fm createDirectoryAtPath:fullDir withIntermediateDirectories:YES attributes:nil error:nil];
            }
        }

        NSUInteger padded = (NSUInteger)(((fileSize + 511ULL) / 512ULL) * 512ULL);
        offset += padded;
    }

    for (NSArray *entry in deferredMeta) {
        if (!chalkin_write_tar_entry(bytes, [entry[1] unsignedIntegerValue], [entry[2] unsignedIntegerValue], entry[0], outError)) {
            return NO;
        }
    }
    return YES;
}

/// Packs being fetched now. Two packs may load side by side (one in the background, one
/// the player just opened), so each has its own answer files; the same pack never loads twice.
static NSMutableSet<NSString *> *chalkin_odr_active(void) {
    static NSMutableSet<NSString *> *active = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ active = [NSMutableSet set]; });
    return active;
}

static void chalkin_odr_answer(NSString *readyPath, NSString *packId, NSString *answer) {
    NSMutableSet<NSString *> *active = chalkin_odr_active();
    @synchronized (active) {
        [active removeObject:packId];
        chalkin_atomic_write_string(readyPath, answer);
    }
}

static void chalkin_fetch_odr_pack(NSString *packId, NSString *destDir, NSString *exportsDir) {
    if (!chalkin_is_safe_tar_path(packId)) {
        return;
    }
    NSMutableSet<NSString *> *active = chalkin_odr_active();
    @synchronized (active) {
        if ([active containsObject:packId]) {
            return; // the one already running answers
        }
        [active addObject:packId];
    }
    NSString *readyPath = [exportsDir stringByAppendingPathComponent:[@".odr_ready." stringByAppendingString:packId]];
    NSString *progressPath = [exportsDir stringByAppendingPathComponent:[@".odr_progress." stringByAppendingString:packId]];
    NSSet<NSString *> *tags = [NSSet setWithObject:packId];
    NSBundleResourceRequest *req = [[NSBundleResourceRequest alloc] initWithTags:tags];
    req.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent;

    dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
    dispatch_source_t progTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
    if (progTimer != nil) {
        dispatch_source_set_timer(progTimer, dispatch_time(DISPATCH_TIME_NOW, 0), (uint64_t)(0.12 * NSEC_PER_SEC), (uint64_t)(0.05 * NSEC_PER_SEC));
        dispatch_source_set_event_handler(progTimer, ^{
            double frac = req.progress.fractionCompleted;
            if (frac < 0.0) frac = 0.0;
            if (frac > 1.0) frac = 1.0;
            double scaled = frac * 0.88;
            chalkin_atomic_write_string(progressPath, [NSString stringWithFormat:@"%.3f\n", scaled]);
        });
        dispatch_resume(progTimer);
    }

    [req beginAccessingResourcesWithCompletionHandler:^(NSError * _Nullable error) {
        if (progTimer != nil) {
            dispatch_source_cancel(progTimer);
        }
        if (error != nil) {
            NSString *msg = error.localizedDescription ?: @"Could not download pack.";
            chalkin_odr_answer(readyPath, packId, [NSString stringWithFormat:@"ERR\n%@\n%@\n", packId, msg]);
            return;
        }
        dispatch_async(q, ^{
            @autoreleasepool {
                chalkin_atomic_write_string(progressPath, @"0.920\n");
                NSDataAsset *asset = [[NSDataAsset alloc] initWithName:packId bundle:req.bundle];
                if (asset == nil || asset.data == nil || asset.data.length == 0) {
                    [req endAccessingResources];
                    chalkin_odr_answer(readyPath, packId, [NSString stringWithFormat:@"ERR\n%@\nPack asset not found in bundle.\n", packId]);
                    return;
                }
                NSString *extractErr = nil;
                BOOL ok = chalkin_extract_ustar_data(asset.data, destDir, &extractErr);
                [req endAccessingResources];
                if (ok) {
                    // Re-downloadable content: keep it out of the user's iCloud backup.
                    NSURL *packURL = [NSURL fileURLWithPath:[destDir stringByAppendingPathComponent:packId] isDirectory:YES];
                    [packURL setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
                    chalkin_atomic_write_string(progressPath, @"1.000\n");
                    chalkin_odr_answer(readyPath, packId, [NSString stringWithFormat:@"OK\n%@\n", packId]);
                } else {
                    chalkin_odr_answer(readyPath, packId, [NSString stringWithFormat:@"ERR\n%@\n%@\n", packId, extractErr ?: @"Extraction failed."]);
                }
            }
        });
    }];
}

static void chalkin_check_share_request(NSString *exportsDir) {
    NSFileManager *fm = [NSFileManager defaultManager];

    // 1. Check still-image share request
    NSString *reqPath = [exportsDir stringByAppendingPathComponent:@".share_request"];
    if ([fm fileExistsAtPath:reqPath]) {
        NSError *err = nil;
        NSString *imgPath = [[NSString stringWithContentsOfFile:reqPath
                                                       encoding:NSUTF8StringEncoding
                                                          error:&err]
                             stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:reqPath error:nil];
        if (imgPath.length > 0 && [fm fileExistsAtPath:imgPath]) {
            UIImage *image = [UIImage imageWithContentsOfFile:imgPath];
            if (image != nil) {
                chalkin_present_share_items(@[image], [exportsDir stringByAppendingPathComponent:@".share_ready"]);
            }
        }
    }

    // 2. Check timelapse MP4 video export & share request
    NSString *vidReqPath = [exportsDir stringByAppendingPathComponent:@".video_request"];
    if ([fm fileExistsAtPath:vidReqPath]) {
        NSError *err = nil;
        NSString *content = [[NSString stringWithContentsOfFile:vidReqPath
                                                       encoding:NSUTF8StringEncoding
                                                          error:&err]
                             stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:vidReqPath error:nil];
        NSArray<NSString *> *lines = [content componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
        if (lines.count >= 2) {
            NSString *framesDir = [lines[0] copy];
            NSString *outMp4 = [lines[1] copy];
            int fps = (lines.count >= 3) ? [lines[2] intValue] : 12;
            NSString *music = (lines.count >= 4) ? [lines[3] copy] : @"";
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                @autoreleasepool {
                    BOOL ok = chalkin_export_and_share_video(framesDir, outMp4, fps, music);
                    chalkin_atomic_write_string([exportsDir stringByAppendingPathComponent:@".video_ready"], ok ? @"OK\n" : @"ERR\n");
                }
            });
        }
    }

    // 2b. Fast (120 Hz) or calm (60 Hz) drawing
    NSString *rateReqPath = [exportsDir stringByAppendingPathComponent:@".display_rate_request"];
    if ([fm fileExistsAtPath:rateReqPath]) {
        NSString *fast = [NSString stringWithContentsOfFile:rateReqPath encoding:NSUTF8StringEncoding error:nil];
        [fm removeItemAtPath:rateReqPath error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            s_fast_display = ![fast hasPrefix:@"0"];
            chalkin_apply_display_rate();
        });
    }

    // 3. Check photo picker request ("library" or "camera")
    NSString *pickReqPath = [exportsDir stringByAppendingPathComponent:@".photo_pick_request"];
    if ([fm fileExistsAtPath:pickReqPath]) {
        NSString *source = [[NSString stringWithContentsOfFile:pickReqPath
                                                      encoding:NSUTF8StringEncoding
                                                         error:nil]
                            stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:pickReqPath error:nil];
        if (source.length > 0) {
            chalkin_present_photo_picker(source, exportsDir);
        }
    }

    // 4. Check custom photo segmentation build request (JSON)
    NSString *buildReqPath = [exportsDir stringByAppendingPathComponent:@".photo_build_request"];
    if ([fm fileExistsAtPath:buildReqPath]) {
        NSData *jsonData = [NSData dataWithContentsOfFile:buildReqPath];
        [fm removeItemAtPath:buildReqPath error:nil];
        if (jsonData != nil) {
            NSDictionary *req = [NSJSONSerialization JSONObjectWithData:jsonData options:0 error:nil];
            if ([req isKindOfClass:[NSDictionary class]]) {
                dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                    NSString *errMsg = nil;
                    BOOL ok = chalkin_build_custom_canvas(
                        req[@"src_path"] ?: @"",
                        req[@"out_dir"] ?: @"",
                        req[@"canvas_id"] ?: @"custom_photo",
                        req[@"title"] ?: @"My Photo",
                        req[@"difficulty"] ?: @"Relaxing",
                        [req[@"crop_x"] doubleValue],
                        [req[@"crop_y"] doubleValue],
                        [req[@"crop_w"] doubleValue],
                        [req[@"crop_h"] doubleValue],
                        [req[@"target_colors"] intValue],
                        [req[@"max_regions"] intValue],
                        &errMsg
                    );
                    NSString *readyPath = [exportsDir stringByAppendingPathComponent:@".photo_build_ready"];
                    if (ok) {
                        chalkin_atomic_write_string(readyPath, [NSString stringWithFormat:@"OK\n%@\n", req[@"out_dir"] ?: @""]);
                    } else {
                        chalkin_atomic_write_string(readyPath, [NSString stringWithFormat:@"ERR\n%@\n", errMsg ?: @"Segmentation failed."]);
                    }
                });
            }
        }
    }

    // 5. Check haptic feedback request
    NSString *hapticReqPath = [exportsDir stringByAppendingPathComponent:@".haptic_request"];
    if ([fm fileExistsAtPath:hapticReqPath]) {
        NSString *kind = [[NSString stringWithContentsOfFile:hapticReqPath
                                                    encoding:NSUTF8StringEncoding
                                                       error:nil]
                          stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:hapticReqPath error:nil];
        if (kind.length > 0) {
            chalkin_trigger_haptic(kind);
        }
    }

    // 6. Check bottom edge-gesture deferral request ("1" or "0")
    NSString *edgeReqPath = [exportsDir stringByAppendingPathComponent:@".edge_defer_request"];
    if ([fm fileExistsAtPath:edgeReqPath]) {
        NSString *flag = [[NSString stringWithContentsOfFile:edgeReqPath
                                                    encoding:NSUTF8StringEncoding
                                                       error:nil]
                          stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:edgeReqPath error:nil];
        chalkin_set_edge_defer([flag isEqualToString:@"1"]);
    }

    // 7. Check App Store review prompt request
    NSString *reviewReqPath = [exportsDir stringByAppendingPathComponent:@".review_request"];
    if ([fm fileExistsAtPath:reviewReqPath]) {
        [fm removeItemAtPath:reviewReqPath error:nil];
        chalkin_request_review();
    }

    // 8. Check StoreKit 2 product fetch request (JSON array of SKUs)
    NSString *iapFetchReqPath = [exportsDir stringByAppendingPathComponent:@".iap_fetch_request"];
    if ([fm fileExistsAtPath:iapFetchReqPath]) {
        NSString *skusJson = [[NSString stringWithContentsOfFile:iapFetchReqPath
                                                        encoding:NSUTF8StringEncoding
                                                           error:nil]
                              stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:iapFetchReqPath error:nil];
        if (skusJson.length > 0) {
            chalkin_sk_fetch_products(skusJson.UTF8String, exportsDir.UTF8String);
        }
    }

    // 9. Check StoreKit 2 purchase request (SKU string)
    NSString *iapPurchaseReqPath = [exportsDir stringByAppendingPathComponent:@".iap_purchase_request"];
    if ([fm fileExistsAtPath:iapPurchaseReqPath]) {
        NSString *sku = [[NSString stringWithContentsOfFile:iapPurchaseReqPath
                                                   encoding:NSUTF8StringEncoding
                                                      error:nil]
                         stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:iapPurchaseReqPath error:nil];
        if (sku.length > 0) {
            chalkin_sk_purchase(sku.UTF8String, exportsDir.UTF8String);
        }
    }

    // 10. Check StoreKit 2 restore purchases request
    NSString *iapRestoreReqPath = [exportsDir stringByAppendingPathComponent:@".iap_restore_request"];
    if ([fm fileExistsAtPath:iapRestoreReqPath]) {
        [fm removeItemAtPath:iapRestoreReqPath error:nil];
        chalkin_sk_restore(exportsDir.UTF8String);
    }

    // 11. Check On-Demand Resource (ODR) pack download request ("<pack_id>\n<dest_dir>")
    NSString *odrReqPath = [exportsDir stringByAppendingPathComponent:@".odr_request"];
    if ([fm fileExistsAtPath:odrReqPath]) {
        NSString *content = [[NSString stringWithContentsOfFile:odrReqPath
                                                      encoding:NSUTF8StringEncoding
                                                         error:nil]
                             stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:odrReqPath error:nil];
        NSArray<NSString *> *lines = [content componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
        if (lines.count >= 2) {
            NSString *packId = [lines[0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSString *destDir = [lines[1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (packId.length > 0 && destDir.length > 0) {
                chalkin_fetch_odr_pack(packId, destDir, exportsDir);
            }
        }
    }

    // 12. Grant ledger: read the Keychain + iCloud copies (sent once at launch)
    NSString *grantReadReqPath = [exportsDir stringByAppendingPathComponent:@".grant_ledger_read_request"];
    if ([fm fileExistsAtPath:grantReadReqPath]) {
        [fm removeItemAtPath:grantReadReqPath error:nil];
        chalkin_grants_read(exportsDir.UTF8String);
    }

    // 13. Grant ledger: merge Godot's ledger JSON into the Keychain + iCloud copies
    NSString *grantWriteReqPath = [exportsDir stringByAppendingPathComponent:@".grant_ledger_write_request"];
    if ([fm fileExistsAtPath:grantWriteReqPath]) {
        NSString *ledgerJson = [[NSString stringWithContentsOfFile:grantWriteReqPath
                                                          encoding:NSUTF8StringEncoding
                                                             error:nil]
                                stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [fm removeItemAtPath:grantWriteReqPath error:nil];
        if (ledgerJson.length > 0) {
            chalkin_grants_write(ledgerJson.UTF8String, exportsDir.UTF8String);
        }
    }

    // 14. Painting reminders
    chalkin_notify_check_request(exportsDir);
}

static void chalkin_start_dir_watcher(void);

/// The exports folder was deleted or renamed (e.g. GameState.reset_all_progress
/// wipes user://exports and recreates it): watch the new folder, or no request
/// would ever be seen again until relaunch. Runs on s_watch_queue.
static void chalkin_restart_dir_watcher_later(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), s_watch_queue, ^{
        if (s_dir_watcher == nil && s_exports_dir != nil) {
            chalkin_start_dir_watcher();
        }
    });
}

/// Runs on s_watch_queue (or before it is used, from init).
static void chalkin_start_dir_watcher(void) {
    NSString *exportsDir = s_exports_dir;
    [[NSFileManager defaultManager] createDirectoryAtPath:exportsDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    int fd = open(exportsDir.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) {
        chalkin_restart_dir_watcher_later();
        return;
    }
    const unsigned long goneMask = DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE;
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | goneMask, s_watch_queue);
    if (src == nil) {
        close(fd);
        return;
    }
    dispatch_source_set_event_handler(src, ^{
        unsigned long flags = dispatch_source_get_data(src);
        if ((flags & goneMask) != 0) {
            dispatch_source_cancel(src);
            if (s_dir_watcher == src) {
                s_dir_watcher = nil;
            }
            chalkin_restart_dir_watcher_later();
            return;
        }
        chalkin_check_share_request(exportsDir);
    });
    dispatch_source_set_cancel_handler(src, ^{
        close(fd);
    });
    s_dir_watcher = src;
    dispatch_resume(src);
    // Pick up anything written while no watcher was armed.
    dispatch_async(s_watch_queue, ^{
        chalkin_check_share_request(exportsDir);
    });
}

void chalkin_share_init(void) {
    if (s_watch_queue != nil) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        chalkin_ensure_edge_swizzle();
    });
    NSArray<NSString *> *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    if (docs.count == 0) {
        return;
    }
    NSString *exportsDir = [docs.firstObject stringByAppendingPathComponent:@"exports"];
    [[NSFileManager defaultManager] createDirectoryAtPath:exportsDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    chalkin_sk_start(exportsDir.UTF8String);
    s_exports_dir = [exportsDir copy];
    chalkin_notify_start(exportsDir);
    dispatch_async(dispatch_get_main_queue(), ^{
        chalkin_watch_system_state();
    });
    s_watch_queue = dispatch_queue_create("com.omergruia.chalkin.exports_watch", DISPATCH_QUEUE_SERIAL);
    dispatch_async(s_watch_queue, ^{
        chalkin_start_dir_watcher();
    });
}

void chalkin_share_deinit(void) {
    if (s_watch_queue != nil) {
        dispatch_sync(s_watch_queue, ^{
            s_exports_dir = nil;
            if (s_dir_watcher != nil) {
                dispatch_source_cancel(s_dir_watcher);
                s_dir_watcher = nil;
            }
        });
    }
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    for (id observer in s_system_observers) {
        [nc removeObserver:observer];
    }
    s_system_observers = nil;
    if (s_haptic_bg_observer != nil) {
        [nc removeObserver:s_haptic_bg_observer];
        s_haptic_bg_observer = nil;
    }
    if (s_haptic_mem_observer != nil) {
        [nc removeObserver:s_haptic_mem_observer];
        s_haptic_mem_observer = nil;
    }
    chalkin_release_haptic_engine();
    chalkin_grants_stop();
}
