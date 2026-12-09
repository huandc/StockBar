# StockBar 📈

> 纯菜单栏 Mac 股票行情应用:菜单栏实时显示股价,涨跌一目了然。

[English](README.en.md) · [简体中文](README.md)

[![Build & Release](https://github.com/huandc/StockBar/actions/workflows/release.yml/badge.svg)](https://github.com/huandc/StockBar/actions/workflows/release.yml)

数据来源:默认 [Yahoo Finance](https://finance.yahoo.com/),可在设置中切换**东方财富**,均免费、无需 API Key。

## 📸 界面

| 菜单栏 | 面板 |
| --- | --- |
| ![菜单栏](docs/images/menubar.png) | ![面板](docs/images/panel.png) |

> 图片由 `./scripts/screenshots.sh` 用应用自身的视图离屏渲染生成(`DocSnapshots`),不是屏幕截图,
> 因此不需要录屏权限、结果可重复;真实使用效果与之相同。

## ✨ 功能

- 菜单栏常驻显示,格式可配:价格 / 代码+价格 / 名称+价格 / 自定义模板
- 多数据源:Yahoo / 东方财富,主源失败自动切换备用源
- 配色:绿涨红跌 / 红涨绿跌 / 自定义涨跌平三色
- 支持美股、A 股、港股,代码历史记录一键切换
- 自动刷新 5 / 10 / 30 / 60 秒可选,仅交易时段自动刷新(休市暂停,手动刷新不受影响)
- **多符号轮显**:菜单栏按间隔轮播自选列表,切换只读缓存、不额外发请求
- **宽度自适应**:名称过长时从开头截断,价格与代码始终可见
- **失败状态可见**:刷新失败时菜单栏出现警告图标,面板给出原因与下次重试时间
- **价格提醒**:上破 / 下破阈值时菜单栏显示铃铛、面板标出触发原因,价格回到另一侧后自动恢复;可开启系统通知,离开屏幕也不漏
- **分时小走势**:面板按本次运行的刷新采样画一条走势线(仅内存,重启后重新累积;行情接口本身不提供分时数据)
- **冷启动不空白**:上次拉到的行情存本地,启动或断网时先显示(注明「上次保存」),拿到新数据后自动覆盖
- **面板自选列表**:轮显开启时面板直接列出各符号的价格与涨跌幅,点一行把焦点切过去;每行带一条行内迷你走势
- **断网退避**:连续失败时自动拉长刷新间隔(2×、4×…最长 5 分钟),恢复后立刻回到设定间隔,不空转烧网络

效果示意:

```
🔍  WiFi  ⚡  100%  ┆  AAPL 305.26  ┆  9:41
```

## 📥 安装

### Homebrew(推荐,便于升级)

```bash
brew tap huandc/stockbar https://github.com/huandc/StockBar
brew trust --cask huandc/stockbar/stockbar   # Homebrew 7 起,第三方 tap 需显式信任
brew install --cask stockbar
```

升级用 `brew upgrade --cask stockbar`;卸载 `brew uninstall --cask stockbar`(加 `--zap` 连同偏好设置一起清掉)。

### 手动安装

1. 从 [Releases](https://github.com/huandc/StockBar/releases) 下载最新版并解压
2. 把 `StockBar.app` 拖入「应用程序」
3. 首次打开:右键 →「打开」→ 确认(应用未公证)

## 🚀 使用

点击菜单栏数字弹出面板,右上角 ⚙️ 进入设置,改完点「保存」。

| 设置项 | 说明 |
| --- | --- |
| 股票代码 | 输入代码,或点输入框旁「时钟」选历史记录 |
| 数据源 | Yahoo / 东方财富 |
| 测试连接 | 逐个探测 Yahoo / 东方财富,显示耗时或失败原因(不用先等一次刷新失败) |
| 高级工具 | 诊断信息复制与设置备份收在这里,默认折叠,不占滚动距离 |
| 菜单栏格式 | 价格 / 代码+价格 / 名称+价格 / 涨跌幅 / 涨跌箭头 / 自定义模板 |
| 自定义名称 | 别名优先;格式不含名称即隐藏 |
| 配色方案 | 国际 / 中国习惯 / 自定义三色 |
| 刷新间隔 | 5 / 10 / 30 / 60 秒 |
| 交易时段刷新 | 勾选「仅交易时段自动刷新」,休市时暂停 |
| 交易时段 | 可自定义开收盘时间(默认按市场,可增减时段) |
| 菜单栏最大宽度 | 120–400 pt 滑块,或选「不限制」 |
| 菜单栏轮显自选列表 | 开关 + 自选代码 + 切换间隔(5/10/30/60 秒) |
| 界面语言 | 跟随系统 / 简体中文 / English,切换即时生效 |
| 价格提醒 | 上破 / 下破阈值;触发后菜单栏显示铃铛,价格回到阈值另一侧自动复位 |
| 提醒通知 | 开启后触发时弹一条系统通知;首次开启会请求通知权限,被拒时按「系统设置 › 通知」处理 |
| 诊断 | 一键把版本、数据源状态、连续失败次数与当前设置复制到剪贴板 |
| 设置备份 | 复制设置 JSON / 从剪贴板导入,换机或多机同步用;含自选、轮显、提醒与外观,不含历史记录 |
| 点击菜单栏图标 | 弹出面板 / 立即刷新 / 切到下一个符号;后两种模式下右键打开面板 |

代码写法:A 股沪市 `600519.SS`、深市 `000001.SZ`、港股 `0700.HK`,美股直接写 `AAPL`。

自定义模板占位符:`{name}` `{code}` `{price}` `{change}` `{changePercent}`
示例:`{name} {price}({changePercent}%)` → `贵州茅台 1341.99(-0.98%)`

## 🔧 从源码构建

```bash
git clone https://github.com/huandc/StockBar.git
cd StockBar
swift build -c release
./.build/release/StockBar
```

测试与格式化:`./scripts/test.sh`、`./scripts/format.sh`(说明见 [CONTRIBUTING.md](CONTRIBUTING.md))。

## ❓ 常见问题

- **菜单栏显示 `--`?** 检查代码格式与网络,点「立即刷新」重试
- **菜单栏出现橙色警告图标?** 上次刷新失败,悬停可看原因,面板会显示下次重试时间
- **无法访问 Yahoo?** 设置中切到「东方财富」,或开启自动切换备用源
- **如何退出?** 面板 →「退出」(应用无 Dock 图标)
- **想反馈问题?** 设置页最下方点「复制诊断信息」,把文本贴进 Issue,能省掉来回问版本与数据源状态
- **支持的系统?** macOS 13 及以上

## 🤝 参与贡献

欢迎 Issue 与 PR,规则见 [CONTRIBUTING.md](CONTRIBUTING.md):`main` 受保护、需过 `check` 检查、squash 合并,
提交信息与 PR 标题遵循 Conventional Commits。

## 📄 License

[MIT](LICENSE) © 2026
