#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreGraphics/CoreGraphics.h>
#import "chalkin_photo_seg.h"

static dispatch_source_t s_dir_watcher = nil;
static int s_dir_fd = -1;
static UIViewController *chalkin_top_view_controller(void);

static void chalkin_atomic_write_string(NSString *path, NSString *content) {
    NSString *tmpPath = [path stringByAppendingString:@".tmp"];
    [content writeToFile:tmpPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:path error:nil];
    [fm moveItemAtPath:tmpPath toPath:path error:nil];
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
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:target format:fmt];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull ctx) {
        [img drawInRect:CGRectMake(0, 0, target.width, target.height)];
    }];
}

@interface ChalkinPhotoPickerBridge : NSObject <PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic, copy) NSString *exportsDir;
@end

static ChalkinPhotoPickerBridge *s_picker_bridge = nil;

@implementation ChalkinPhotoPickerBridge

- (void)finishWithImage:(UIImage *)img {
    NSString *readyPath = [self.exportsDir stringByAppendingPathComponent:@".photo_pick_ready"];
    if (img == nil) {
        chalkin_atomic_write_string(readyPath, @"CANCEL\n");
        s_picker_bridge = nil;
        return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @autoreleasepool {
            UIImage *clean = chalkin_downscale_oriented_image(img, 1600.0);
            NSString *previewPath = [self.exportsDir stringByAppendingPathComponent:@".photo_preview.jpg"];
            NSData *jpg = UIImageJPEGRepresentation(clean, 0.90);
            if (jpg != nil && [jpg writeToFile:previewPath atomically:YES]) {
                chalkin_atomic_write_string(readyPath, [NSString stringWithFormat:@"OK\n%@\n", previewPath]);
            } else {
                chalkin_atomic_write_string(readyPath, @"ERR\nCould not save preview photo.\n");
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                s_picker_bridge = nil;
            });
        }
    });
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (results.count == 0) {
        [self finishWithImage:nil];
        return;
    }
    NSItemProvider *provider = results.firstObject.itemProvider;
    if ([provider canLoadObjectOfClass:[UIImage class]]) {
        [provider loadObjectOfClass:[UIImage class] completionHandler:^(__kindof id<NSItemProviderReading> _Nullable object, NSError * _Nullable error) {
            UIImage *img = [object isKindOfClass:[UIImage class]] ? (UIImage *)object : nil;
            [self finishWithImage:img];
        }];
    } else {
        [self finishWithImage:nil];
    }
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey, id> *)info {
    [picker dismissViewControllerAnimated:YES completion:nil];
    UIImage *img = info[UIImagePickerControllerOriginalImage];
    [self finishWithImage:img];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
    [self finishWithImage:nil];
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
