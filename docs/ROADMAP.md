# 开发路线图 / 待办清单

本文件是每日迭代任务的工作队列：每次只取一项、做完勾掉、写一行变更摘要。
顺序即优先级，P0 未清空时不新增 P1 之后的条目。

## P0 — 质量地基

- [x] **补单元测试目标**：新增 `Tests/StockBarTests`（swift-testing），覆盖纯逻辑模块：
  - `SymbolMapper.swift`（55 行）：代码转换、交易所后缀、大小写、非法输入
  - `MarketSession.swift`（60 行）：交易时段判定、跨日、周末、边界分钟
  - `DisplayFormat.swift`（40 行）：价格/涨跌幅格式化、小数位、隐藏逻辑
  - `QuoteColors.swift`（46 行）：涨跌配色映射、自定义颜色回退
  > 验收：`swift test` 通过，四个模块每个至少 3 个用例。

- [x] **Provider 请求加超时与重试**：`YahooProvider.swift`、`EastMoneyProvider.swift`、新增 `QuoteHTTP.swift`。
  - 统一 `QuoteHTTPClient`：URLSession 显式 timeout（请求 6s / 资源 12s、`waitsForConnectivity=false`），
    只对超时/连接错误/5xx/429 做指数退避重试（0.4s→0.8s→1.6s，封顶 5s），接口错误与解析失败不重试
  - 东方财富备用接口作为最后一层只请求一次，避免重试叠加；`os.Logger` 区分 timeout / network / http_xxx / api_error / parse_or_empty
  > 验收：断网/慢网情况下不卡死，降级日志能说明是超时还是解析失败。

## P1 — 可用性

- [x] **降级原因可见**：多数据源切换时记录原因，在设置页展示最近一次数据源与降级说明
  - 新增 `SourceStatus`（纯数据结构）承载：生效源、最近一次自动切换的 from/to/原因/时间、连续失败次数
  - `FetchError` 增加 `userFacingReason`（请求超时 / 网络不可用 / 服务端错误 503 / 请求过于频繁 …）
  - 设置页把「当前来源」升级为状态行：降级时显示「东方财富 代班 · Yahoo Finance 请求超时，3 分钟前自动切换」，
    未降级但已失败一次时提示「再失败 1 次切换备用源」
  > 验收：切换/恢复都能在设置页看到人话原因，日志里能查到同样的状态。
- [x] **菜单栏宽度自适应**：长名称、涨跌幅位数变化时不截断
  - 新增 `MenuBarLayout.fittingText`:超宽时从**开头**逐字截断并补省略号,名称先被牺牲、代码与价格留在尾部
  - 设置页新增「菜单栏最大宽度」滑块(120–400pt,默认 200)与「不限制」开关,经 UserDefaults 持久化
  - 裁剪用 `NSFont.menuBarFont` 真实测量,measure 可注入以便单测
  > 验收:长名称股票不再被系统裁掉价格;关掉限制时行为与旧版一致。
- [x] **多符号轮显**：菜单栏按固定间隔轮播自选列表(原「菜单栏宽度自适应」里的多符号部分,独立拆出)
  - 新增 `WatchlistRotation`(纯逻辑):解析逗号/中文逗号/分号/换行分隔的输入,统一大写去重、上限 12 个,
    下标循环推进与越界收敛
  - `QuoteModel` 新增 `watchlist`/`rotationEnabled`/`rotationInterval`(默认 10 秒)/`rotationIndex`,
    每轮刷新把自选列表全部拉一次并缓存到 `watchQuotes`;轮显定时器只切缓存、不额外发请求,
    菜单栏文本/配色/名称都跟 `displayedSymbol` 走
  - 设置页新增「菜单栏轮显自选列表」开关 + 自选输入框 + 切换间隔(5/10/30/60 秒),
    实时提示符号数量与当前正在显示的代码
  > 验收:开启后菜单栏按间隔在自选间切换,不额外增加请求;关掉即回到单符号模式。
- [x] **刷新失败的用户提示**：连续失败时菜单栏图标呈现异常态，菜单内显示下次重试时间
  - 新增 `RefreshStatus`(纯函数):菜单栏图标选择(失败→警告三角,降级→循环箭头)与文案生成
  - `QuoteModel` 记录 `consecutiveRefreshFailures` / `lastFailureReason` / `nextRefreshAt`(休市时清空)
  - 菜单栏失败时显示橙色警告图标(带 tooltip);面板显示「连续失败 N 次:请求超时」与「将在 21:30:05 重试」,
    休市时改为「休市暂停自动刷新,开盘后恢复」
  > 验收:断网后菜单栏与面板都能看出「出问题了、什么时候重试」,恢复后图标与文案自动消失。

## P2 — 项目工程化

- [x] Issue / PR 模板、`CONTRIBUTING.md`（英文）
  - `.github/ISSUE_TEMPLATE/` 新增 `bug_report.yml`(浏览器式表单:实际/期望/复现步骤 + macOS 版本、芯片、数据源、
    日志下拉与必填校验)、`feature_request.yml`(问题场景/期望做法/替代方案/涉及范围)、`config.yml`
    (禁用空白 Issue,把使用问题与安全报告引到 README 与私密 advisory)
  - `.github/pull_request_template.md`:概述、关联 Issue、改动类型、验证命令与结果、检查清单、截图
  - `CONTRIBUTING.md`(英文):构建与测试(解释为何只能 `./scripts/test.sh`)、源码职责表、「把可测逻辑抽成纯函数」
    约定、分支与 PR 规则(受保护 + `check` + squash)、Conventional Commits 表、ROADMAP 工作方式、
    新增数据源步骤、`os.Logger` 插值与 `Package.swift` 参数顺序两个环境坑
  - `pr-check.yml` 新增两步:校验所有 Issue 模板/工作流 YAML 可解析、校验模板含 name/description/body 且
    body 项 type 合法;README 增加「参与贡献」段落
  > 验收:开 Issue 时出现结构化表单;开 PR 时自动带出检查清单;模板写坏会被 CI 拦下。
