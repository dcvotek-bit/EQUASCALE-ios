// EquaScale reklam köprüsü: Google Mobile Ads (AdMob) + UMP rıza formu + App Tracking Transparency.
// Pod'lar (Google-Mobile-Ads-SDK, GoogleUserMessagingPlatform) IosBuild'in yazdığı Podfile ile CI'da kurulur.
// Unity tarafı: EquaScale.AdMobProvider. Sonuçlar UnitySendMessage ile "EqNative" nesnesine gelir.
#import <UIKit/UIKit.h>
#import <GoogleMobileAds/GoogleMobileAds.h>
#import <UserMessagingPlatform/UserMessagingPlatform.h>
#import <AppTrackingTransparency/AppTrackingTransparency.h>

extern "C" void UnitySendMessage(const char *obj, const char *method, const char *msg);
extern "C" UIViewController *UnityGetGLViewController(void);

static NSString *const kReceiver = @"EqNative";

static void EqSend(NSString *method, NSString *msg)
{
    UnitySendMessage([kReceiver UTF8String], [method UTF8String], [(msg ?: @"") UTF8String]);
}

@interface EqAdsBridge : NSObject <GADFullScreenContentDelegate>
@property (nonatomic, copy) NSString *rewardedId;
@property (nonatomic, copy) NSString *interstitialId;
@property (nonatomic, strong) GADRewardedAd *rewarded;
@property (nonatomic, strong) GADInterstitialAd *interstitial;
@property (nonatomic, assign) BOOL started;
@property (nonatomic, assign) BOOL loadingRewarded;
@property (nonatomic, assign) BOOL loadingInterstitial;
@property (nonatomic, assign) BOOL earned;
@property (nonatomic, assign) int rewardedRetry;
@property (nonatomic, assign) int interstitialRetry;
@end

@implementation EqAdsBridge

+ (instancetype)shared
{
    static EqAdsBridge *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [EqAdsBridge new]; });
    return s;
}

- (void)begin
{
    // 1) AB/İngiltere kullanıcıları için Google rıza formu (gerekmiyorsa hiçbir şey göstermez)
    UMPRequestParameters *params = [[UMPRequestParameters alloc] init];
    params.tagForUnderAgeOfConsent = NO;
    [UMPConsentInformation.sharedInstance requestConsentInfoUpdateWithParameters:params completionHandler:^(NSError *_Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [UMPConsentForm loadAndPresentIfRequiredFromViewController:UnityGetGLViewController() completionHandler:^(NSError *_Nullable formError) {
                dispatch_async(dispatch_get_main_queue(), ^{ [self afterConsent]; });
            }];
        });
    }];
    // Önceki oturumdan rıza varsa beklemeden başla
    if (UMPConsentInformation.sharedInstance.canRequestAds) [self afterConsent];
}

- (void)afterConsent
{
    EqSend(@"OnAdsPrivacy", UMPConsentInformation.sharedInstance.privacyOptionsRequirementStatus == UMPPrivacyOptionsRequirementStatusRequired ? @"1" : @"0");
    if (self.started || !UMPConsentInformation.sharedInstance.canRequestAds) return;
    self.started = YES;

    // 2) iOS izleme izni (yalnızca bir kez sorulur), ardından SDK
    void (^startSdk)(void) = ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            // Her yaştan oyuncu için: yalnızca "G" (genel izleyici) içerikli reklamlar
            GADMobileAds.sharedInstance.requestConfiguration.maxAdContentRating = GADMaxAdContentRatingGeneral;
            [GADMobileAds.sharedInstance startWithCompletionHandler:^(GADInitializationStatus *status) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    EqSend(@"OnAdsStarted", @"");
                    [self loadRewarded];
                    [self loadInterstitial];
                });
            }];
        });
    };
    if (@available(iOS 14.5, *)) {
        if (ATTrackingManager.trackingAuthorizationStatus == ATTrackingManagerAuthorizationStatusNotDetermined) {
            // ATT isteği uygulama etkinken yapılmalı; rıza formu kapanır kapanmaz kısa bir gecikme veriyoruz
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [ATTrackingManager requestTrackingAuthorizationWithCompletionHandler:^(ATTrackingManagerAuthorizationStatus st) { startSdk(); }];
            });
            return;
        }
    }
    startSdk();
}

