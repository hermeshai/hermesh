# 经历史故障实证检验的全栈静态校验（Lint）最终方案

> **准入铁律**（承接 [eslint.config.mjs](../../eslint.config.mjs) 哲学）：
> 1. **无真实血案不入库**：每一条规则必须对应仓库真实 Git 修复提交或历史会话中反复纠正过的模型高频错误。
> 2. **前后实证对比**：每一条规则均已在隔离 Worktree（基线 `1c6743cd`，PR #156）上通过「历史错误提交 / 故障注入（必报红）」与「最新全量代码扫描（零误报、零开发死锁、秒级耗时）」双重实测。
> 3. **存量只减不增**：对历史遗留调用采用冻结基线（`eslint-suppressions.json` 或精确白名单），新代码零容忍，旧债随迭代单向收敛。

---

## 一、 实测阶段被主动淘汰 / 修正的 3 个“伪好主意”（防副作用记录）

在把设想写成真实规则跑过全仓 8 个 TS 包、110+ Swift 文件和全部 Go 包后，以下 3 个初看合理但**实测会产生副作用**的设计已被淘汰或重构，确保最终方案不给研发添堵：

| 原初设想 | 实测暴露的副作用 | 最终处置 |
| :--- | :--- | :--- |
| **开启 `no-floating-promises` 的 `ignoreVoid: false`** | 全仓报出 391 处，且与现有 `@typescript-eslint/no-misused-promises` **产生死锁冲突**：内部已做好 `try/catch` 错误提示的 `async function save()` 既不准直接绑 `onClick={save}`，也不准写 `onClick={() => void save()}`。 | **淘汰 `ignoreVoid: false`**；改为拦截空 `catch {}` 与无注释 `.catch(() => {})`，零冲突堵死静默吞错。 |
| **一刀切禁止所有非 `setTimeout` 的 `window.close()`** | 在 `Account.tsx:55,244` 与 `Erase.tsx:129` 产生 3 处误报：它们位于 `await local.leave({})` **之后**，此时早已脱离同步 DOM 点击事件栈（处于微任务帧），根本不会触发 `36660b40` 的点击竞态。 | **升级 AST 判定**：若外层 `async` 函数在 `window.close()` 前已执行过 `await` 则放行；误报归 **0**，且精准抓出真隐患。 |
| **一刀切拦截 `createPortal` / `role="dialog"` 及全局禁“服务商”** | 26 个合法下拉菜单、气泡卡片依赖 `createPortal`；`her.json` 中配置大模型 API 端点时“模型服务商”属合法语义（仅指代 Coding Agent 时属错误术语）。 | **淘汰 `createPortal` 粗暴拦截**；术语校验严格限定在“指代 Agent 提供方 / 工程噪音词”精确上下文。 |

---

## 二、 最终入选的 14 条静态校验规则全景与实测结果

> **意外收获**：这 14 条规则在最新主干 `1c6743cd` 上不仅做到了**零假阳性误报**，还当场揪出了 **12 处尚未被发现的真实潜伏 Bug**（含今日刚合入的 PR #153 漏译词条、同步关窗竞态与 macOS Bash 3.2 崩溃脚本）。

