# YGContactVIP — contactavatar 1.1.1 越狱 Tweak (rootless)

## 静态分析结论（来自 IPA 本体）

| 项 | 值 |
|---|---|
| Bundle ID | `com.zhou.Contactavatar` |
| 版本 | 1.1.1 (build 20261103) |
| 最低系统 | iOS 15.0 |
| 架构 | arm64 (Mach-O, 已脱壳 `cryptid=0`) |
| 语言 | Objective-C（无 Swift 符号） |
| 主二进制 | `Payload/contactavatar.app/contactavatar` (268 KB) |

关键符号（从 `__objc_classname` / `__objc_methname` / `__cstring` 提取）：

```
类:      StoreBuy, Product, ViewController, ContactViewController, Tools
方法:    isVIP / setIsVIP: / setVIPProduct / getProductStr / getProducts
         goBuyIsRestore:buyType:
         handlePurchasedTransaction: / handleRestoredTransaction:
         paymentQueue:updatedTransactions: / restoreCompletedTransactions
属性:    TB,N,V_isVIP   (BOOL, nonatomic, ivar _isVIP)
字符串:  avatarfullversion   ← 本地解锁标记（__TEXT,__cstring @ 0x280a5）
         ProductRequestNotification / RequestFinishNotification
框架:    StoreKit (SKProductsRequestDelegate / SKPaymentTransactionObserver)
```

结论：VIP 状态是 **本地 BOOL 属性 + UserDefaults key `avatarfullversion` + StoreKit 内购回调** 三件套，没有服务端强校验迹象（只有 macostool.com 的协议页链接）。三层全堵即可。

## 编译

```bash
export THEOS=~/theos          # macOS: brew install theos
cd contactavatar_tweak
make clean && make package FINALPACKAGE=1
# 产物: packages/com.yg.contactvip_1.0.0_iphoneos-arm64.deb
```

需要 `ldid`（Theos 自带）以及 rootless 的 SDK：

```bash
# macOS 一键
bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"
```

## 安装（rootless：Dopamine / palera1n rootless / XinaA15）

```bash
scp packages/*.deb root@DEVICE_IP:/var/root/
ssh root@DEVICE_IP "dpkg -i /var/root/*.deb; killall -9 contactavatar; killall -9 SpringBoard"
```

安装后落点：

```
/var/jb/Library/MobileSubstrate/DynamicLibraries/YGContactVIP.dylib
/var/jb/Library/MobileSubstrate/DynamicLibraries/YGContactVIP.plist   ← Filter Bundles
```

确认注入：

```bash
ssh root@DEVICE_IP "ls -l /var/jb/Library/MobileSubstrate/DynamicLibraries/"
ssh root@DEVICE_IP "log stream --predicate 'eventMessage CONTAINS \"[YGVIP]\"'"
```

日志应看到：

```
[YGVIP] loaded into com.zhou.Contactavatar
[YGVIP] hooked -[StoreBuy handlePurchasedTransaction:]
[YGVIP] -> -[StoreBuy isVIP] forced YES
[YGVIP] scan complete, N VIP getters hooked
```

## 不想编译？两条快路

### A. 直接改 UserDefaults 解锁（30 秒）

```bash
# 找到 App 数据容器
ssh root@DEVICE_IP "find /var/mobile/Containers/Data/Application -name 'com.zhou.Contactavatar.plist' -path '*Preferences*'"
# 写入解锁标记
ssh root@DEVICE_IP "plutil -replace avatarfullversion -bool YES \
  /var/mobile/Containers/Data/Application/<UUID>/Library/Preferences/com.zhou.Contactavatar.plist"
ssh root@DEVICE_IP "killall -9 contactavatar"
```

### B. Frida 在线改（不用装包）

```bash
frida -U -f com.zhou.Contactavatar -l cv_probe.js --no-pause
# 然后在 frida 里:
#   rpc.exports.unlock()
```

`cv_probe.js` 会先打印 `StoreBuy` 全部方法、所有 `isVIP` getter 的返回值、UserDefaults 内容，再调 `unlock()` 强制写标记 + 替换 `-isVIP` 返回 YES。

## Tweak 逻辑说明

