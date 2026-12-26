// Paylaşım menüsü: görsel + metin → UIActivityViewController. Ana kopya: lockie/Tools/paylas.
#import <UIKit/UIKit.h>

extern "C" UIViewController* UnityGetGLViewController();

extern "C" void ZorbiqShare_Image(const char* path, const char* text)
{
    NSString* p = path ? [NSString stringWithUTF8String:path] : @"";
    NSString* t = text ? [NSString stringWithUTF8String:text] : @"";
    dispatch_async(dispatch_get_main_queue(), ^{
        NSMutableArray* items = [NSMutableArray array];
        UIImage* img = p.length > 0 ? [UIImage imageWithContentsOfFile:p] : nil;
        if (img != nil) [items addObject:img];
        if (t.length > 0) [items addObject:t];
        UIViewController* root = UnityGetGLViewController();
        if (items.count == 0 || root == nil) return;
        UIActivityViewController* vc = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
        if (vc.popoverPresentationController != nil)   // iPad: kaynak verilmezse uygulama çöker
        {
            vc.popoverPresentationController.sourceView = root.view;
            vc.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(root.view.bounds), CGRectGetMidY(root.view.bounds), 1, 1);
            vc.popoverPresentationController.permittedArrowDirections = 0;
        }
        [root presentViewController:vc animated:YES completion:nil];
    });
}