| 编号 | 规则名称 | 挂载位置 | 对应的真实历史故障 / 会话 | 故障注入实测 | 当前 `HEAD` 扫描结果与耗时 |
| :---: | :--- | :--- | :--- | :---: | :--- |
| **L01** | `hermesh/no-silent-promise-catch` + `no-empty` | `eslint.config.mjs` | #12 插话按钮点不动、#56 登录唤醒无反应、#173 选机器无响应 | 注入 `rpc().catch(() => {})` → **精准报红** | 渲染/主进程存量 **56 处**（入冻结基线，新代码禁写），`+0.1s` |
| **L02** | `@typescript-eslint/no-explicit-any` + `ban-ts-comment` | `eslint.config.mjs` | 防止模型用 `as any` / `@ts-ignore` 致盲 PR #156 的 `no-floating-promises` 与 `switch-exhaustiveness` | 注入 `// @ts-ignore` + `(rpc as any)()` → **双双报红** | 生产代码 **0 处**（仅 `entities.test.ts` 3 处），零成本锁死 |
| **L03** | `hermesh/no-sync-window-close`（`await` 感知版） | `eslint.config.mjs` | Commit `36660b40`（同步 `window.close()` 引发点击期间窗口销毁竞态） | 回退 `Account.tsx` 至 `36660b40^` → **精准报红** | `await` 后合法调用 **0 误报**；抓出 `ScreenPanel.tsx:74` **1 处真隐患** |
| **L04** | `hermesh/require-effect-cleanup` | `eslint.config.mjs` | #18 侧栏动画错乱、#165 项目浮层异常、#174 Hover 移走不消失 | 注入无清理 `addEventListener` & `setInterval` → **精准报红** | 全仓 89 处监听器 **0 误报**（自动豁免 `{ once: true }` 与 `signal`） |
| **L05** | `hermesh/no-unlocalized-jsx-attr` | `eslint.config.mjs` | #81 / #89 界面吐裸英文（绕过 `t()` 硬编码在 `.tsx` 属性里） | 注入 `title="Close Settings"` → **精准报红** | 技术占位符 **0 误报**；抓出 `ImageLightbox.tsx` **2 处漏译英文** |
| **L06** | SwiftUI 视图字面量 → `Localizable.xcstrings` 全覆盖校验 | `locales.test.ts` | iOS 中文/日韩德界面漏出英文（`xcodebuild` 不报错的盲区） | 注入 `Text("Retry later")` → **精准报红** | **当场抓出今日 PR #153 `"Large Files"` 等 4 处真实漏译 Bug**（`<30ms`） |
| **L07** | iOS `xcstrings` / `HermeshKit` / `preview` 五语种与 `%@` 槽位对齐 | `locales.test.ts` | #89 / #182 / #184 多语言缺失，及 `%lld` 错译为 `%@` 引发 iOS 格式化指针崩溃 | 注入 `%2$lld` → `%2$@` 及删德语键 → **精准报红** | 现有已登记词条 **0 误报**，耗时 `<25ms` |
| **L08** | 产品劣化术语与工程噪音黑名单扩充 | `locales.test.ts` | #65 `拷贝 ID`、#155 废弃 `Gemini CLI`、#195 `目录内/目录外` | 注入 `"拷贝 ID"` / `"Gemini CLI"` → **精准报红** | 活跃 UI 词条 **0 误报**（自动豁免历史 `releases.json`） |
| **L09** | CSS 流光/脉冲/旋转 `@keyframes` 冻结守卫 | `arch.test.ts` | #86 流光闪烁相位不齐、#108 *“系统里好几种扫动效果，全局统一掉”* | 在业务 CSS 新增 `@keyframes row-sweep` → **精准报红** | 冻结现有 18 处动画名只减不增，强制新组件复用 `app.css` 全局时钟 |
| **L10** | iOS SwiftUI 60% CPU 发热死循环守卫（禁裸 `.repeatForever` / 未暂停 `TimelineView`） | `make lint-swift` (`arch.test.ts` / 脚本) | PR #126 `62625af8`（SwiftUI 帧循环致待机 CPU 飙至 64.7% 手机发烫，改走 `LayerLoop`） | 对历史版本 `62625af8^` 运行 → **抓出 14 处发热源** | 当前 `HEAD` 核心视图 **0 误报**（仅保留 `Ink.swift` 1 处低频背景白名单） |
| **L11** | iOS 会话流禁嵌 `LazyVStack` 白屏守卫 + 禁 `try! / as! / \.offset` | `make lint-swift` | Commit `7e777f3a`（切会话白屏）、PR #155 `da8dee9a`（列表滚回顶）、PR #142 闪退 | 对历史版本 `7e777f3a^` 运行 → **抓出 2 处白屏源** | 当前 `HEAD` 仅 `Components.swift:380` 1 处 `as!`（可改为安全转换后清零） |
| **L12** | Go `os/exec.Command*` 托管进程组边界白名单 | `arch_test.go` | #12 / #102 / #110 / #182 / PR #151 `356dad9f`（修了 4 轮的后台僵尸任务残留） | 在 `internal/kernel` 注入 `exec.Command` → **精准报红** | 当前 `HEAD` **0 误报**，Go AST 扫描全仓仅耗时 `0.10s` |
| **L13** | Prompt / 环境组装包禁无序 `map` 遍历拼接（KV Cache 稳定守卫） | `arch_test.go` | #154（*“注入 env 的顺序绝对不能变，破坏提示词缓存成本太高”*） | 在 `internal/herlink` 注入 `for k,v := range map` 写文本 → **精准报红** | 当前 `HEAD` **0 误报**，耗时 `0.09s` |
| **L14** | 全仓密钥（含百炼/Anthropic 新格式）、私有路径、竞品内部代号与 macOS Bash 3.2 空数组门禁 | `scripts/ci/check-repo-hygiene.sh`（接入 `make lint`） | Commit `fa43d6fd`（Bash 3.2 `set -u` 空数组崩发布）、#122 百炼 `sk-sp-` 密钥格式、`1d286b61` 内部参考词清理 | 回放 `fa43d6fd^`（抓 2 处）、`1d286b61^`（抓 74 处）、百炼假 Key（抓获） | 修复原 `her/tools/check-public.sh` 只扫 `her/` 子目录的盲区；**抓出当前 `HEAD` 5 处 `.sh` 脚本潜在 Bash 3.2 崩溃点** |

