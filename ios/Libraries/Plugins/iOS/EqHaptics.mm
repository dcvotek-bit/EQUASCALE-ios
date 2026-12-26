#import <UIKit/UIKit.h>

// EquaScale dokunsal geri bildirim: 0 = hafif, 1 = orta, 2 = başarı.
extern "C" void EqHaptic(int style)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        if (style == 2) {
            UINotificationFeedbackGenerator *g = [[UINotificationFeedbackGenerator alloc] init];
            [g notificationOccurred:UINotificationFeedbackTypeSuccess];
        } else {
            UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc]
                initWithStyle:(style == 1 ? UIImpactFeedbackStyleMedium : UIImpactFeedbackStyleLight)];
            [g impactOccurred];
        }
    });
}