- (void)loadRewarded
{
    if (self.rewarded != nil || self.loadingRewarded || self.rewardedId.length == 0) return;
    self.loadingRewarded = YES;
    [GADRewardedAd loadWithAdUnitID:self.rewardedId request:[GADRequest request] completionHandler:^(GADRewardedAd *ad, NSError *error) {
        self.loadingRewarded = NO;
        if (error != nil || ad == nil) {
            int delay = MIN(120, 8 << MIN(self.rewardedRetry, 4));
            self.rewardedRetry++;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self loadRewarded]; });
            return;
        }
        self.rewardedRetry = 0;
        ad.fullScreenContentDelegate = self;
        self.rewarded = ad;
    }];
}

- (void)loadInterstitial
{
    if (self.interstitial != nil || self.loadingInterstitial || self.interstitialId.length == 0) return;
    self.loadingInterstitial = YES;
    [GADInterstitialAd loadWithAdUnitID:self.interstitialId request:[GADRequest request] completionHandler:^(GADInterstitialAd *ad, NSError *error) {
        self.loadingInterstitial = NO;
        if (error != nil || ad == nil) {
            int delay = MIN(120, 8 << MIN(self.interstitialRetry, 4));
            self.interstitialRetry++;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self loadInterstitial]; });
            return;
        }
        self.interstitialRetry = 0;
        ad.fullScreenContentDelegate = self;
        self.interstitial = ad;
    }];
}

- (BOOL)showRewarded
{
    GADRewardedAd *ad = self.rewarded;
    if (ad == nil) return NO;
    self.earned = NO;
    [ad presentFromRootViewController:UnityGetGLViewController() userDidEarnRewardHandler:^{ self.earned = YES; }];
    return YES;
}

- (BOOL)showInterstitial
{
    GADInterstitialAd *ad = self.interstitial;
    if (ad == nil) return NO;
    [ad presentFromRootViewController:UnityGetGLViewController()];
    return YES;
}

- (void)finished:(id<GADFullScreenPresentingAd>)ad
{
    if (ad == self.rewarded) {
        self.rewarded = nil;
        EqSend(@"OnRewardedClosed", self.earned ? @"1" : @"0");
        self.earned = NO;
        [self loadRewarded];
    } else if (ad == self.interstitial) {
        self.interstitial = nil;
        EqSend(@"OnInterstitialClosed", @"");
        [self loadInterstitial];
    }
}

- (void)adDidDismissFullScreenContent:(id<GADFullScreenPresentingAd>)ad { [self finished:ad]; }
- (void)ad:(id<GADFullScreenPresentingAd>)ad didFailToPresentFullScreenContentWithError:(NSError *)error { [self finished:ad]; }

@end

extern "C" {

void EqAds_Init(const char *rewardedId, const char *interstitialId)
{
    NSString *r = [NSString stringWithUTF8String:rewardedId ?: ""];
    NSString *i = [NSString stringWithUTF8String:interstitialId ?: ""];
    dispatch_async(dispatch_get_main_queue(), ^{
        EqAdsBridge *b = [EqAdsBridge shared];
        b.rewardedId = r;
        b.interstitialId = i;
        [b begin];
    });
}

bool EqAds_RewardedReady(void) { return [EqAdsBridge shared].rewarded != nil; }
bool EqAds_InterstitialReady(void) { return [EqAdsBridge shared].interstitial != nil; }

void EqAds_ShowRewarded(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![[EqAdsBridge shared] showRewarded]) EqSend(@"OnRewardedClosed", @"0");
    });
}

void EqAds_ShowInterstitial(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![[EqAdsBridge shared] showInterstitial]) EqSend(@"OnInterstitialClosed", @"");
    });
}

void EqAds_ShowPrivacyOptions(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        [UMPConsentForm presentPrivacyOptionsFormFromViewController:UnityGetGLViewController() completionHandler:^(NSError *_Nullable formError) {
            dispatch_async(dispatch_get_main_queue(), ^{ [[EqAdsBridge shared] afterConsent]; });
        }];
    });
}

}
