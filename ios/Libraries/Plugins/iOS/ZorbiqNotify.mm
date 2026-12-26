#import <UserNotifications/UserNotifications.h>

// Yerel bildirimler: izin iste, zamanla, temizle. Ana kopya: lockie/Tools/paylas.
extern "C" void ZorbiqNotify_Request()
{
    [[UNUserNotificationCenter currentNotificationCenter]
        requestAuthorizationWithOptions:(UNAuthorizationOptionAlert | UNAuthorizationOptionSound)
        completionHandler:^(BOOL granted, NSError * _Nullable error) {}];
}

extern "C" void ZorbiqNotify_Schedule(const char* ident, const char* title, const char* body, double seconds)
{
    if (seconds < 1) seconds = 1;
    UNMutableNotificationContent *c = [[UNMutableNotificationContent alloc] init];
    c.title = [NSString stringWithUTF8String:title];
    c.body = [NSString stringWithUTF8String:body];
    c.sound = [UNNotificationSound defaultSound];
    UNTimeIntervalNotificationTrigger *t = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:seconds repeats:NO];
    UNNotificationRequest *r = [UNNotificationRequest requestWithIdentifier:[NSString stringWithUTF8String:ident] content:c trigger:t];
    [[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:r withCompletionHandler:nil];
}

extern "C" void ZorbiqNotify_Clear()
{
    [[UNUserNotificationCenter currentNotificationCenter] removeAllPendingNotificationRequests];
    [[UNUserNotificationCenter currentNotificationCenter] removeAllDeliveredNotifications];
}