---

## 三、 逐条规则实现细节与前后对比实证档案

### 3.1 前端 TypeScript / React / Electron 规则（合入 `eslint.config.mjs`）

#### 【L01】禁止静默吞掉异步错误：`hermesh/no-silent-promise-catch` + `no-empty`
- **模型典型错法**：当 PR #156 的 `no-floating-promises` 报错时，模型为快速消红灯，不写错误状态反馈，直接补 `.catch(() => {})` 或 `try { await rpc() } catch {}`，导致界面按钮点击无反应且控制台无任何痕迹。
- **规则语义**：拦截所有函数体为空（且内部无解释性注释）的 `.catch(() => {})` / `.catch(() => undefined)` / `catch {}`。若确属预期内的清理忽略（如关闭已断开连接），必须在块内写明原因 `.catch(() => { /* best-effort teardown */ })`。
- **实测对比**：
  - **故障注入**：`rpc().catch(() => {});` → `error [hermesh/no-silent-promise-catch]: Do not silently swallow promise rejections with an empty .catch()`。
  - **主干基线**：排除 `e2e/` 与 `*.test.ts` 后，生产代码存量 56 处写入 `eslint-suppressions.json` 冻结，新代码再写即败。

#### 【L02】封死类型逃生舱：`@typescript-eslint/no-explicit-any` + `ban-ts-comment`
- **模型典型错法**：遇到复杂 Protobuf 联合类型时写 `(x as any).foo()` 或 `// @ts-ignore`，顺带废掉了该行上的 `no-floating-promises` 与 `switch-exhaustiveness-check`。
- **实测对比**：
  - **故障注入**：`// @ts-ignore` + `const v = (rpc as any)();` → 同时触发 `ban-ts-comment` 与 `no-explicit-any` 红灯。
  - **主干基线**：全仓生产代码 **0 处违规**（仅 `entities.test.ts` 3 处测试桩可改为 `unknown`），无需任何压制基线即可 100% 启用。

#### 【L03】异步感知版同步关窗竞态拦截：`hermesh/no-sync-window-close`
- **历史真实血案**：Commit `36660b40`（在 `onClick` / `keydown` 同步回调中直接调 `window.close()`，导致窗口在输入事件尚未派发完时销毁引发竞态失败）。
- **AST 精确边界**：仅当 `window.close()` 既不在 `setTimeout / queueMicrotask / requestAnimationFrame` 内，且其所在外层函数在它之前也**没有经过 `await` 挂起**时才报错。
- **实测对比**：
  - **历史复现（`36660b40^`）**：`onClick={() => (window.hermesh?.showUpgrade(), window.close())}` → **精准报红**。
  - **正常代码豁免**：`Account.tsx:55`（`await local.leave({}); window.close();`）→ **0 误报通过**。
  - **主干活体抓获**：当场抓出 `apps/desktop/src/renderer/src/screen/ScreenPanel.tsx:74`（`onClose={() => window.close()}`）遗漏未加 `setTimeout` 延迟的同款隐患。

