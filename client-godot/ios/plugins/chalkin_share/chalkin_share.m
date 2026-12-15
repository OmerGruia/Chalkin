#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreGraphics/CoreGraphics.h>

static dispatch_source_t s_dir_watcher = nil;
static int s_dir_fd = -1;

static UIViewController *chalkin_top_view_controller(void) {
    UIWindow *keyWindow = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            for (UIWindow *w in windowScene.windows) {
                if (w.isKeyWindow) {
                    keyWindow = w;
                    break;
                }
            }
            if (keyWindow != nil) break;
        }
    }
    UIViewController *vc = keyWindow.rootViewController;
    while (vc.presentedViewController != nil) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static void chalkin_present_share_items(NSArray *items) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *topVC = chalkin_top_view_controller();
        if (topVC == nil) {
            return;
        }
        UIActivityViewController *activityVC = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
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

static CVPixelBufferRef chalkin_pixel_buffer_from_image(CGImageRef cgImg, size_t width, size_t height) {
    NSDictionary *attrs = @{
        (id)kCVPixelBufferCGImageCompatibilityKey: @YES,
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES
    };
    CVPixelBufferRef pxBuf = NULL;
    CVReturn status = CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32ARGB, (__bridge CFDictionaryRef)attrs, &pxBuf);
    if (status != kCVReturnSuccess || pxBuf == NULL) {
        return NULL;
    }
    CVPixelBufferLockBaseAddress(pxBuf, 0);
    void *pxData = CVPixelBufferGetBaseAddress(pxBuf);
    CGColorSpaceRef rgbColorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pxData, width, height, 8, CVPixelBufferGetBytesPerRow(pxBuf), rgbColorSpace, (CGBitmapInfo)kCGImageAlphaNoneSkipFirst);
    if (ctx != NULL) {
        CGContextDrawImage(ctx, CGRectMake(0, 0, width, height), cgImg);
        CGContextRelease(ctx);
    }
    CGColorSpaceRelease(rgbColorSpace);
    CVPixelBufferUnlockBaseAddress(pxBuf, 0);
    return pxBuf;
}

static void chalkin_export_and_share_video(NSString *framesDir, NSString *outMp4Path, int fps) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSString *> *rawFiles = [fm contentsOfDirectoryAtPath:framesDir error:nil];
    if (rawFiles.count == 0) {
        return;
    }
    NSMutableArray<NSString *> *pngs = [NSMutableArray array];
    for (NSString *name in rawFiles) {
        if ([name.pathExtension.lowercaseString isEqualToString:@"png"]) {
            [pngs addObject:name];
        }
    }
    if (pngs.count == 0) {
        return;
    }
    [pngs sortUsingSelector:@selector(localizedStandardCompare:)];

    UIImage *firstImg = [UIImage imageWithContentsOfFile:[framesDir stringByAppendingPathComponent:pngs.firstObject]];
    if (firstImg == nil || firstImg.CGImage == NULL) {
        return;
    }
    size_t width = (CGImageGetWidth(firstImg.CGImage) / 2) * 2;
    size_t height = (CGImageGetHeight(firstImg.CGImage) / 2) * 2;
    if (width < 64 || height < 64) {
        return;
    }

    [fm removeItemAtPath:outMp4Path error:nil];
    NSURL *outURL = [NSURL fileURLWithPath:outMp4Path];
    NSError *err = nil;
    AVAssetWriter *writer = [[AVAssetWriter alloc] initWithURL:outURL fileType:AVFileTypeMPEG4 error:&err];
    if (err != nil || writer == nil) {
        return;
    }

    NSDictionary *videoSettings = @{
        AVVideoCodecKey: AVVideoCodecTypeH264,
        AVVideoWidthKey: @(width),
        AVVideoHeightKey: @(height)
    };
    AVAssetWriterInput *writerInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:videoSettings];
    writerInput.expectsMediaDataInRealTime = NO;

    NSDictionary *bufAttrs = @{
        (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32ARGB),
        (id)kCVPixelBufferWidthKey: @(width),
        (id)kCVPixelBufferHeightKey: @(height)
    };
    AVAssetWriterInputPixelBufferAdaptor *adaptor =
        [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:writerInput
                                                                         sourcePixelBufferAttributes:bufAttrs];
    if (![writer canAddInput:writerInput]) {
        return;
    }
    [writer addInput:writerInput];
    if (![writer startWriting]) {
        return;
    }
    [writer startSessionAtSourceTime:kCMTimeZero];

    int32_t safeFps = (fps >= 6 && fps <= 30) ? fps : 12;
    for (NSUInteger i = 0; i < pngs.count; i++) {
        @autoreleasepool {
            int waitTries = 0;
            while (!writerInput.readyForMoreMediaData && writer.status == AVAssetWriterStatusWriting && waitTries < 600) {
                [NSThread sleepForTimeInterval:0.005];
                waitTries++;
            }
            if (writer.status != AVAssetWriterStatusWriting || !writerInput.readyForMoreMediaData) {
                [writer cancelWriting];
                return;
            }
            NSString *framePath = [framesDir stringByAppendingPathComponent:pngs[i]];
            UIImage *img = [UIImage imageWithContentsOfFile:framePath];
            if (img == nil || img.CGImage == NULL) {
                continue;
            }
            CVPixelBufferRef pxBuf = chalkin_pixel_buffer_from_image(img.CGImage, width, height);
            if (pxBuf != NULL) {
                CMTime pts = CMTimeMake((int64_t)i, safeFps);
                [adaptor appendPixelBuffer:pxBuf withPresentationTime:pts];
                CVPixelBufferRelease(pxBuf);
            }
        }
    }

    [writerInput markAsFinished];
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    [writer finishWritingWithCompletionHandler:^{
        dispatch_semaphore_signal(sem);
    }];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));

    if (writer.status == AVAssetWriterStatusCompleted && [fm fileExistsAtPath:outMp4Path]) {
        chalkin_present_share_items(@[outURL]);
    }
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
                chalkin_present_share_items(@[image]);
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
            NSString *framesDir = lines[0];
            NSString *outMp4 = lines[1];
            int fps = (lines.count >= 3) ? [lines[2] intValue] : 12;
            chalkin_export_and_share_video(framesDir, outMp4, fps);
        }
    }
}

void chalkin_share_init(void) {
    if (s_dir_watcher != nil) {
        return;
    }
    NSArray<NSString *> *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    if (docs.count == 0) {
        return;
    }
    NSString *exportsDir = [docs.firstObject stringByAppendingPathComponent:@"exports"];
    [[NSFileManager defaultManager] createDirectoryAtPath:exportsDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    s_dir_fd = open(exportsDir.fileSystemRepresentation, O_EVTONLY);
    if (s_dir_fd < 0) {
        return;
    }
    dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
    s_dir_watcher = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)s_dir_fd, DISPATCH_VNODE_WRITE, q);
    if (s_dir_watcher == nil) {
        close(s_dir_fd);
        s_dir_fd = -1;
        return;
    }
    dispatch_source_set_event_handler(s_dir_watcher, ^{
        chalkin_check_share_request(exportsDir);
    });
    int fd_copy = s_dir_fd;
    dispatch_source_set_cancel_handler(s_dir_watcher, ^{
        if (fd_copy >= 0) {
            close(fd_copy);
        }
    });
    dispatch_resume(s_dir_watcher);
}

void chalkin_share_deinit(void) {
    if (s_dir_watcher != nil) {
        dispatch_source_cancel(s_dir_watcher);
        s_dir_watcher = nil;
        s_dir_fd = -1;
    }
}
