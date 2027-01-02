# HarmonyOS NEXT 构建、签名与发布说明

本文说明鸿蒙原生客户端（`apps/harmony/`）在本地与 GitHub Actions 中的编译、签名与随版发布流程（对照 [android-beta.md](android-beta.md) 与 [harmony-plan.md](harmony-plan.md)）。

---

## 1. 产物与双模式签名策略

统一打包入口为 `apps/harmony/scripts/package-harmony.sh <输出目录> <版本号>`，版本号到 `versionCode` 的换算规则与 Android 完全一致（`X.Y.Z` 为 `X·1000000 + Y·10000 + Z·100 + 99`，`X.Y.Z-beta.N` 为 `X·1000000 + Y·10000 + Z·100 + N`，确保新包始终可覆盖安装旧包）：

1. **已配置华为签名密钥时（正式发版 / 企业内部测试）**：
   - 调用 SDK 内置 `hap-sign-tool.jar sign-app` 与 `verify-app` 同时产出并校验两份产物：
     - `Hermesh-harmony-arm64.hap`：供已授权测试设备通过 `hdc app install` 或企业内测通道安装。
     - `Hermesh-harmony-arm64.app`：供直接上传华为 AppGallery Connect（公开测试 / 邀请测试 / 应用市场上架）。
2. **未配置签名密钥时**，正式发布和默认本地打包均失败。仅 PR、开发分支、手动测试构建以及显式设置 `REQUIRE_SIGNED=0` 的本地测试允许生成未签名 HAP。正式发布要求签名 HAP 和 APP 齐全，并拒绝残留的未签名 HAP。

---

## 2. GitHub Actions 工作流

- **PR 构建校验（`.github/workflows/ci.yml` → `harmony` 任务）**：
  - 当 PR 改动涉及 `apps/harmony/`、移动内核（`cmd/hermesh-mobile/`、`internal/mobile/`）、协议（`proto/`）或共享多语言文案（`Localizable.xcstrings`、`packages/HermeshKit/Sources/`）时，在 `ubuntu-latest` 上缓存并校验 HarmonyOS Command Line Tools（`26.0.0.821`，固定 SHA-256），交叉编译 Go `libhermeshcore.so`、Rust `libher_office_mobile.a`、C++ N-API 与 ArkTS Release HAP，并上传构建产物以供下载实测。
- **独立打测试包（`.github/workflows/harmony-beta.yml`）**：
  - 向 `hermesh/**` 分支推送涉及 `apps/harmony/`、共享文案（iOS 的两个 `Localizable.xcstrings`、`packages/HermeshKit/Sources/`）或该工作流本身的改动时自动构建开发包：不需要版本号，按 `0.0.0-dev` 打包（与本地不传版本号、`ci.yml` 的 `harmony` 任务一致），签名规则同上，产物名为 `harmony-hap-<提交 sha>`，保留 14 天；同一分支上新一次推送会取代尚未结束的旧构建。`main` 与发版标签不会触发。
  - 支持在 GitHub Actions 页面手动触发（填入版本号，如 `0.7.2-beta.1`），产物 `hermesh-harmony-<版本号>` 保留 90 天。
- **跟随 `v*` 标签全平台发版（`.github/workflows/release.yml` + `scripts/release-check.sh`）**：
  - 推送 `v*` 标签时，`harmony-app` 自动调用 `harmony-beta.yml`，`harmony-upload` 将产出的鸿蒙包上传到当前 GitHub Release，`scripts/release-check.sh` 校验鸿蒙产物齐备后才将草稿转为公开 prerelease。

---

## 3. 配置华为 AGC 签名 Secrets（一次性）

在华为 AppGallery Connect 申请密钥库（`.p12`）、发布或内部测试证书（`.cer`）与 Profile 描述文件（`.p7b`，包名 `io.hermesh.harmony`）后，写入以下 6 个仓库 Actions Secrets 即可自动切换为签名构建（无需改动任何工作流代码）：

```bash
base64 -i ~/hermesh-harmony.p12 | gh secret set HARMONY_KEYSTORE_P12_BASE64
base64 -i ~/hermesh-harmony.cer | gh secret set HARMONY_CERT_CER_BASE64
base64 -i ~/hermesh-harmony.p7b | gh secret set HARMONY_PROFILE_P7B_BASE64
gh secret set HARMONY_KEYSTORE_PASSWORD   # 提示后粘贴密钥库口令
gh secret set HARMONY_KEY_PASSWORD        # 提示后粘贴私钥口令
gh secret set HARMONY_KEY_ALIAS --body hermesh
```

（可选：若证书签名算法非默认的 `SHA256withECDSA`，可额外设置 `HARMONY_SIGN_ALG`，如 `SHA256withRSA`。）

---

## 4. 本地命令行一键打包

在安装了 DevEco Studio（macOS）或 HarmonyOS Command Line Tools（Linux / macOS）的机器上：

```bash
# 未签名 Release HAP（输出 Hermesh-harmony-arm64-unsigned.hap）
REQUIRE_SIGNED=0 apps/harmony/scripts/package-harmony.sh /tmp/harmony-dist 0.7.2-beta.1

# 已签名 Release HAP + APP（输出 Hermesh-harmony-arm64.hap 与 Hermesh-harmony-arm64.app）
HERMESH_HARMONY_KEYSTORE=/Users/you/certs/hermesh.p12 \
HERMESH_HARMONY_KEYSTORE_PASSWORD=… \
HERMESH_HARMONY_KEY_ALIAS=hermesh \
HERMESH_HARMONY_KEY_PASSWORD=… \
HERMESH_HARMONY_CERT=/Users/you/certs/hermesh.cer \
HERMESH_HARMONY_PROFILE=/Users/you/certs/hermesh.p7b \
apps/harmony/scripts/package-harmony.sh /tmp/harmony-dist 0.7.2-beta.1
```

---

## 5. 取开发包到本机桌面

装好并登录 `gh` 后，在仓库目录里执行：

```bash
apps/harmony/scripts/fetch-hap.sh                       # 当前分支，存到桌面
apps/harmony/scripts/fetch-hap.sh hermesh/xxx ~/下载    # 指定分支和目录
```

脚本取该分支最近一次 push 触发的构建：刚 push 完可以立刻执行，它会等这次构建登记出来并跑到结束，再把包存为 `Hermesh-harmony-arm64-unsigned-<sha 前 12 位>.hap`（桌面目录取 `xdg-user-dir DESKTOP`，没有则 `~/Desktop`）。构建失败时打印失败日志和运行链接。

- `gh` 登录的必须是分支推到的那个仓库：clone 里有多个 remote（如 `upstream`）时，先用 `gh repo set-default` 指向它。
- fork 默认不运行工作流，首次需在该 fork 的 Actions 页面点一次启用。
- 开发包的版本是 `0.0.0-dev`（`versionCode` 1）。设备上若装着 `versionCode` 更高的包（如版本插件加入前本地构建的 `1.0.0`，或任何正式版本），会因版本降级装不上，先卸载再装。

也可以手动取：`gh run list --workflow harmony-beta.yml --branch <分支>` 列出构建，`gh run download <run-id>` 下载产物 `harmony-hap-<sha>`。
