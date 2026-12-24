// Turns the timelapse pictures into one H.264 film, with music when there is a track.
// Header-only and free of UIKit, so it also builds and runs in a Mac test
// (scripts/test_video_encoder.sh).
//
// framesDir holds the pictures plus an optional frames.txt: one line per picture,
// "<file name> <how many film frames it stays>". Without it every picture stays one frame.
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

static CGImageRef chalkin_video_load_image(NSString *path) CF_RETURNS_RETAINED {
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
    if (src == NULL) return NULL;
    CGImageRef img = CGImageSourceCreateImageAtIndex(src, 0, NULL);
    CFRelease(src);
    return img;
}

/// [[file name, frame count], ...] in playing order.
static NSArray<NSArray *> *chalkin_video_frame_list(NSString *framesDir) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSArray *> *out = [NSMutableArray array];
    NSString *list = [NSString stringWithContentsOfFile:[framesDir stringByAppendingPathComponent:@"frames.txt"]
                                               encoding:NSUTF8StringEncoding error:nil];
    for (NSString *line in [list componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSArray<NSString *> *parts = [line componentsSeparatedByString:@" "];
        if (parts.count == 2 && [fm fileExistsAtPath:[framesDir stringByAppendingPathComponent:parts[0]]]) {
            [out addObject:@[parts[0], @(MAX(1, MIN(300, parts[1].intValue)))]];
        }
    }
    if (out.count > 0) return out;
    NSArray<NSString *> *names = [[fm contentsOfDirectoryAtPath:framesDir error:nil]
        sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
    for (NSString *name in names) {
        NSString *ext = name.pathExtension.lowercaseString;
        if ([ext isEqualToString:@"png"] || [ext isEqualToString:@"jpg"]) {
            [out addObject:@[name, @1]];
        }
    }
    return out;
}

static BOOL chalkin_encode_video(NSString *framesDir, NSString *outPath, int fps, NSString *musicPath) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSArray *> *frames = chalkin_video_frame_list(framesDir);
    if (frames.count == 0) return NO;
    CGImageRef first = chalkin_video_load_image([framesDir stringByAppendingPathComponent:frames[0][0]]);
    if (first == NULL) return NO;
    size_t width = (CGImageGetWidth(first) / 2) * 2;
    size_t height = (CGImageGetHeight(first) / 2) * 2;
    CGImageRelease(first);
    if (width < 64 || height < 64) return NO;
    int32_t rate = (fps >= 6 && fps <= 60) ? fps : 30;

    [fm removeItemAtPath:outPath error:nil];
    NSError *err = nil;
    AVAssetWriter *writer = [[AVAssetWriter alloc] initWithURL:[NSURL fileURLWithPath:outPath] fileType:AVFileTypeMPEG4 error:&err];
    if (writer == nil || err != nil) return NO;
    writer.shouldOptimizeForNetworkUse = YES;
    AVAssetWriterInput *video = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:@{
        AVVideoCodecKey: AVVideoCodecTypeH264,
        AVVideoWidthKey: @(width),
        AVVideoHeightKey: @(height),
        AVVideoColorPropertiesKey: @{
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
        },
        AVVideoCompressionPropertiesKey: @{
            AVVideoAverageBitRateKey: @((NSInteger)(width * height * 6)),
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
        }
    }];
    video.expectsMediaDataInRealTime = NO;
    AVAssetWriterInputPixelBufferAdaptor *adaptor = [AVAssetWriterInputPixelBufferAdaptor
        assetWriterInputPixelBufferAdaptorWithAssetWriterInput:video
                                   sourcePixelBufferAttributes:@{
        (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
        (id)kCVPixelBufferWidthKey: @(width),
        (id)kCVPixelBufferHeightKey: @(height),
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES
    }];
    if (![writer canAddInput:video]) return NO;
    [writer addInput:video];

    // The music is already AAC: its packets are copied as they are. No track, or an
    // unreadable one: a silent film is still a film.
    AVAssetWriterInput *sound = nil;
    AVAssetReader *reader = nil;
    AVAssetReaderTrackOutput *packets = nil;
    if (musicPath.length > 0 && [fm fileExistsAtPath:musicPath]) {
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:musicPath] options:nil];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeAudio].firstObject;
#pragma clang diagnostic pop
        reader = track != nil ? [AVAssetReader assetReaderWithAsset:asset error:nil] : nil;
        if (reader != nil && track.formatDescriptions.count > 0) {
            packets = [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:track outputSettings:nil];
            AVAssetWriterInput *input = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio
                                                                           outputSettings:nil
                                                                         sourceFormatHint:(__bridge CMFormatDescriptionRef)track.formatDescriptions.firstObject];
            input.expectsMediaDataInRealTime = NO;
            if ([reader canAddOutput:packets] && [writer canAddInput:input]) {
                [reader addOutput:packets];
                if ([reader startReading]) {
                    [writer addInput:input];
                    sound = input;
                }
            }
        }
    }
    if (![writer startWriting]) return NO;
    [writer startSessionAtSourceTime:kCMTimeZero];

    __block CMSampleBufferRef next = sound != nil ? [packets copyNextSampleBuffer] : NULL;
    __block BOOL soundDone = sound == nil;
    // Sound up to `limit` seconds, as far as the writer takes it now.
    void (^feedSound)(double) = ^(double limit) {
        while (!soundDone && sound.readyForMoreMediaData) {
            if (next == NULL || CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(next)) >= limit) {
                if (next == NULL) {
                    [sound markAsFinished];
                    soundDone = YES;
                }
                return;
            }
            [sound appendSampleBuffer:next];
            CFRelease(next);
            next = [packets copyNextSampleBuffer];
        }
    };

    int64_t total = 0;
    for (NSArray *f in frames) total += [f[1] longLongValue];
    double length = (double)total / rate;
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    int64_t at = 0;
    BOOL ok = YES;
    for (NSArray *f in frames) {
        if (!ok) break;
        @autoreleasepool {
            CGImageRef img = chalkin_video_load_image([framesDir stringByAppendingPathComponent:f[0]]);
            int count = [f[1] intValue];
            CVPixelBufferRef px = NULL;
            if (img == NULL || adaptor.pixelBufferPool == nil ||
                CVPixelBufferPoolCreatePixelBuffer(NULL, adaptor.pixelBufferPool, &px) != kCVReturnSuccess) {
                if (img != NULL) CGImageRelease(img);
                ok = NO;
                break;
            }
            CVPixelBufferLockBaseAddress(px, 0);
            CGContextRef ctx = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(px), width, height, 8, CVPixelBufferGetBytesPerRow(px),
                                                     rgb, (CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
            if (ctx != NULL) {
                CGContextDrawImage(ctx, CGRectMake(0, 0, width, height), img);
                CGContextRelease(ctx);
            }
            CVPixelBufferUnlockBaseAddress(px, 0);
            CGImageRelease(img);
            for (int k = 0; k < count && ok; k++) {
                int tries = 0;
                feedSound((double)at / rate + 0.5);
                while (!video.readyForMoreMediaData && writer.status == AVAssetWriterStatusWriting && tries++ < 2000) {
                    // The writer may be waiting for sound before it takes more pictures.
                    feedSound(MIN(length, (double)at / rate + 1.0 + tries * 0.005));
                    [NSThread sleepForTimeInterval:0.005];
                }
                ok = video.readyForMoreMediaData && [adaptor appendPixelBuffer:px withPresentationTime:CMTimeMake(at, rate)];
                at++;
            }
            CVPixelBufferRelease(px);
        }
    }
    CGColorSpaceRelease(rgb);
    [video markAsFinished];
    for (int tries = 0; ok && !soundDone && tries < 1000; tries++) {
        feedSound(length);
        if (next != NULL && CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(next)) >= length) {
            [sound markAsFinished];
            soundDone = YES;
        } else if (!soundDone) {
            [NSThread sleepForTimeInterval:0.005];
        }
    }
    if (next != NULL) CFRelease(next);
    [reader cancelReading];
    if (!ok || writer.status != AVAssetWriterStatusWriting) {
        [writer cancelWriting];
        return NO;
    }
    [writer endSessionAtSourceTime:CMTimeMake(at, rate)];
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    [writer finishWritingWithCompletionHandler:^{ dispatch_semaphore_signal(sem); }];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)));
    return writer.status == AVAssetWriterStatusCompleted && [fm fileExistsAtPath:outPath];
}