#### 【L04】副作用监听器与定时器清理守卫：`hermesh/require-effect-cleanup`
- **历史真实血案**：Session #18、#165、#174（浮层/Hover/全局键盘事件未在卸载时移除导致幽灵残留）。
- **AST 精确边界**：检查 `useEffect` / `useLayoutEffect` 同步块内调用的 `addEventListener`（自动豁免带 `{ once: true }` 或 `{ signal }` 的一次性/托管监听）、`setInterval`、`new ResizeObserver / MutationObserver / IntersectionObserver`，若该 Effect 无 `return () => ...` 清理返回值则报错。
- **实测对比**：
  - **故障注入**：`useEffect(() => { window.addEventListener("pointermove", fn); }, [])` → **精准报红**。
  - **主干基线**：全仓 89 处 `addEventListener` **0 误报**。

#### 【L05】JSX 可见属性硬编码英文拦截：`hermesh/no-unlocalized-jsx-attr`
- **历史真实血案**：Session #81、#89（组件未调 `t()` 直接写英文属性，`locales.test.ts` 对比 JSON 发现不了）。
- **AST 精确边界**：扫描渲染进程非测试 `.tsx` 中 `aria-label`、`title`、`placeholder` 的纯字符串字面量；匹配含 3 个以上连续英文字母的自然语言文本，自动豁免 URL（`http://`、`socks5://`）、主机地址（`localhost`、`127.0.0.1`、`*.example.com`）、配对掩码（`XXXX-XXXX-XXXX`）与快捷键符号。
- **实测对比**：
  - **主干活体抓获**：对 `Network.tsx`、`Pairing.tsx` 等全部技术占位符 **0 误报**，精准抓出 `ImageLightbox.tsx:305`（`aria-label="Previous"`）和 `:388`（`aria-label="Next"`）两处漏译。

---

### 3.2 跨端五语种与 UI 架构不变量规则（合入 `locales.test.ts` 与 `arch.test.ts`）

#### 【L06】iOS SwiftUI 字面量 → `Localizable.xcstrings` 100% 登记校验
- **历史盲区与今日活体血案**：Xcode 即使缺少 `Localizable.xcstrings` 词条也能正常编译通过。实测扫描最新主干，当场抓出 **今日刚合入的 PR #153**（`SessionMigrationViews.swift` 中 `"Large Files"`）以及 `HerAbilities.swift`（`"Install Browser"`、`"Installing…"`）、`HerComposer.swift`（`"Open Remote Page"`）共 **4 处未入库裸英文**。
- **规则实现**：遍历 `apps/ios/Hermesh/Views/**/*.swift`（跳过 `#Preview`、`Demo*`），提取 `Text / Button / Label / navigationTitle / confirmationDialog / alert` 首参字面量（将 `\(...)` 归一为对应格式化槽位，豁免纯符号与专有品牌词如 `Hermesh / GitHub / TestFlight / Claude / Codex`），断言 100% 存在于 `Localizable.xcstrings`。

#### 【L07】全仓四套多语言载体（Desktop + Core + iOS `xcstrings` + `HermeshKit` + `internal/preview`）五语种与格式化槽位严格对齐
- **致命风险防范**：在 iOS `String(format:)` 中，若英文原文是 `%@ · %lld`（对象 + 整数），而某国语言译文误写成 `%1$@ · %2$@`（把整数当 Objective-C 对象指针解引用），真机渲染该行时会**直接 `EXC_BAD_ACCESS` 闪退**！
- **规则实现**：扩展 `locales.test.ts`，在 25ms 内一次性校验 `Localizable.xcstrings`、`HermeshKit/*.lproj/Localizable.strings`、`internal/preview/locales/*.json` 的 `zh / ja / ko / de` 词条完整性与位置化格式符（`%@` vs `%lld`）类型一致性。

#### 【L08】产品劣化术语黑名单扩充
- 在现有禁用“机器 / 编码 agent”基础上，追加历史会话中明确否决并已清理完毕的禁用词（排除历史发版日志 `releases.json`）：`拷贝 ID / 复制 ID / Copy ID / Copy Session ID`、`目录内 / 目录外`、活跃界面中的废弃名 `Gemini CLI`。

#### 【L09】桌面端流光/脉冲/旋转 `@keyframes` 冻结守卫
- **实测数据**：当前桌面端 17 个 CSS 文件共定义了 18 个扫光/闪烁/旋转类 `@keyframes`（如 `app.css` 已有标准 `shimmer-sweep`、`spin`、`dot-wave`，但其他模块又私造了 `bgcSpinArc`、`wk-spin`、`tp-blink`、`fr-sweep`）。
- **规则实现**：在 `arch.test.ts` 锁定现有 `@keyframes` 清单上限；任何新功能需要流光、脉冲或加载旋转时，只准复用 `app.css` 全局统一时钟样式，私自新增 `@keyframes` 直接测试失败。

