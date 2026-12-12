# Android Beta 交接说明

2026-12-12。分支 `claude/sleepy-babbage-218nt8`，基于主干 `d0ce18c`（#180）。目的：给外部测试者发 Android Beta 版 APK。

## 1. 结论

功能上已经可以发小范围的封闭 Beta：配对和引导、主界面、会话、Her、演示模式、Computer Control 都已完成（[android-plan.md](android-plan.md) 第 12 节）。之前缺的是"能发给用户的包"，这个分支补上了。发包之前还要做两件事：配好签名密钥，在真机上过一遍。

## 2. 这个分支做了什么

提交 `b855b89`：

- `apps/android/app/build.gradle.kts`
  - 发布版（`release`）用环境变量里的密钥签名：`HERMESH_ANDROID_KEYSTORE`（密钥文件路径）、`HERMESH_ANDROID_KEYSTORE_PASSWORD`、`HERMESH_ANDROID_KEY_ALIAS`、`HERMESH_ANDROID_KEY_PASSWORD`。没设这些变量时，发布包和以前一样是未签名的。
  - versionCode 来自 `-PhermeshVersionCode`，默认 1；versionName 仍来自 `-PhermeshVersion`，内核版本也取它。
- `.github/workflows/android-beta.yml`：手动运行，输入版本名（如 `0.7.1-beta.1`）。用 Secrets 里的密钥打发布包，versionCode 取这个 workflow 的运行序号，再用 `apksigner` 检查签名（没签上就失败，并打印证书指纹），最后上传 `hermesh-android-<版本>.apk` 作为下载文件，保留 90 天。
- `scripts/ci/route.py`、`test_route.py`：改动这个 workflow 时，CI 选中 `android` 任务。

验证情况：

- actionlint、路由测试（15 个）、`make lint-hygiene` 都通过。
- 在这个分支上手动运行的 CI（run 48959936868）中，`android` 任务通过：Kotlin 检查、单元测试、debug 构建。`windows-app` 失败在桌面端的 Windows 端到端测试（`session.spec.ts`），跟这次改动无关。
- **签名打包这一步还没有真正跑过**：当时没有密钥，交接所在的容器里也没有 Android SDK。第一次运行 `android-beta` 或在 Mac 上本地打包，就是对这一步的验证。

## 3. 在 Mac 上接着做

### 3.1 取代码

```bash
git fetch origin claude/sleepy-babbage-218nt8
git checkout claude/sleepy-babbage-218nt8
```

### 3.2 生成签名密钥（只做一次）

```bash
keytool -genkeypair -keystore hermesh-android.keystore -alias hermesh -keyalg RSA -keysize 4096 -validity 10000
```

- 密钥文件和密码放在仓库之外，比如密码管理器。**以后每个版本都必须用同一个密钥签名**，否则装不上，测试者只能卸载重装。备份已关闭，重装后需要重新配对。
- 以后上 Google Play 的话，这个密钥就是上传密钥，Play 应用签名可以沿用。

### 3.3 二选一：在 Mac 上本地打包，或用 CI 打包

**本地打包**（最快拿到第一个包，也能马上验证签名配置）。需要 JDK 21、Android SDK（compileSdk 37）、NDK `28.2.13676358`、Go、Node 和 pnpm（参照 [android-plan.md](android-plan.md) 第 2.2 节）：

```bash
cd apps/android
export HERMESH_ANDROID_KEYSTORE=/path/to/hermesh-android.keystore
export HERMESH_ANDROID_KEYSTORE_PASSWORD=…  HERMESH_ANDROID_KEY_ALIAS=hermesh  HERMESH_ANDROID_KEY_PASSWORD=…
./gradlew :app:assembleRelease -PhermeshVersion=0.7.1-beta.1 -PhermeshVersionCode=1
"$ANDROID_HOME"/build-tools/<最新版本>/apksigner verify --print-certs app/build/outputs/apk/release/app-release.apk
adb install -r app/build/outputs/apk/release/app-release.apk
```

本地打包和 CI 打包共用同一组 versionCode：后发的包必须比之前发出去的大，才能覆盖安装。

**CI 打包**：

1. 在仓库 Settings → Secrets and variables → Actions 里加 4 个值：
   - `ANDROID_KEYSTORE_BASE64`：`base64 -i hermesh-android.keystore` 的输出
   - `ANDROID_KEYSTORE_PASSWORD`
   - `ANDROID_KEY_ALIAS`（上面是 `hermesh`）
   - `ANDROID_KEY_PASSWORD`
2. 把这个分支合进主干（还没开 PR）。GitHub 只能手动运行默认分支上已有的 workflow，所以合并之前 `android-beta` 跑不了。
3. 在 Actions → android-beta → Run workflow 里填版本名，跑完从运行页面下载 APK。

### 3.4 真机冒烟测试（发给别人之前）

目前所有验证都在模拟器上做的。至少用一台真机（最好一台 Pixel，再加一台小米或三星）装**发布版**，过一遍下面的流程：

- 扫码配对，锁屏验证和指纹验证，批准签名
- 打开会话，收发消息，看流式回复是否完整
- Wi-Fi 和蜂窝来回切换、开关飞行模式、退到后台再回来，看能否在 3 秒内恢复
- Computer Control 的画面（各厂商的硬件解码器）和手势
- 带公式、代码、图表的回答（之前只有发布版才会出现过公式崩溃）

完整的"只能在真机上确认"清单见 [android-plan.md](android-plan.md) 第 15.6 节。

### 3.5 分发

- 有 Google Play 开发者账号：首选 Play 内部测试，自动更新，还有崩溃统计。
- 没有：把 APK 放到 GitHub Releases，标成 prerelease；或者直接发文件。

## 4. 要提前告诉测试者的

- **没有推送通知**（FCM 未实现，`Push.kt` 是空的）：App 不在前台时，收不到"需要你批准或回答"的提醒。
- 只支持 Android 12 及以上的 arm64 手机。
- 平板和宽屏的侧面板没做。
- 没有崩溃收集。请测试者遇到问题时录屏，并说明机型和系统版本。

## 5. 之后的事（不阻塞 Beta）

- FCM 推送：需要先建 Firebase 项目（[android-plan.md](android-plan.md) M5）。
- M6 的打磨：无障碍、安全自查、机型回归。
- 账号删除入口：发布版没有配 `HERMESH_ACCOUNT_DELETION_ORIGINS`，上 Google Play 之前需要配好。