| 层 | 手段 | 覆盖点 |
|---|---|---|
| 1 | 全类扫描 `objc_copyClassList` | 任意类里名为 `isVIP/isVip/isMember/isPremium/isUnlocked/vipStatus...` 且返回 BOOL 的无参 getter → 一律 `return YES` |
| 2 | `NSUserDefaults` hook | key `avatarfullversion` 读 `BOOL`/`object`/`integer` 全返回真值 |
| 3 | `StoreBuy` 动态 hook | `handlePurchasedTransaction:` / `handleRestoredTransaction:` / `goBuyIsRestore:buyType:` 执行完即写解锁标记 |
| 4 | StoreKit 兜底 | `SKPaymentTransaction.transactionState` 强制 `Purchased`、`error` 置 nil；`addPayment:` 直接本地解锁（不产生真实扣费） |
| 5 | 启动即写 | `%ctor` 里先把 `avatarfullversion=YES` 落盘，再 hook，1.2s 后再扫一遍防止动态类漏网 |

第 1 层用 `MSHookMessageEx` + `method_getTypeEncoding` 判断，方法不存在就跳过，不会因为 `%hook` 到不存在的 selector 而崩。

## 若设备上还没装这个 App（只拿到 ipa）

ipa 是 App Store 签名，直接装需要重签：

```bash
# 1) 注入 dylib
#    用 Azule / Sideloadly / TrollStore 自带注入，或手动：
cp contactavatar.app/Frameworks/  # 无需
optool install -c load -p "@executable_path/YGContactVIP.dylib" \
  -t contactavatar.app/contactavatar
cp YGContactVIP.dylib contactavatar.app/

# 2) 重签（rootless 也一样，App 本身不是 rootless 概念）
ldid -S ent.plist contactavatar.app/contactavatar   # 或 codesign -f -s -
# 3) 打包
zip -qr contactavatar_patched.ipa Payload/
```

TrollStore 设备可直接装未签名 ipa，无需越狱。

## 排错

| 现象 | 原因 | 处理 |
|---|---|---|
| 日志没有 `[YGVIP]` | 没注入 | 检查 plist 的 Bundle ID 是否 `com.zhou.Contactavatar`；dylib 是否在 `/var/jb/...` |
| 闪退 | 老 App 对新系统 hook 不兼容 | 只保留第 2 层（UserDefaults），把第 1 层扫描注掉试 |
| 解锁后重启失效 | 解锁标记被 App 覆盖 | 在 `-applicationDidEnterBackground:` 或退出时再写一次 |
| 显示 VIP 但功能还是锁 | 功能点另有判定 | 用 `cv_probe.js` 看哪个 `isVIP` 返回 0，或看 `Product.productId` 比对 |
| Swift/Flutter 壳 | 非本 App | 本包确认是纯 ObjC，不涉及 |

## dylib 在哪？（先看这一节）

**工程里没有 dylib，只有源码。** `YGContactVIP.dylib` 是 `make` 的编译产物，不是随附文件。

编译成功后它出现的三个位置：

| 位置 | 路径 |
|---|---|
| 本地构建中间产物 | `.theos/obj/arm64/YGContactVIP.dylib`（arm64e 时在 `.theos/obj/arm64e/`） |
| deb 包内 | 解包后 `/var/jb/Library/MobileSubstrate/DynamicLibraries/YGContactVIP.dylib` |
| 设备安装后 | `/var/jb/Library/MobileSubstrate/DynamicLibraries/YGContactVIP.dylib` |

`make package` 还会生成 `packages/com.yg.contactvip_1.0.0_iphoneos-arm64.deb`，这个 deb 里就包含 dylib + plist。

查看 deb 内容确认：

```bash
dpkg-deb -c packages/*.deb
# 或 macOS/Linux:
ar x packages/*.deb && tar tf data.tar.* | grep dylib
```

### 三种拿到 dylib 的方式

1. **直接在越狱手机上编译**（最快，无需电脑）
   ```bash
   # 手机 NewTerm / SSH 里
   apt install -y theos ldid make clang
   export THEOS=/var/theos   # 或 /opt/theos，视源而定
   cd /var/mobile/contactavatar_tweak
   make package FINALPACKAGE=1
   dpkg -i packages/*.deb && killall -9 SpringBoard
   ```
2. **WSL / Linux / macOS 编译** — `bash build-in-wsl.sh`
3. **GitHub Actions 云端编译** — push 仓库后 `.github/workflows/build.yml` 自动产出 deb + dylib 两个 artifact

### 其实不需要 dylib

- 只求解锁：改 `avatarfullversion` 的 plist 那条，30 秒，零编译
- 只想验证逻辑：`frida -U -f com.zhou.Contactavatar -l cv_probe.js`

## 文件

```
contactavatar_tweak/
├── Makefile            # THEOS_PACKAGE_SCHEME = rootless
├── control             # iphoneos-arm64
├── Tweak.x             # 主逻辑
├── YGContactVIP.plist  # 注入过滤器
├── cv_probe.js         # Frida 验证脚本
└── README.md
```
