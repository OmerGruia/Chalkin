#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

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

static void chalkin_check_share_request(NSString *exportsDir) {
    NSString *reqPath = [exportsDir stringByAppendingPathComponent:@".share_request"];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:reqPath]) {
        return;
    }
    NSError *err = nil;
    NSString *imgPath = [[NSString stringWithContentsOfFile:reqPath
                                                   encoding:NSUTF8StringEncoding
                                                      error:&err]
                         stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [fm removeItemAtPath:reqPath error:nil];
    if (imgPath.length == 0 || ![fm fileExistsAtPath:imgPath]) {
        return;
    }
    UIImage *image = [UIImage imageWithContentsOfFile:imgPath];
    if (image == nil) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *topVC = chalkin_top_view_controller();
        if (topVC == nil) {
            return;
        }
        UIActivityViewController *activityVC = [[UIActivityViewController alloc] initWithActivityItems:@[image] applicationActivities:nil];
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
