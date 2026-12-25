// Notifications an app asks for: permission, waiting ones, and those that come while it is open.
#import <Foundation/Foundation.h>
@class UNNotificationRequest, UNNotification;
@interface UNUserNotificationCenter : NSObject
+ (id)currentNotificationCenter; - (void)setDelegate:(id)d; - (id)delegate; - (void)requestAuthorizationWithOptions:(unsigned long)o completionHandler:(void (^)(BOOL, id))h;
- (void)getNotificationSettingsWithCompletionHandler:(void (^)(id))h; - (void)addNotificationRequest:(id)r withCompletionHandler:(void (^)(id))h; - (void)getPendingNotificationRequestsWithCompletionHandler:(void (^)(id))h; - (void)getDeliveredNotificationsWithCompletionHandler:(void (^)(id))h; - (void)removePendingNotificationRequestsWithIdentifiers:(id)a;
@end
@interface UNMutableNotificationContent : NSObject - (void)setTitle:(id)t; - (id)title; - (id)body; - (id)badge; - (id)copy; - (long)interruptionLevel; @end
@interface UNNotificationRequest : NSObject + (id)requestWithIdentifier:(id)i content:(id)c trigger:(id)t; - (id)identifier; - (id)content; - (id)trigger; @end
@interface UNTimeIntervalNotificationTrigger : NSObject + (id)triggerWithTimeInterval:(double)s repeats:(BOOL)r; @end
@interface UNNotification : NSObject - (UNNotificationRequest *)request; @end
@interface UNNotificationSettings : NSObject - (long)authorizationStatus; - (long)alertSetting; @end
@interface Boss : NSObject @end
@implementation Boss
- (void)userNotificationCenter:(id)c willPresentNotification:(UNNotification *)n withCompletionHandler:(void (^)(unsigned long))h { printf("told %s\n", [[[n request] identifier] UTF8String]); h([[[n request] identifier] isEqual:@"quiet"] ? 0 : 16); }
@end
static void wait_for(double s) { [NSThread sleepForTimeInterval:0]; [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
int main(void) {
    @autoreleasepool {
        UNUserNotificationCenter *c = [UNUserNotificationCenter currentNotificationCenter]; Boss *b = [[Boss alloc] init]; [c setDelegate:b]; @autoreleasepool { printf("%d %d\n", [c delegate] == b, c == [UNUserNotificationCenter currentNotificationCenter]); }
        UNMutableNotificationContent *m = [[UNMutableNotificationContent alloc] init]; printf("'%s' '%s' %d %ld\n", [[m title] UTF8String], [[m body] UTF8String], [m badge] == nil, [m interruptionLevel]); [m setTitle:@"Hello"];
        [c getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *s) { printf("status %ld %ld\n", [s authorizationStatus], [s alertSetting]); }]; wait_for(0.1);
        UNNotificationRequest *(^want)(id, double, BOOL) = ^(id name, double s, BOOL again) { return [UNNotificationRequest requestWithIdentifier:name content:m trigger:[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:s repeats:again]]; };
        [c addNotificationRequest:want(@"early", 1, NO) withCompletionHandler:^(id e) { printf("dropped %d\n", e == nil); }]; wait_for(0.1);
        [c requestAuthorizationWithOptions:7 completionHandler:^(BOOL yes, id e) { printf("allowed %d %d\n", yes, e == nil); }]; [c getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *s) { printf("status %ld %ld\n", [s authorizationStatus], [s alertSetting]); }]; wait_for(0.1);
        for (id name in [NSArray arrayWithObjects:@"one", @"quiet", @"gone", nil]) [c addNotificationRequest:want(name, 2, NO) withCompletionHandler:nil]; [c addNotificationRequest:want(@"every", 60, YES) withCompletionHandler:^(id e) { printf("added %d\n", e == nil); }];
        [c removePendingNotificationRequestsWithIdentifiers:[NSArray arrayWithObject:@"gone"]]; [m setTitle:@"Changed"];
        [c getPendingNotificationRequestsWithCompletionHandler:^(NSArray *a) { printf("waiting %ld '%s'\n", (long)[a count], [[[[a objectAtIndex:0] content] title] UTF8String]); }]; wait_for(130);
        [c getPendingNotificationRequestsWithCompletionHandler:^(NSArray *a) { printf("waiting %ld\n", (long)[a count]); }]; [c getDeliveredNotificationsWithCompletionHandler:^(NSArray *a) { printf("delivered %ld\n", (long)[a count]); }]; wait_for(0.1);
        [b release]; printf("%d\n", [c delegate] == nil); wait_for(60); printf("end\n");
    }
    return 0;
}