- [x] **README 英文版**：面向英文读者重写一份，并补上近期新增能力
  - 新增 `README.en.md`：功能清单（含多符号轮显、宽度自适应、失败状态可见）、安装、设置表、代码写法、
    模板占位符、从源码构建、排障、贡献与许可
  - 中文 `README.md` 与英文版顶部互加语言切换链接；中文版补齐「轮显 / 最大宽度 / 失败图标」三条功能、
    两行设置项、排障条目，并把 clone 地址从 SSH 改为 HTTPS
  > 验收：两份 README 都能独立看懂安装与配置，语言链接互相可达。
- [x] **README 截图**：菜单栏 + 面板各一张
  - 2026-11-07 完成，改用**离屏渲染**而不是屏幕截图：`DocSnapshots` 用 `ImageRenderer` 把
    `ContentView` 与 `MenuBarLabel` 渲染成 PNG，示例行情固定（贵州茅台 1341.99，时间与「下次刷新」都冻结），
    因此结果可重复、不需要录屏/辅助功能权限、CI 可跑
  - `StockBar --render-docs-images <dir>` 由 `scripts/screenshots.sh` 包装；新增 3 个用例
    （PNG 合法、两次渲染字节一致、示例行情随语言格式化）
  - 原卡点保留说明：菜单栏面板要点击状态项才出现，`osascript` 无辅助功能权限时报 `-1719`，
    `screencapture` 整条菜单栏还会把用户桌面图标拍进公开仓库
  > 验收：`docs/images/panel.png`、`menubar.png` 在两份 README 中正确显示，且 `./scripts/screenshots.sh` 可重现。
- [x] Homebrew Cask 发布
  - 新增 `Casks/stockbar.rb`:`version` 取自 Release tag、zip 用 `StockBar-#{version}-macOS.zip`,
    `app "StockBar.app"`、`depends_on macos: :ventura`、`livecheck` 走 github_latest、`zap` 清偏好设置,
    `caveats` 说明未公证需右键打开
  - 新增 `scripts/check-cask.sh`(语法 + 下载产物核对 sha256 + 校验包内含可执行文件)与
    `scripts/update-cask.sh <version>`(发布后一键改 version/sha256 并自检)
  - `.github/workflows/cask-check.yml`:改动 `Casks/**` 或两个脚本时自动跑上述核对,防止 cask 指向不存在的产物或旧 sha
  - 中英文 README 增加 Homebrew 安装/升级/卸载说明(Cask 装在主仓库的 `Casks/` 下,`brew tap huandc/stockbar <repo-url>` 即可用,
    不额外维护 tap 仓库)
  > 验收:`ruby -c` 与 `brew style` 通过;`scripts/check-cask.sh` 对 v1.0.0 产物校验一致。
- [x] `swift-format` 配置与 CI 检查
  - 新增 `.swift-format`(基于 6.3 默认配置,改 4 空格缩进、120 列、保留既有换行、不重排 import),
    用 `xcrun swift-format format -i -r` 全量规范化一次(19 个文件,仅空白与折行)
  - 新增 `scripts/format.sh`:默认原地格式化,`--lint` 只检查;`pr-check.yml` 增加「代码格式检查」步骤
    (`lint --strict`),写坏格式的 PR 会被拦住
  - CONTRIBUTING 的风格章节改为「CI 强制」并说明不要在同一个 PR 里重排无关文件
  > 验收:本地跑 `./scripts/format.sh` 后 `git diff` 为空,CI 上 lint 严格模式通过。

## P3 — 国际化(中 / 英)