---

### 3.3 iOS / Swift 性能与稳定性静态门禁（新增 `make lint-swift`，终结 `# Swift has none yet`）

#### 【L10】SwiftUI 60% CPU 发热死循环静态守卫（复现 PR #126 `62625af8`）
- **历史真实血案**：PR #126 查明 iPhone 运行时发烫（Her 页待机 CPU **64.7%**）是因为模型在常驻视图里大量写了 SwiftUI `.repeatForever` 和无暂停 `TimelineView(.animation)`，导致整个页面每帧（60~120Hz）重算视图树；改为 Render Server 驱动的 `LayerLoop / SpriteLoop` 后 CPU 降至 **2.8%~5.0%**。
- **规则与历史回放实测**：
  - 扫描 `apps/ios/Hermesh/Views/**/*.swift`，禁止新增 `.repeatForever`（仅豁免冷启动背景 `Onboarding/Ink.swift` 1 处）及未带 `paused:` 条件的裸 `TimelineView(.animation)`，报错信息直接指引模型改用 `LayerLoop` 或 `SpriteLoop`。
  - **前后实证**：回放到 `62625af8^` 运行该规则，**10ms 内精准揪出 14 处高耗电动画源**；在当前 `HEAD` 运行 **0 误报**。

#### 【L11】会话流禁嵌 `LazyVStack` 切页白屏守卫 + 禁 `try! / as! / \.offset`
- **历史真实血案**：Commit `7e777f3a`（会话流与长回复内嵌 `LazyVStack` 导致切换会话出现整屏空白，需手滑一下才出来）与 PR #155（列表不稳定 ID 导致重绘滚回顶部）。
- **规则与历史回放实测**：
  - 禁止在 `SessionPage.swift`、`HerConversation.swift` 及非独立文件预览路径的会话消息流中使用 `LazyVStack`；
  - 禁止非测试 Swift 代码出现 `try!`、裸 `as!`（当前仅 `Components.swift:380` 1 处存量）、以及 `ForEach(..., id: \.offset)` 或内联 `UUID()`。
  - **前后实证**：回放到 `7e777f3a^` 运行，**当场抓获 `SessionPage.swift:2830, 3597` 两处白屏根因**；当前 `HEAD` 会话流 **0 误报**。

---

### 3.4 Go / Rust / Shell 全仓进程、缓存与安全卫生门禁

#### 【L12】Go 子进程创建（`os/exec.Command*`）托管边界白名单（合入 `arch_test.go`）
- **历史真实血案**：后台任务结束不了、僵尸子进程残留、跨平台耗时失真连续复发 4 轮（#12、#102、#110、#182、#208 / PR #151 `356dad9f`）。
- **规则与故障注入实测**：
  - 使用 `go/ast` 解析全仓导入 `os/exec` 的调用点，将其严格冻结在 `internal/runtime`（跨平台进程组 / Linux cgroup / Windows JobObject 统一托管层）及既有的底层系统安装/签名适配包白名单内；`internal/kernel`（除 `vcs` 外）、`internal/owner`、`internal/herlink`、`pkg/*` 一律禁止裸起子进程。
  - **前后实测**：在 `internal/kernel` 注入 `exec.Command("sleep", "60")` → **`0.10s` 内精准报红**；当前 `HEAD` **0 误报**。

#### 【L13】System Prompt / 环境块组装禁无序 `map` 拼接（KV Cache 命中率守卫，合入 `arch_test.go`）
- **历史真实诉求**：Session #154（机器与项目环境注入顺序一旦随机跳动，每次直接击穿大模型 Prompt Cache，多轮 Token 成本暴增，且普通功能单测根本测不出顺序抖动）。
- **规则与故障注入实测**：
  - 使用 `go/ast` 扫描 `internal/herlink` 与 `internal/runtime`：凡函数内对 `map` 类型变量直接执行 `for range` 且循环体内调用 `WriteString / Fprintf` 组装文本的，直接判定违规（强制先提取 Key 排序后再输出）。
  - **前后实测**：注入无序 `map` 环境拼接函数 → **`0.09s` 精准报红**；当前 `HEAD` **0 误报**。

