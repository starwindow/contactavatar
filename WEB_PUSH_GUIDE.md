# 网页 PUSH + 云端编译：从零到拿到 dylib

> 全程不需要本地装 git、不需要 Theos、不需要 Mac。全程在浏览器里点。

---

## 第 1 步：建仓库

1. 打开 https://github.com/new
2. **Repository name** 填 `contactavatar-vip`（名字随意）
3. 选 **Public**（免费，Actions 不限时长；Private 会扣 2000 分钟/月，macOS runner 还是 10 倍计费）
4. **不要**勾 Add a README / .gitignore / license
5. 点 **Create repository**

---

## 第 2 步：上传文件

新仓库页面会出现 `Quick setup — if you've done this kind of thing before`，下面有一排链接。点 **uploading an existing file**。

### 方式 A：拖文件夹（最快）

在 Windows 资源管理器里打开

```
C:\Users\^_^\Documents\deepseek-harness\default-workspace\contactavatar_tweak
```

先开「查看 → 显示 → 隐藏的项目」（否则看不到 `.github`），然后 **Ctrl+A 全选 → 拖进浏览器上传区**。

Chrome / Edge 拖文件夹会保留层级，`.github/workflows/build.yml` 会正确落位。

### 方式 B：网页逐个建（最稳，不会漏 `.github`）

在仓库首页点 **Add file → Create new file**，文件名框里**直接输入带斜杠的路径**，GitHub 会自动建目录：

| 文件名框里输入 | 内容来源 |
|---|---|
| `Makefile` | 本地 `contactavatar_tweak\Makefile` |
| `control` | 本地 `contactavatar_tweak\control` |
| `Tweak.x` | 本地 `contactavatar_tweak\Tweak.x` |
| `YGContactVIP.plist` | 本地 `contactavatar_tweak\YGContactVIP.plist` |
| `cv_probe.js` | 本地 `contactavatar_tweak\cv_probe.js` |
| `README.md` | 本地 `contactavatar_tweak\README.md` |
| `.github/workflows/build.yml` | 本地 `contactavatar_tweak\.github\workflows\build.yml` |

每个文件点 **Commit changes**。最后一个（`build.yml`）提交后 workflow 就会自动跑一次。

---

## 第 3 步：确认 Actions 可用

1. 点仓库顶部 **Actions** 标签
2. 如果提示 `Workflows aren't being run on this repository`：
   - **Settings → Actions → General → Actions permissions** 选 `Allow all actions and reusable workflows` → Save
   - 再回 Actions 点 **I understand my workflows, go ahead and enable them**
3. 左侧栏应出现 **build-tweak**

第一次是 `push` 触发的，可能已经在跑（黄色圆点）。点进去能看到实时日志。

---

## 第 4 步：手动触发（推荐，可重跑）

1. Actions → 左侧 **build-tweak**
2. 右侧 **Run workflow** 下拉 → Branch 选 `main` → 绿色 **Run workflow**
3. 刷新页面，等 3–5 分钟

跑完每一步应该是绿勾。中间 `Build package` 那步会打印 Theos 编译输出。

---

## 第 5 步：下载产物

点进那次运行，页面**最底部** `Artifacts` 区域，两个 zip：

| Artifact | 内容 |
|---|---|
| `YGContactVIP-deb` | `com.yg.contactvip_1.0.0_iphoneos-arm64.deb` |
| `YGContactVIP-dylib` | 原始 `YGContactVIP.dylib` + `YGContactVIP.plist` |

下下来解压即可。

> 如果 `YGContactVIP-dylib` 是空的：说明 Theos 把 dylib 放在了别的 obj 路径，用 deb 那个就够——deb 里一定有 dylib。

---

## 第 6 步：装到手机（不需要 SSH）

你手机的 22 端口没开（USB 网络里 `172.20.10.1:22`、局域网 `192.168.13.23:22` 都是关的，只有 62078 lockdown 在监听），所以走文件方式：

### 路线 A：Filza 装 deb（最省事）

1. Actions 下载的 `YGContactVIP-deb.zip` 解压出 `.deb`
2. 用微信/QQ/AirDrop/数据线把 deb 传到手机（存到「文件」App 或「下载」目录）
3. 手机打开 **Filza** → 找到 deb → 点开 → **Install**
4. 或命令行（Filza 的终端）：
   ```
   dpkg -i /var/mobile/Downloads/com.yg.contactvip_1.0.0_iphoneos-arm64.deb
   killall -9 SpringBoard
   ```

### 路线 B：手动放 dylib（Filza 拖文件）

解压 `YGContactVIP-dylib.zip`，得到两个文件，复制到：

```
/var/jb/Library/MobileSubstrate/DynamicLibraries/YGContactVIP.dylib
/var/jb/Library/MobileSubstrate/DynamicLibraries/YGContactVIP.plist
```

然后在 Filza 里执行 `killall -9 SpringBoard`，或直接重启。

> 老的 rootful 越狱（unc0ver/Taurine）路径是 `/Library/MobileSubstrate/DynamicLibraries/`，不带 `/var/jb`。你的插件是 rootless 编译的，必须走 `/var/jb`。

### 路线 C：TrollStore（如果没越狱只是 TrollStore）

TrollStore 装 deb 需要 `TrollStore` 支持 .deb（它支持），或把 dylib 用 TrollFools 注入进 App。

---

## 第 7 步：验证生效

手机装完重开 App，日志验证（有 SSH 后）：

```bash
log stream --predicate 'eventMessage CONTAINS "[YGVIP]"'
```

应看到：

```
[YGVIP] loaded into com.zhou.Contactavatar
[YGVIP] -> -[StoreBuy isVIP] forced YES
[YGVIP] scan complete, N VIP getters hooked
```

没装 SSH 就在 Filza 里看 `Console` / 或直接开 App 看 VIP 是否点亮。

---

## 常见报错对照

| Actions 报错 | 原因 | 修法 |
|---|---|---|
| `No such file or directory: /Users/runner/theos/makefiles/common.mk` | Theos clone 失败 | 重跑一次 Run workflow |
| `Error: SDK "iphoneos16.x" cannot be located` | sdks 没下来 | 检查 `Install Theos toolchain` 步骤日志里 `ls $THEOS/sdks` 是否有 `iPhoneOS*.sdk` |
| `ldid: command not found` | 路径没加 | 已在 workflow 里 `export PATH=$THEOS/bin:$PATH`，重跑 |
| `make: *** No rule to make target` | Makefile 没上传或名字错 | 确认仓库根目录有 `Makefile`（不是 `contactavatar_tweak/Makefile`） |
| artifact 里没 dylib | obj 路径不同 | 用 deb artifact，`dpkg-deb -x` 解出来 |
| Actions 显示灰色禁用 | 私有仓库额度耗尽 | 仓库改 Public：Settings → General → 最下 Danger Zone → Change visibility |

---

## 上传后仓库应有的结构

```
contactavatar-vip/
├── .github/
│   └── workflows/
│       └── build.yml
├── Makefile
├── control
├── Tweak.x
├── YGContactVIP.plist
├── cv_probe.js
├── README.md
├── build-in-wsl.sh
└── install.sh
```

关键就三样：`Makefile`、`control`、`Tweak.x`，加上 `.github/workflows/build.yml` 才能云端编译。
