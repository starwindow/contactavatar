// cv_probe.js — 先在设备上验证，再决定要不要 hook
// frida -U -f com.zhou.Contactavatar -l cv_probe.js --no-pause

function L(s) { console.log("[CV] " + s); }

setTimeout(function () {
    // 1) StoreBuy 全部方法 + 类型
    ["StoreBuy", "Product", "ViewController"].forEach(function (cn) {
        var c = ObjC.classes[cn];
        if (!c) { L(cn + " not loaded"); return; }
        L("=== " + cn + " ===");
        c.$ownMethods.forEach(function (m) {
            L("  " + m);
        });
    });

    // 2) 找所有 isVIP 实现
    Object.keys(ObjC.classes).forEach(function (cn) {
        var c = ObjC.classes[cn];
        c.$ownMethods.forEach(function (m) {
            if (/^-\s*\(BOOL\)\s*(isVIP|isVip|isMember|isPremium|isUnlocked)/i.test(m)) {
                var sel = m.replace(/^-\s*\(BOOL\)\s*/, "").trim();
                L("VIP getter: " + cn + " -" + sel);
                try {
                    Interceptor.attach(c[sel].implementation, {
                        onLeave: function (r) {
                            L("  " + cn + " -" + sel + " => " + r.toInt32());
                        }
                    });
                } catch (e) {}
            }
        });
    });

    // 3) dump UserDefaults
    try {
        var ud = ObjC.classes.NSUserDefaults.standardUserDefaults();
        var dict = ud.dictionaryRepresentation();
        L("UserDefaults: " + dict.toString().substring(0, 1500));
    } catch (e) { L("ud err " + e); }

    // 4) 抓 NSUserDefaults 读 avatarfullversion
    try {
        var NSUD = ObjC.classes.NSUserDefaults;
        ["- boolForKey:", "- objectForKey:"].forEach(function (sel) {
            if (!NSUD[sel]) return;
            Interceptor.attach(NSUD[sel].implementation, {
                onEnter: function (args) {
                    this.k = new ObjC.Object(args[2]).toString();
                    this.cls = new ObjC.Object(args[0]).$className;
                },
                onLeave: function (r) {
                    if (/vip|full|unlock|pay|buy/i.test(this.k)) {
                        L("UD[" + this.cls + " " + this.k + "] => " + r);
                    }
                }
            });
        });
    } catch (e) {}
}, 1200);

// 5) 一键强制解锁（不用重打包）
function unlock() {
    var ud = ObjC.classes.NSUserDefaults.standardUserDefaults();
    ud.setBool_forKey_(1, "avatarfullversion");
    ud.synchronize();
    L("unlocked: avatarfullversion = YES");
    // 再不行就暴力返回 YES
    Object.keys(ObjC.classes).forEach(function (cn) {
        var c = ObjC.classes[cn];
        c.$ownMethods.forEach(function (m) {
            if (/^-\s*\(BOOL\)\s*isVIP$/i.test(m)) {
                var sel = "isVIP";
                try {
                    var impl = c[sel].implementation;
                    Interceptor.replace(impl, new NativeCallback(function () { return 1; }, "bool", ["pointer", "pointer"]));
                    L("replaced " + cn + " -isVIP");
                } catch (e) {}
            }
        });
    });
}
rpc.exports = { unlock: unlock };