#### 【L14】全仓公开卫生与 macOS Bash 3.2 兼容性秒级门禁（升级替换局部 `check-public.sh`）
- **历史真实血案与现存盲区**：
  1. 原 [her/tools/check-public.sh](../../her/tools/check-public.sh) 先 `cd her` 再扫 `git ls-files`，导致根目录 `apps/`、`internal/`、`cmd/`、`docs/` 完全没被扫描；
  2. 原密钥正则 `sk-[A-Za-z0-9]{32,}` 实测**漏放**了带连字符与点号的新式密钥（如 #122 曾贴入对话的百炼 `sk-sp-...`、`sk-ant-...`、`sk-proj-...`、`github_pat_...`）；
  3. Commit `fa43d6fd` 因 macOS 自带 `/bin/bash` 为 **3.2 版本**，在 `set -u` 下展开空数组 `"${scratch[@]}"` 直接报 `unbound variable` 炸毁签名打包；实测扫描当前 `HEAD` 又在 `apps/ios/scripts/test-demo-ui.sh`（3 处）与 `her/tools/kernel-simulation.sh`（2 处）抓到了**一模一样的未防护空数组展开隐患**！
  4. Commit `1d286b61`（#177）清理了 74 处内部项目/竞品参考代号（如源码注释与设计文档中的 `finxwork`、`t3code`），目前缺少防止模型再次写回来的自动门禁。
- **规则实现**：新建全仓级 `scripts/ci/check-repo-hygiene.sh` 并挂入顶层 `make lint`（总耗时 `< 0.5 秒`），一次性执行：
  1. 全仓跟踪文件现代密钥格式 + 本机绝对用户路径（`/Users/<realname>`）拦截；
  2. 源码与公开文档内部代号防回流校验（豁免 `docs/governance/` 内部复盘目录）；
  3. 全仓 `*.sh` 脚本 `/bin/bash -n` 语法校验 + Bash 4+ 专有语法（`declare -A` / `mapfile` / `readarray`）拦截 + `set -u` 下空数组 `"${arr[@]}"` 未加 `${arr[@]+"${arr[@]}"}` 防护拦截。

---

## 四、 接入 `make lint` 的统一架构与零负担执行指标

全部 14 条规则无需引入任何新的重型第三方二进制或额外 npm 包，100% 融入你现有的 `make lint` 一步命令闭环：

```text
make lint (总增量耗时 < 1.2 秒，零外部依赖新增)
 ├── lint-go     ──▶ go vet (含 GOOS=windows) + 3平台 staticcheck + go test ./internal/archcheck (含 L12, L13)
 ├── lint-js     ──▶ pnpm -r typecheck + eslint . (含 L01~L05 及冻结基线) + arch.test.ts & locales.test.ts (含 L06~L09)
 ├── lint-rust   ──▶ cargo clippy --workspace --all-targets -- -D warnings
 ├── lint-swift  ──▶ [新增] iOS 性能/白屏/崩溃静态契约快检 (含 L10, L11，耗时 < 0.2s，跨平台在 Linux/Mac 均可跑)
 └── lint-hygiene──▶ [新增] scripts/ci/check-repo-hygiene.sh (含 L14 全仓密钥/路径/Bash 3.2 门禁，耗时 < 0.5s)
```

### 落地顺手清掉的 12 处现存主干潜伏缺陷（随规则 PR 一并修复）
1. **iOS 漏译（4 处）**：补齐 `SessionMigrationViews.swift`（`"Large Files"`）、`HerAbilities.swift`（`"Install Browser"`、`"Installing…"`）、`HerComposer.swift`（`"Open Remote Page"`）的五语种 `Localizable.xcstrings` 词条。
2. **Desktop 漏译（2 处）**：修复 `ImageLightbox.tsx` 硬编码的 `aria-label="Previous" / "Next"` 接入 `t()`。
3. **Desktop 同步关窗竞态（1 处）**：修复 `ScreenPanel.tsx:74` 的 `onClose={() => window.close()}` 为延迟关闭。
4. **macOS Bash 3.2 空数组崩溃隐患（5 处）**：加固 `apps/ios/scripts/test-demo-ui.sh` 与 `her/tools/kernel-simulation.sh` 中 `set -u` 下的空数组安全展开（并顺手消除 `Components.swift:380` 唯一一处 `as!`）。