- [x] **应用内多语言与语言选项**：界面文案支持简体中文与英文,设置页可切换
  - 2026-11-07 完成：`Localization.swift`(AppLanguage 三档 + 以中文原文为 key 的查表器)、
    `Resources/{en,zh-Hans}.lproj/Localizable.strings`(各 76 条)、面板/错误/状态/菜单栏 tooltip 全部改走 `model.tr`/`model.trf`,
    设置页新增语言 Picker;新增 6 个用例(含两份 strings 的 key 集合一致性检查)
  - 语言来源三档：跟随系统 / 简体中文 / English，默认「跟随系统」；选择持久化到 UserDefaults(key `appLanguage`）
  - 资源：`Sources/StockBar/Resources/` 下 `zh-Hans.lproj/Localizable.strings` 与 `en.lproj/Localizable.strings`，
    `Package.swift` 加 `defaultLocalization: "en"` 与 `resources: [.process("Resources")]`，运行时用 `Bundle.module`；
    不用 Xcode String Catalog（SwiftPM 下 `.xcstrings` 支持不稳），保持纯文本 strings 便于 review 与 CI 校验
  - 覆盖范围：面板全部标签/按钮/占位提示、`FetchError.errorDescription` 与 `userFacingReason`、`SourceStatus.summary`
    的「XX 代班 · 原因,3 分钟前自动切换」、`RefreshStatus` 的「下次刷新 / 将在 … 重试 / 休市暂停」、菜单栏模板占位符说明
  - 关键难点：这些文案现在硬编码在没有 Bundle 上下文的纯函数里 → 改成接收 `Localization` 值（内部持有 bundle + locale），
    测试注入固定 bundle，避免测试依赖系统语言
  - 切换即时生效：菜单栏与面板都从 `@Published var appLanguage` 取文案，切换后无需重启；若个别系统 API 缓存，
    在其文档里标注需重启
  - 测试：①两份 strings 的 key 集合必须完全一致（缺失即失败，防止漏翻）②按 `en` / `zh-Hans` 各取若干关键文案断言
    ③`FetchError` 六种原因在两语言下都非空 ④切换语言后 `menuBarText` 与状态行变化
  - 验收：设置里切到 English，面板、错误提示、降级状态、失败重试文案全为英文且无中文残留；切回中文恢复；
    `./scripts/test.sh` 通过；新增 key 一致性检查接入 `pr-check.yml`（或单测）"
## P4 — 功能扩展

- [x] **价格提醒**:上破 / 下破阈值时在菜单栏显示铃铛、面板标出触发原因,价格回到阈值另一侧自动复位
  - 2026-11-08 完成:`PriceAlert.swift`(`AlertDirection` + `PriceAlert` + 纯函数 `AlertEvaluator`),
    `isArmed` 状态机避免「一直高于阈值就每轮重复提醒」;`QuoteModel` 持久化到 UserDefaults(key `priceAlerts`),
    每次刷新后用当前行情(轮显缓存 + 当前只)评估;菜单栏加铃铛、面板列触发行、设置页可增删;新增 7 个用例
- [x] **分时迷你走势图**:面板里画本次运行的采样走势
  - 2026-11-09 完成:`PriceTrend.swift`(定长采样 `maxSamples = 120`、同时间点覆盖、归一化为 0–1 坐标),
    `QuoteModel` 按代码分桶记录成功刷新(轮显也记录),`ContentView` 用 `Path` 画 34pt 高的折线并按涨跌着色;
    明确只保留内存(行情接口不分时数据,不做磁盘缓存),点数不足 2 或不涨不跌时不画;新增 5 个用例
- [x] **发布 v1.1.0**:把双语、轮显、提醒、Cask 打包成一个版本,更新 `Casks/stockbar.rb`
  - 2026-11-10 完成:从 main(`49c856b`)推 `release/v1.1.0` 触发 `release.yml`,产出
    Release `v1.1.0` 与 `StockBar-1.1.0-macOS.zip`(339,398 字节,sha256 `f6add5a9…f0713c`),
    发布说明由 `git-cliff` 从 Conventional Commits 生成;`Casks/stockbar.rb` 版本与 sha256 同步更新

## P5 — 打磨与可维护性

> 说明:v1.1.0 之后 ROADMAP 已清空,以下三条是按「用户提 Issue 时会缺什么」和「设置项变多后的长期成本」挑的,
> 没有用户明确要求,属于维护者视角的待办;优先级低于任何用户直接提出的需求。

- [x] **诊断信息一键复制**:设置页把版本、数据源状态、连续失败次数与关键设置复制到剪贴板,减少 Issue 来回问
  - 2026-11-11 完成:`Diagnostics.swift`(`DiagnosticsSnapshot` 纯数据 + `DiagnosticsReport.text` 纯函数,
    标签用英文、时间用 ISO 8601 带时区;版本读 `CFBundleShortVersionString`,本地运行回退 `dev`),
    `QuoteModel.diagnosticsSnapshot/diagnosticsText`,`ContentView` 设置页底部「复制诊断信息」按钮(NSPasteboard,2 秒成功提示);
    明确只含版本/状态/设置,不含历史记录与自选列表内容;新增 4 个用例
- [x] **设置导入导出**:把全部设置序列化成一份 JSON,支持导出/导入,方便换机与多机同步
  - 2026-11-12 完成:`SettingsTransfer.swift`(`SettingsSnapshot` 带 `settingsVersion`;手写解码让缺字段取默认值、
    多余字段忽略,旧导出仍可导入),`sanitized()` 把未知数据源/越界宽度/坏时段/非法提醒收敛到可用值而不是整份失败,
    `SettingsTransfer.encode/decode` 为纯函数;`QuoteModel.settingsSnapshot/exportSettingsText/importSettings/apply`
    返回实际改动字段数;`ContentView` 设置页「设置备份」区:复制 JSON 与从剪贴板导入,失败时保留原设置并提示原因;
    新增 5 个用例(往返、缺字段、越界收敛、空时段关开关、错误分支)
- [x] **菜单栏点击行为可配置**:默认弹面板,可改成「立即刷新」或「切到下一个符号」
  - 2026-11-27 完成:SwiftUI 的 `MenuBarExtra` 只支持「点一下弹面板」,改用自建 `StatusItemController`
    (NSStatusItem + `ClickableHostingView` 接管左右键 + NSPopover 承载 `ContentView`),
    `MenuBarClickAction` 三档(left 键行为)与设置页选择器,右键始终打开面板;
    宽度按 SwiftUI 内容 `fittingSize` 动态调整;新增 `--status-self-test` 自检(锁屏/CI 下验证菜单栏项与面板)

- [x] **发布 v1.2.0**:收齐下一批功能后按 v1.1.0 的流程发版
  - 2026-11-29 完成:从 main(`3dd6324`)推 `release/v1.2.0` 触发 `release.yml`,run `46265166726` success,
    产出 Release `v1.2.0` 与 `StockBar-1.2.0-macOS.zip`(390,800 字节,sha256 `3dd7ea86…253d`);
    Cask 版本与 sha256 同步,Release 说明由 git-cliff 生成(含 v1.1.0 之后的轮显/提醒/走势/诊断/备份/点击行为)


## P6 — 体验细节

> 说明:P5 与 v1.2.0 收尾后再次清空,以下按「日常使用最常被卡住的地方」挑,仍属维护者视角待办。

- [x] **冷启动先显示上次行情**:上次成功拉到的报价存本地,启动或断网时先顶上,避免面板空白
  - 2026-11-30 完成:`QuoteCache.swift`(按代码大写键存 `CachedQuote{quote, savedAt}`,上限 24 只、
    7 天过期,超限按保存时间淘汰;`key()` 去空白并大写),`QuoteModel` 启动与切换标的时 `seedFromCache`
    (轮显模式顺带填 `watchQuotes`),刷新成功 `remember()` 覆盖并清 `isShowingCachedQuote`;
    面板在缓存占位时提示「显示的是上次保存的行情,正在刷新…」;新增 5 个用例(取回、空代码、上限淘汰、过期清理、JSON 往返)
- [x] **系统通知提醒**:价格提醒触发时同时发一条本地通知(现在只有菜单栏铃铛,不注意会漏)
  - 2026-12-01 完成:`AlertNotifier.swift`(`AlertNotifierContent.message` 纯函数拼文案;
    `AlertNotifier` 封装 UNUserNotificationCenter,无 bundle identifier 时静默跳过),
    设置页开关「触发时发系统通知」(第一次开启请求权限,被拒回退开关并提示去系统设置),
    `QuoteModel.setAlertNotifications` 与 evaluateAlerts 触发后 `postNotificationIfNeeded`;新增 3 个文案用例
- [x] **发布 v1.3.0**:收齐下一批功能后按既有流程发版
  - 2026-12-01 完成:从 main(`5c8f5a0`)推 `release/v1.3.0`,首次 run `46651815463` 在 macOS runner
    排队 15 分钟后被取消(无 runner 分配),`rerun` 后成功;产出 Release `v1.3.0` 与
    `StockBar-1.3.0-macOS.zip`(424,042 字节,sha256 `5f060803…5b6b`);Cask 版本与 sha256 同步


## P7 — 稳定性与日常体验

> 说明:v1.3.0 之后再次清空,以下按「长时间挂着时哪里会出问题」挑,仍属维护者视角待办。

- [x] **连续失败后退避**:断网或接口异常时不要按用户设定的间隔一直打,逐步拉长,恢复后立即回到设定值
  - 2026-12-02 完成:`RefreshBackoff.interval(base:consecutiveFailures:)` 纯函数(失败 ≥2 次起 2×、4×、8×…
    至多 300 秒,基线至少 3 秒),`QuoteModel.effectiveRefreshInterval` 接入 `restartTimer` 与 `timedRefresh`
    (窗口内直接跳过),每次刷新结束按失败数重排下一次;面板「下次刷新」时间反映真实退避;新增 5 个用例
- [x] **面板显示自选列表**:轮显开启时在面板里列出各符号行情,点一行切换焦点
  - 2026-12-03 完成:`WatchlistSummary.swift`(`rows(symbols:quotes:)` 纯函数:价格 `%.2f`、涨跌幅 `%+.2f%%`、
    无行情显示占位符「—」、`index(of:in:)` 给点击切焦用),`QuoteModel.watchlistRows` 与 `focusRotationSymbol`
    (切 `rotationIndex` 并用缓存立刻更新面板、重置轮显计时),面板在行情区下方渲染可点行(当前项高亮、涨跌着色);
    `DocSnapshots.seedPreview` 增加 `watchlist:` 参数,文档图里带上三只自选;新增 4 个用例
- [x] **发布 v1.4.0**:收齐下一批功能后按既有流程发版
  - 2026-12-04 完成:从 main(`74b41d4`)推 `release/v1.4.0` 触发 `release.yml`,run `47340276904` 首次即 success,
    产出 Release `v1.4.0` 与 `StockBar-1.4.0-macOS.zip`(440,780 字节,sha256 `0f961319…2120`);
    Cask 版本与 sha256 同步,Release 说明由 git-cliff 生成(含面板自选列表、退避刷新等)

## P8 — 自检与设置整理

> 说明:P7 与 v1.4.0 收尾后清空,以下按「用户排查问题时最费时间的地方」挑,仍属维护者视角待办。

- [x] **数据源连通性自检**:设置里点一下就知道 Yahoo / 东方财富 各自能不能连、要多久
  - 2026-12-05 完成:`ProviderCheck.swift`(`ProviderCheckResult` 记录成功/耗时/已本地化的失败原因,
    `probeSymbol` 按数据源取 AAPL / 600519.SS),`QuoteModel.runProviderCheck()` 逐个探测,
    设置页数据源区「测试连接」按钮与结果行(失败橙色);新增 4 个用例。
    顺带修文档图渲染:预览模型不再排定时器、`symbol` didSet 在预览模式下不写 UserDefaults 也不发请求
    —— 之前 `--render-docs-images` 会顺手触发真实刷新,导致渲染耗时 20 秒/张且结果不稳定
- [x] **设置项分组折叠**:设置页已十来组,滚动后仍长
  - 2026-12-07 完成:把低频的「诊断」「设置备份」收进 `DisclosureGroup`「高级工具」,默认折叠,
    基本设置(代码/数据源/刷新/外观/提醒)保持常显;新增「设置页能离屏渲染」用例,
    用 `ImageRenderer` 渲染 380pt 宽断言尺寸,防止折叠布局在无窗口环境下求值出错
- [x] **发布 v1.5.0**:收齐下一批功能后按既有流程发版
  - 2026-12-06 完成:从 main(`0b3eb3e`)推 `release/v1.5.0`,run `47653912721` 首次 success;
    产出 Release `v1.5.0` 与 `StockBar-1.5.0-macOS.zip`(451,802 字节,sha256 `9c6eb8f5…9c86`),
    Cask 版本与 sha256 同步,说明由 git-cliff 生成(含 #37 数据源自检等)

## P9 — 菜单栏与展示

> 说明:P8 与 v1.5.0 收尾后清空,以下按「菜单栏还能少占多少宽度」「面板还能少点什么」挑,仍属维护者视角待办。

- [x] **菜单栏精简格式**:新增「仅涨跌幅」与「仅涨跌箭头」两种格式,给想省菜单栏宽度的场景
  - 2026-12-08 完成:`MenuBarFormat` 增加 `.percent`(如 `+0.61%`)与 `.arrow`(▲/▼/–),
    菜单栏文本拼装抽成纯函数 `MenuBarText.render(format:code:name:quote:template:)`,
    `QuoteModel.rawMenuBarText` 改为调用它;新增 `MenuBarTextTests` 5 用例(基本格式、涨跌幅、箭头方向、模板回退、无行情占位)
- [x] **自选行内迷你走势**:面板自选列表每行画一条小折线(复用本次运行的采样)
  - 2026-12-09 完成:`WatchlistRow` 增加 `sparkline: [CGPoint]`(由 `PriceTrend.normalizedPoints()` 归一化),
    `WatchlistSummary.rows` 增加 `trends:` 参数,`QuoteModel.watchlistRows` 传入 `trends`;
    行内在价格前画 44×12 折线、颜色按涨跌,采样不足两点时留空占位保持对齐;
    文档图补两只样例走势;新增 1 个用例(点数、首点、缺采样为空)
- [x] **发布 v1.6.0**:收齐下一批功能后按既有流程发版
  - 2026-12-11 完成:从 main(`bf24fd3`)建 `release/v1.6.0`,run `48799265475` 首次 success
    (分支用 REST `POST /git/refs` 建,当时 SSH push 挂起 20 分钟);
    产出 Release `v1.6.0` 与 `StockBar-1.6.0-macOS.zip`(460,430 字节,sha256 `f7ce430d…3b76`),
    Cask 版本与 sha256 同步,说明由 git-cliff 生成(含 #40 菜单栏精简格式、#41 自选行内折线)

## P10 — 自选与排序

> 说明:P9 与 v1.6.0 收尾后清空,以下按「轮显用户最常抱怨的细节」挑,仍属维护者视角待办。

- [x] **自选列表可排序**:面板里右键一行上移/下移,轮显顺序随之调整
  - 2026-12-12 完成:`WatchlistRotation.move(in:from:to:)` 纯函数(越界/原地不动原样返回),
    `QuoteModel.moveWatchlistItem(from:to:)` 写回 `watchlist`(自动持久化)并按原焦点重算 `rotationIndex`、
    重置轮显计时;面板每行加右键菜单(首/末项对应按钮禁用);新增 3 个用例
- [x] **发布 v1.7.0**:收齐下一批功能后按既有流程发版
  - 2026-12-15 完成:从 main(`1e4a299`)推 `release/v1.7.0`,run `49545815323` 首次 success;
    产出 Release `v1.7.0` 与 `StockBar-1.7.0-macOS.zip`(495,610 字节,sha256 `2fd05dbc…9a0a`),
    Cask 版本与 sha256 同步,说明由 git-cliff 生成(含 #43 自选排序、#44 恢复默认、#45 设置搜索)

## P11 — 设置维护

> 说明:设置页越来越长,除了搜索,「改乱了怎么回去」也是真问题;这一组先把恢复默认做掉。

- [x] **恢复默认设置**:高级工具里一键回到出厂值,先确认再生效,历史记录保留
  - 2026-12-13 完成:`SettingsSnapshot.defaults`(等于全默认构造),复用已有的
    `QuoteModel.apply(_:)` 计算改动项数;确认弹窗用 `confirmationDialog`(destructive 按钮),
    恢复后 `loadDrafts()` 让界面同步,提示「已恢复 N 项设置」;新增 1 个用例
    (默认值合法且过 `sanitized()` 不被改动)
- [x] **设置项搜索**:设置页顶部加搜索框,输入关键字列出匹配的组,点击滚动定位(不做整页过滤,避免重构内联布局)
  - 2026-12-14 完成:`SettingsSearch.swift`(11 个分组的 id/标题/关键词索引,`matches(_:)` 忽略大小写与首尾空白),
    `SettingsView` 包一层 `ScrollViewReader`:搜索框 + 命中列表 + 无命中提示,点击 `proxy.scrollTo(id)` 定位;
    各分组标题挂 `.id(...)`(数据源/刷新/格式/点击行为/宽度/轮显/语言/配色/提醒/高级工具);
    新增 5 个用例(空查询、中文标题、英文关键词大小写、无命中、id 唯一)

## P12 — 菜单栏显示细节

> 说明:P11 与 v1.7.0 收尾后清空,以下按菜单栏占用空间与自选操作挑,仍属维护者视角待办。

- [x] **菜单栏仅图标**:格式新增「仅图标」,用按涨跌着色的趋势图标代替文字,菜单栏拥挤时只留方向色
  - 2026-12-16 完成:`MenuBarFormat.icon`(标签「仅图标」/「Icon only」),`MenuBarText.render` 在该格式返回空串且不依赖行情;
    `MenuBarLabel` 渲染 `chart.line.uptrend.xyaxis` 图标并沿用涨跌配色,附本地化辅助功能标签;
    设置搜索加入「图标」关键词,中英 README 同步;新增 1 个用例并更新格式枚举断言
- [x] **自选列表拖拽排序**:面板里除右键上移/下移外,支持直接拖动一行调整顺序,顺序同步到轮显
  - 2026-12-17 完成:`WatchlistRotation.move(symbol:onto:in:)` 按符号定位拖拽目标(未知/原地不动原样返回),
    `QuoteModel.moveWatchlistItem(symbol:onto:)` 复用焦点保持与轮显重排逻辑;面板自选行改用
    `.draggable(row.symbol)` + `.dropDestination(for: String.self)` 接住拖放,帮助提示与中英 README 同步;
    新增 1 个用例(上拖/下拖/原地/未知符号)
- [x] **菜单栏轮显快速暂停**:菜单栏点击行为新增「暂停/继续轮显」,临时停在当前符号,不丢自选顺序
  - 2026-12-19 完成:`MenuBarClickAction.toggleRotationPause` + `QuoteModel.toggleRotationPause()` 在轮显时停/启自动切换
    (未开启轮显时退化为立即刷新),`isRotationPaused` 为运行期状态,不写入设置;暂停后停掉轮显定时器,
    已排队的一拍也会跳过,刷新仍会更新当前符号;菜单栏显示暂停标记,面板自选区显示提示与「继续轮显」按钮;
    设置搜索、中英 README 与文案同步;新增 1 个用例并扩充点击行为枚举断言

## P13 — 发布 v1.8.0 与行情分享

> 说明:P12 的三项功能已合入 main,先发 v1.8.0;其余是发布后的维护者视角待办。

- [x] **发布 v1.8.0**:收齐 P12 三项功能(仅图标、拖拽排序、轮显暂停)后按既有流程发版
  - 2026-12-20 完成:从 main(`f718e28`)推 `release/v1.8.0`,run `50628657452` 首次 success;
    产出 Release `v1.8.0` 与 `StockBar-1.8.0-macOS.zip`(510,308 字节,sha256 `e21be146…8342`),
    Cask 版本与 sha256 同步,说明由 git-cliff 生成(含 #47 仅图标、#48 拖拽排序、#49 轮显暂停)
- [x] **复制当前行情**:面板加一键复制,复制名称、代码、价格与涨跌幅,便于粘贴分享
  - 2026-12-21 完成:新增 `QuoteShare.text(quote:name:)` 生成单行「名称 (代码) 价格 涨跌幅」,
    名称空白折叠、无名称或与代码相同则只留代码;面板右上角加复制按钮(无行情时禁用),
    用 `NSPasteboard` 写入并在 2 秒内把图标换成对勾反馈;中英文案与 README 同步;新增 3 个用例。
    同时修复:重拍文档图时发现自选行被拖放目标样式染成黄色高亮;`DocSnapshots` 通过 `isSnapshotRendering`
    环境值在离屏渲染时跳过拖放修饰符,正常界面仍可拖拽,`panel.png` 已重拍
- [x] **打开行情详情页**:按当前数据源打开 Yahoo Finance / 东方财富的当前代码行情页
  - 2026-12-22 完成:新增 `QuoteDetailsLink.url(for:provider:)`,Yahoo 用 `finance.yahoo.com/quote/<code>/`,
    东方财富按市场拼 `quote.eastmoney.com` 的 `sh` / `sz` / `bj` / `hk` / `us` 路径
    (港股补零到 5 位,北交所按 `.BJ` 后缀或无后缀 4/8/9 开头区分);`QuoteModel.quoteDetailsURL`
    用当前生效数据源与 `displayedSymbol`,面板右上角加外链按钮经 `NSWorkspace` 打开,无效代码时禁用;
    中英文案、README 与文档图同步;新增 4 个用例

## P14 — 代码输入体验

> 说明:P13 的发布与详情页完成后清空;这一组先处理从行情软件复制来的常见交易所写法,其余为维护者视角待办。

- [x] **常见交易所前后缀写法**:支持 `SH600519` / `600519.SH`、`SZ000001`、`BJ920001`、`HK00700` 等输入,保存时统一成 Yahoo 风格并用于自选、提醒与详情链接
  - 2026-12-24 完成:新增 `SymbolMapper.canonicalSymbol(_:)` 处理沪市 `.SH`→`.SS`、港交所前缀/后缀补零,
    无法识别的输入原样返回;设置保存、初始代码、自选列表、提醒、设置导入和详情链接统一使用规范化结果;
    中英 README 同步;新增 3 个用例(符号规范化、自选去重、设置导入),并给详情链接用例补上前后缀断言
- [x] **自选行右键操作**:自选行右键菜单增加「复制行情」「打开行情页」,复用现有纯函数
  - 2026-12-25 完成:自选行 `.contextMenu` 顶部新增「复制行情」「打开行情页」,分别复用 `QuoteShare` 与 `QuoteDetailsLink`
    (按当前生效数据源、规范后的代码生成链接);无行情或链接无效时禁用对应项,原有上移/下移保留并加分隔线;
    `QuoteModel.quoteDetailsURL(for:)` 接受任意代码;帮助提示与中英文案、README 同步
- [x] **提醒阈值输入提示**:价格输入非法或非正数时给出明确提示,而不是静默不添加
  - 2026-12-26 完成:新增 `AlertThresholdInput`(空输入、非数字、NaN/无穷、零/负数统一校验,返回中英提示),
    `SettingsView` 在价格输入框下方实时提示并禁用「添加」,`addAlertDraft` 复用同一校验;
    中英 README 与文案同步;新增 3 个用例

## P15 — 历史与提醒维护

> 说明:P14 的输入提示完成后清空;这一组先处理代码历史管理,其余为维护者视角待办。

- [x] **清空历史记录**:设置页代码输入框的历史菜单底部加「清空历史记录」,清空后当前代码不受影响
  - 2026-12-27 完成:抽出 `SymbolHistory.adding(_:to:)` 纯函数(最新在前、大小写去重、上限 10 条),
    `QuoteModel.recordHistory` 改用它;`clearSymbolHistory()` 清空并删除 `symbolHistory` 默认值,
    历史菜单底部新增 destructive 按钮;中英文案、README 同步;新增 3 个用例
- [x] **测试通知**:设置页加「发送测试通知」按钮,立即验证系统通知权限与文案
  - 2026-12-28 完成:`AlertNotifierContent.testMessage(localization:)` 提供中英测试文案;
    `QuoteModel.sendTestNotification()` 请求系统授权并发送,无 bundle 或授权被拒时返回 false;
    设置页通知开关开启后显示「发送测试通知」按钮与结果提示;README 同步;新增 1 个用例
- [x] **菜单栏显示货币符号**:价格格式可选显示 ¥ / $ / HK$ 等货币前缀,跨市场更醒目
  - 2026-12-30 完成:新增 `CurrencySymbol.prefix(currency:symbol:)`(USD / CNY / HKD / EUR / GBP 等映射,
    货币代码缺失时按股票代码后缀兜底);`MenuBarText.render` 加 `showsCurrency` 参数,标准格式与自定义 `{price}` 都带前缀;
    新增持久化设置 `menuBarShowsCurrency`(默认关闭,进 `SettingsSnapshot` 导入导出),设置页加勾选项与示例,
    设置搜索加「货币 / currency」;东方财富行情按市场号补上 `currency`;中英 README 同步;新增 4 个用例

## P16 — 发布 v1.9.0 与下一批

> 说明:P15 的货币符号完成后清空;v1.8.0 之后已有 8 项功能,先发 v1.9.0,其余为后续维护者视角待办。

- [x] **发布 v1.9.0**:收齐 v1.8.0 后八项功能按既有流程发版
  - 2026-12-31 完成:从 main(`7984897`)推 `release/v1.9.0`,run `52969322342` 首次 success;
    产出 Release `v1.9.0` 与 `StockBar-1.9.0-macOS.zip`(535,914 字节,sha256 `864d6783…2b0e`),
    Cask 版本与 sha256 同步;说明由 git-cliff 生成(#51–#58:复制、详情页、代码写法规范化、
    自选右键、阈值提示、清空历史、测试通知、货币符号)
- [ ] **提醒支持百分比阈值**:除绝对价格外,也可按涨跌幅设置上破 / 下破提醒
- [ ] **登录时启动**:设置页增加登录项开关(SMAppService),不用每次手动打开

## 已完成

- [x] 2026-08-14 初版：菜单栏展示、多数据源（Yahoo / 东方财富）、格式与配色可配置
- [x] 2026-08-21 仅交易时段自动刷新；交易时段可配置
- [x] 2026-10-23 新增 `Tests/StockBarTests`（swift-testing，23 个用例 / 4 个 suite）与 `scripts/test.sh`，CI 增加单元测试步骤
- [x] 2026-10-26 数据源请求加显式超时与指数退避重试，降级日志可区分超时/网络/接口/解析；新增 12 个用例（假传输层，无网络依赖）
- [x] 2026-10-27 数据源降级原因可见：新增 `SourceStatus` 记录切换 from/to/原因/时间与失败计数，设置页展示人话状态行；新增 8 个用例
- [x] 2026-10-28 菜单栏宽度自适应:新增 `MenuBarLayout` 按最大宽度从开头截断(保留代码与价格),设置页加 120–400pt 滑块与不限制开关;新增 8 个用例
- [x] 2026-10-29 刷新失败的用户提示:菜单栏失败显示橙色警告图标,面板显示连续失败原因与下次重试时间,休市提示暂停;新增 7 个用例
- [x] 2026-10-30 多符号轮显:菜单栏按间隔轮播自选列表,每轮统一拉取并缓存,切换只读缓存;新增 8 个用例
- [x] 2026-10-31 工程化入口:Issue 表单(问题反馈/功能建议)+ PR 模板 + 英文 CONTRIBUTING,并把模板校验接进 CI
- [x] 2026-11-02 接入 swift-format:统一 4 空格/120 列并全量格式化,CI 增加 lint --strict 检查与 scripts/format.sh
- [x] 2026-11-03 README 英文版:新增 `README.en.md`(补齐轮显/宽度/失败状态),中英文互加语言切换,中文版同步新能力并改用 HTTPS clone;截图因环境无屏幕录制权限拆为独立条目
- [x] 2026-11-04 Homebrew Cask:新增 Casks/stockbar.rb(含 livecheck/zap/caveats)与 check/update 两个脚本,CI 在改动 cask 时核对版本与 sha256
- [x] 2026-11-07 应用内多语言:中英双语 strings + 设置页语言开关(跟随系统/中文/English),错误与状态文案按语言取;新增 key 一致性测试
- [x] 2026-11-07 README 截图:新增 DocSnapshots 离屏渲染(ImageRenderer)与 scripts/screenshots.sh,生成菜单栏/面板两张图并嵌入中英 README;新增 3 个确定性用例
- [x] 2026-11-08 价格提醒:新增 PriceAlert/AlertEvaluator(带复位状态机),菜单栏铃铛 + 面板触发行 + 设置页增删,设置页改为可滚动;新增 7 个用例
- [x] 2026-11-09 分时小走势:新增 PriceTrend(定长采样/归一化),面板画本次运行的折线并按涨跌着色,文档图同步更新;新增 5 个用例
- [x] 2026-11-10 发布 v1.1.0:release 分支触发打包与 Release(资产 339KB),Cask 版本与 sha256 同步,git-cliff 生成发布说明
- [x] 2026-11-11 诊断信息一键复制:新增 `Diagnostics`(纯函数快照渲染),设置页按钮把版本/数据源状态/失败次数/设置复制进剪贴板;新增 4 个用例
- [x] 2026-11-12 设置导入导出:新增 SettingsTransfer(带版本号的可移植 JSON,非法值收敛),设置页支持复制/导入并报告改动项数;新增 5 个用例
- [x] 2026-11-27 菜单栏点击行为可配置:改用自建 NSStatusItem + NSPopover,左键行为可选(弹面板/刷新/切符号),右键始终开面板;新增点击行为用例
- [x] 2026-11-29 发布 v1.2.0:release 分支触发打包与 Release(390,800 字节),Cask 版本与 sha256 同步,git-cliff 生成发布说明
- [x] 2026-11-30 冷启动先用缓存行情:新增 QuoteCache(按代码缓存报价,24 只上限/7 天过期),启动与换标的时先显示并标注「上次保存」;新增 5 个用例
- [x] 2026-12-01 价格提醒支持系统通知:提醒触发时可弹本地通知,设置页开关+权限请求,无 bundle 时静默跳过;新增 3 个文案用例
- [x] 2026-12-01 发布 v1.3.0:release 分支触发打包与 Release(424,042 字节),首次排队被取消后 rerun 成功,Cask 版本与 sha256 同步
- [x] 2026-12-02 连续失败后退避:新增 RefreshBackoff(失败 2 次起指数拉长至 5 分钟上限),刷新定时器与「下次刷新」时间按真实间隔重排;新增 5 个用例
- [x] 2026-12-03 面板自选列表:轮显开启时列出各符号价格与涨跌幅,点一行切焦点(高亮当前项);新增 WatchlistSummary 与 4 个用例
- [x] 2026-12-04 发布 v1.4.0:release 分支一次跑通,产出 440,780 字节资产,Cask 版本与 sha256 同步
- [x] 2026-12-05 数据源连通性自检:设置页一键探测两个数据源(耗时/失败原因),顺带修掉文档图渲染会触发真实刷新导致的不确定性;新增 4 个用例
- [x] 2026-12-06 发布 v1.5.0:release 分支触发打包与 Release(451,802 字节),Cask 版本与 sha256 同步
- [x] 2026-12-07 设置页高级工具折叠:诊断与设置备份默认收起,新增设置页离屏渲染用例
- [x] 2026-12-08 菜单栏精简格式:新增「仅涨跌幅」「仅涨跌箭头」并抽出纯函数 MenuBarText,菜单栏可只显示方向;新增 5 个用例
- [x] 2026-12-09 自选行内迷你走势:面板自选每行加 44×12 折线(按涨跌着色、采样不足留空),文档图同步;新增 1 个用例
- [x] 2026-12-11 发布 v1.6.0:release 分支触发打包与 Release(460,430 字节),Cask 版本与 sha256 同步
- [x] 2026-12-12 自选列表可排序:面板右键上移/下移,写回 watchlist 并保持焦点,新增 3 个用例
- [x] 2026-12-13 恢复默认设置:高级工具里一键还原出厂值(带确认),复用 apply 并报告改动项数;新增 1 个用例
- [x] 2026-12-14 设置项搜索:设置页顶部搜索框 + 分组跳转列表(点击滚动定位),新增 SettingsSearch 索引与 5 个用例
- [x] 2026-12-15 发布 v1.7.0:release 分支触发打包与 Release(495,610 字节),Cask 版本与 sha256 同步
- [x] 2026-12-16 菜单栏仅图标:格式新增「仅图标」,趋势图标沿用涨跌配色并附辅助功能标签;中英文案、设置搜索与文档同步,新增 1 个用例
- [x] 2026-12-17 自选列表拖拽排序:面板自选行可直接拖动换位,焦点与轮显顺序保持;新增符号定位重排逻辑与 1 个用例
- [x] 2026-12-19 菜单栏轮显快速暂停:点击菜单栏可暂停/继续轮显并保持当前符号,菜单栏与面板显示暂停状态;新增 1 个用例
- [x] 2026-12-20 发布 v1.8.0:release 分支触发打包与 Release(510,308 字节),Cask 版本与 sha256 同步
- [x] 2026-12-21 复制当前行情:面板右上角一键复制「名称 (代码) 价格 涨跌幅」并短暂显示对勾;重拍文档图并修复拖放高亮污染;新增 3 个用例
- [x] 2026-12-22 打开行情详情页:面板右上角外链按钮按当前生效数据源打开 Yahoo Finance / 东方财富对应页面;新增 4 个用例
- [x] 2026-12-24 交易所前后缀代码规范化:保存时把 SH600519 / 600519.SH 等写法统一成 Yahoo 风格,自选/提醒/详情链接同步使用
- [x] 2026-12-25 自选行右键操作:右键菜单新增「复制行情」「打开行情页」,复用 QuoteShare 与 QuoteDetailsLink,无行情/无效链接时禁用
- [x] 2026-12-26 提醒阈值输入提示:非数字/非正数实时提示并禁用「添加」,新增 AlertThresholdInput 与 3 个用例
- [x] 2026-12-27 清空历史记录:历史菜单底部新增 destructive 按钮,抽出并测试 SymbolHistory 去重/上限逻辑
- [x] 2026-12-28 测试通知:设置页在通知开关开启后可发送测试通知,立即验证权限与中英文案
- [x] 2026-12-30 菜单栏货币符号:可选在价格前显示 ¥ / $ / HK$ 等符号,默认关闭;东方财富按市场号补上货币代码
- [x] 2026-12-31 发布 v1.9.0:release 分支触发打包与 Release(535,914 字节),Cask 版本与 sha256 同步
