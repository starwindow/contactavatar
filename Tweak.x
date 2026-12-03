// Tweak.x — com.zhou.Contactavatar 1.1.1 VIP 解锁 (rootless / Dopamine-palera1n)
// 静态结论（来自 Mach-O 分析）:
//   - Bundle ID: com.zhou.Contactavatar
//   - 已脱壳: cryptid = 0 (DumpDecrypter)
//   - 关键类: StoreBuy (内购), Product, ViewController
//   - 关键 selector: isVIP / setIsVIP: / handlePurchasedTransaction: / handleRestoredTransaction:
//                    goBuyIsRestore:buyType: / setVIPProduct / restoreCompletedTransactions
//   - 本地解锁标记 key: avatarfullversion  (__TEXT,__cstring @ 0x280a5)
//   - 属性: TB,N,V_isVIP  => BOOL isVIP (nonatomic)
// 注入: /var/jb/Library/MobileSubstrate/DynamicLibraries/

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <StoreKit/StoreKit.h>
#import <objc/runtime.h>
#import <substrate.h>

#define YGLOG(fmt, ...) NSLog(@"[YGVIP] " fmt, ##__VA_ARGS__)
#define YG_KEY @"avatarfullversion"

#pragma mark - 工具

static void YGHookIfExists(const char *clsName, SEL sel, IMP newImp, IMP *oldImp) {
    Class cls = objc_getClass(clsName);
    if (!cls) { YGLOG(@"class %s not found", clsName); return; }
    if (!class_getInstanceMethod(cls, sel)) {
        YGLOG(@"[%s %s] not found, skip", clsName, sel_getName(sel));
        return;
    }
    MSHookMessageEx(cls, sel, newImp, oldImp);
    YGLOG(@"hooked -[%s %s]", clsName, sel_getName(sel));
}

static BOOL YGReturnYES(id self, SEL _cmd) { return YES; }

static BOOL YGIsVIPGetter(SEL sel) {
    const char *n = sel_getName(sel);
    if (!n) return NO;
    static const char *names[] = {
        "isVIP", "isVip", "is_vip", "isVIPUser", "isVipUser",
        "isMember", "isPremium", "isPro", "isPaid",
        "hasPurchased", "isUnlocked", "vipStatus", "isSvip"
    };
    for (size_t i = 0; i < sizeof(names)/sizeof(names[0]); i++) {
        if (strcasecmp(n, names[i]) == 0) return YES;
    }
    return NO;
}

// 全类扫描：把返回 BOOL 的无参 VIP getter 全部改成 YES
static void YGScanAndHookVIP(void) {
    unsigned int total = 0;
    Class *classes = objc_copyClassList(&total);
    int hooked = 0;
    for (unsigned int i = 0; i < total; i++) {
        Class cls = classes[i];
        unsigned int mcount = 0;
        Method *methods = class_copyMethodList(cls, &mcount);
        if (!methods) continue;
        for (unsigned int j = 0; j < mcount; j++) {
            SEL sel = method_getName(methods[j]);
            if (!YGIsVIPGetter(sel)) continue;
            if (sel_getNumberOfArguments(sel) != 2) continue;
            char *ret = method_copyReturnType(methods[j]);
            BOOL isBool = ret && (ret[0] == 'B' || ret[0] == 'c');
            free(ret);
            if (!isBool) continue;
            IMP old = NULL;
            MSHookMessageEx(cls, sel, (IMP)YGReturnYES, (IMP *)&old);
            YGLOG(@"  -> -[%s %s] forced YES", class_getName(cls), sel_getName(sel));
            hooked++;
        }
        free(methods);
    }
    free(classes);
    YGLOG(@"scan complete, %d VIP getters hooked", hooked);
}

static void YGUnlockLocal(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:YES forKey:YG_KEY];
    [d setInteger:999 forKey:@"viplevel"];
    [d synchronize];
}

#pragma mark - StoreBuy 业务钩子（动态，方法不存在则跳过）

static void (*orig_handlePurchased)(id, SEL, id);
static void yg_handlePurchased(id self, SEL _cmd, id tx) {
    if (orig_handlePurchased) orig_handlePurchased(self, _cmd, tx);
    YGLOG(@"handlePurchasedTransaction -> unlock");
    YGUnlockLocal();
}

static void (*orig_handleRestored)(id, SEL, id);
static void yg_handleRestored(id self, SEL _cmd, id tx) {
    if (orig_handleRestored) orig_handleRestored(self, _cmd, tx);
    YGLOG(@"handleRestoredTransaction -> unlock");
    YGUnlockLocal();
}

static void (*orig_goBuy)(id, SEL, BOOL, id);
static void yg_goBuy(id self, SEL _cmd, BOOL restore, id type) {
    YGLOG(@"goBuyIsRestore:%d buyType:%@ -> unlock", restore, type);
    YGUnlockLocal();
    if (orig_goBuy) orig_goBuy(self, _cmd, restore, type);
}

static void YGInstallStoreHooks(void) {
    YGHookIfExists("StoreBuy", @selector(handlePurchasedTransaction:),
                   (IMP)yg_handlePurchased, (IMP *)&orig_handlePurchased);
    YGHookIfExists("StoreBuy", @selector(handleRestoredTransaction:),
                   (IMP)yg_handleRestored, (IMP *)&orig_handleRestored);
    YGHookIfExists("StoreBuy", @selector(goBuyIsRestore:buyType:),
                   (IMP)yg_goBuy, (IMP *)&orig_goBuy);
}

#pragma mark - NSUserDefaults 本地标记

%hook NSUserDefaults

- (BOOL)boolForKey:(NSString *)key {
    if ([key isEqualToString:YG_KEY]) return YES;
    if (key.length && [key.lowercaseString containsString:@"vip"]) return YES;
    return %orig;
}

- (id)objectForKey:(NSString *)key {
    if ([key isEqualToString:YG_KEY]) return @YES;
    return %orig;
}

- (NSInteger)integerForKey:(NSString *)key {
    if ([key isEqualToString:YG_KEY]) return 1;
    if (key.length && [key.lowercaseString containsString:@"viplevel"]) return 999;
    return %orig;
}

%end

#pragma mark - StoreKit 兜底

%hook SKPaymentTransaction
- (SKPaymentTransactionState)transactionState { return SKPaymentTransactionStatePurchased; }
- (NSError *)error { return nil; }
%end

%hook SKPaymentQueue
- (void)addPayment:(SKPayment *)payment {
    YGLOG(@"addPayment: %@", payment.productIdentifier);
    YGUnlockLocal();
    %orig;
}
%end

#pragma mark - 入口

%ctor {
    @autoreleasepool {
        YGLOG(@"loaded into %@", [[NSBundle mainBundle] bundleIdentifier]);
        YGUnlockLocal();
        YGInstallStoreHooks();
        YGScanAndHookVIP();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            YGScanAndHookVIP();
        });
    }
}
