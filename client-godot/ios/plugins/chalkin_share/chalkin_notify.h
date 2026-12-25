// Painting reminders: local notifications only. Nothing leaves the device and there is no
// push token. Requests and replies are files in the exports folder, like the rest of the plugin:
//   .notify_request  {"ask": true}  or  {"items": [{id, title, body, date, hour, minute, image, open}]}
//   .notify_status   granted | refused (just now) | denied (earlier)
//   .notify_tap      the "open" value of the reminder that was tapped
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
__asm__(".linker_option \"-framework\", \"UserNotifications\"");

static NSString *const kChalkinReminderPrefix = @"chalkin.reminder.";
static NSString *s_notify_dir = nil;
static NSString *s_notify_tapped = nil;

static void chalkin_notify_write(NSString *name, NSString *text) {
    [text writeToFile:[s_notify_dir stringByAppendingPathComponent:name] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static void chalkin_notify_flush_tap(void) {
    @synchronized([NSFileManager class]) {
        if (s_notify_dir != nil && s_notify_tapped != nil) {
            chalkin_notify_write(@".notify_tap", s_notify_tapped);
            s_notify_tapped = nil;
        }
    }
}

@interface ChalkinNotifyDelegate : NSObject <UNUserNotificationCenterDelegate>
@end

@implementation ChalkinNotifyDelegate
- (void)userNotificationCenter:(UNUserNotificationCenter *)center
       willPresentNotification:(UNNotification *)notification
         withCompletionHandler:(void (^)(UNNotificationPresentationOptions))done {
    done(UNNotificationPresentationOptionNone); // already painting
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center
    didReceiveNotificationResponse:(UNNotificationResponse *)response
             withCompletionHandler:(void (^)(void))done {
    NSString *open = response.notification.request.content.userInfo[@"open"];
    if ([response.actionIdentifier isEqualToString:UNNotificationDefaultActionIdentifier] && [open isKindOfClass:[NSString class]]) {
        @synchronized([NSFileManager class]) {
            s_notify_tapped = [open copy];
        }
        chalkin_notify_flush_tap();
    }
    done();
}
@end

static ChalkinNotifyDelegate *s_notify_delegate = nil;

// iOS hands over the tap that launched the app only if the delegate is set before launching
// ends, which is before the engine starts this plugin.
__attribute__((constructor)) static void chalkin_notify_install(void) {
    @autoreleasepool {
        s_notify_delegate = [ChalkinNotifyDelegate new];
        [UNUserNotificationCenter currentNotificationCenter].delegate = s_notify_delegate;
    }
}

static void chalkin_notify_start(NSString *exportsDir) {
    s_notify_dir = [exportsDir copy];
    chalkin_notify_flush_tap();
}

static void chalkin_notify_ask(void) {
    UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
    [center getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        if (settings.authorizationStatus != UNAuthorizationStatusNotDetermined) {
            chalkin_notify_write(@".notify_status", settings.authorizationStatus == UNAuthorizationStatusDenied ? @"denied" : @"granted");
            return;
        }
        // No sound and no badge: a reminder is only a quiet banner.
        [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert completionHandler:^(BOOL granted, NSError *error) {
            chalkin_notify_write(@".notify_status", granted ? @"granted" : @"refused");
        }];
    }];
}

static UNNotificationRequest *chalkin_notify_make(NSDictionary *item) {
    NSString *(^text)(NSString *) = ^NSString *(NSString *key) {
        id v = item[key];
        return [v isKindOfClass:[NSString class]] ? v : @"";
    };
    NSArray<NSString *> *day = [text(@"date") componentsSeparatedByString:@"-"];
    if (day.count != 3 || text(@"id").length == 0) return nil;
    UNMutableNotificationContent *content = [UNMutableNotificationContent new];
    content.title = text(@"title");
    content.body = text(@"body");
    content.userInfo = @{@"open": text(@"open")};
    content.threadIdentifier = @"reminders";
    NSString *image = text(@"image");
    if (image.length > 0) {
        // iOS moves the file it is given into its own storage, so hand it a copy.
        NSString *copy = [NSTemporaryDirectory() stringByAppendingPathComponent:
                          [NSString stringWithFormat:@"%@.%@", NSUUID.UUID.UUIDString, image.pathExtension]];
        if ([[NSFileManager defaultManager] copyItemAtPath:image toPath:copy error:nil]) {
            UNNotificationAttachment *art = [UNNotificationAttachment attachmentWithIdentifier:@"art" URL:[NSURL fileURLWithPath:copy] options:nil error:nil];
            if (art != nil) content.attachments = @[art];
            else [[NSFileManager defaultManager] removeItemAtPath:copy error:nil];
        }
    }
    NSDateComponents *when = [NSDateComponents new];
    when.year = day[0].integerValue;
    when.month = day[1].integerValue;
    when.day = day[2].integerValue;
    when.hour = [item[@"hour"] integerValue];
    when.minute = [item[@"minute"] integerValue];
    // Calendar time: still 19:30 after a flight or a clock change.
    return [UNNotificationRequest requestWithIdentifier:[kChalkinReminderPrefix stringByAppendingString:text(@"id")]
                                                content:content
                                                trigger:[UNCalendarNotificationTrigger triggerWithDateMatchingComponents:when repeats:NO]];
}

/// Replaces every waiting reminder. The app is usually on its way to the background here, so
/// it asks iOS for the moment it needs to finish.
static void chalkin_notify_schedule(NSArray *items) {
    UIApplication *app = [UIApplication sharedApplication];
    __block UIBackgroundTaskIdentifier task = UIBackgroundTaskInvalid;
    void (^finish)(void) = ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (task != UIBackgroundTaskInvalid) {
                [app endBackgroundTask:task];
                task = UIBackgroundTaskInvalid;
            }
        });
    };
    task = [app beginBackgroundTaskWithName:@"reminders" expirationHandler:finish];
    UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
    // Only reminders are ever sent, so all of them can go.
    [center removeAllPendingNotificationRequests];
    [center removeAllDeliveredNotifications];
    if (items.count == 0) {
        finish();
        return;
    }
    [center getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        if (settings.authorizationStatus == UNAuthorizationStatusDenied || settings.authorizationStatus == UNAuthorizationStatusNotDetermined) {
            chalkin_notify_write(@".notify_status", @"denied");
            finish();
            return;
        }
        dispatch_group_t group = dispatch_group_create();
        for (NSDictionary *item in items) {
            UNNotificationRequest *req = [item isKindOfClass:[NSDictionary class]] ? chalkin_notify_make(item) : nil;
            if (req == nil) continue;
            dispatch_group_enter(group);
            [center addNotificationRequest:req withCompletionHandler:^(NSError *error) {
                if (error != nil) NSLog(@"[Chalkin] reminder not scheduled: %@", error);
                dispatch_group_leave(group);
            }];
        }
        dispatch_group_notify(group, dispatch_get_main_queue(), finish);
    }];
}

static void chalkin_notify_check_request(NSString *exportsDir) {
    NSString *path = [exportsDir stringByAppendingPathComponent:@".notify_request"];
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (data == nil) return;
    [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    NSDictionary *req = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![req isKindOfClass:[NSDictionary class]]) return;
    if ([req[@"ask"] boolValue]) {
        chalkin_notify_ask();
    } else if ([req[@"items"] isKindOfClass:[NSArray class]]) {
        chalkin_notify_schedule(req[@"items"]);
    }
}
