# StockBar 📈

> A Mac stock ticker that lives entirely in your menu bar — price and change, one glance.

[English](README.en.md) · [简体中文](README.md)

[![Build & Release](https://github.com/huandc/StockBar/actions/workflows/release.yml/badge.svg)](https://github.com/huandc/StockBar/actions/workflows/release.yml)

Data sources: [Yahoo Finance](https://finance.yahoo.com/) by default, or **EastMoney** from the settings. Both are free and need no API key.

## 📸 Screenshots

| Menu bar | Panel |
| --- | --- |
| ![Menu bar](docs/images/menubar.png) | ![Panel](docs/images/panel.png) |

> Rendered offscreen from the app's own SwiftUI views by `./scripts/screenshots.sh` (`DocSnapshots`) —
> not a screen capture, so it needs no screen-recording permission and is reproducible.

## ✨ Features

- Always-on menu bar display; format is configurable (price / code + price / name + price / custom template)
- Two data sources with automatic failover when the primary one misbehaves
- Colour schemes: green-up / red-down, red-up / green-down, or three custom colours
- US, China A-share and Hong Kong symbols, with a history of recently used codes (clearable from the menu)
- Auto refresh every 5 / 10 / 30 / 60 seconds, optionally only during market hours
- **Watchlist rotation**: cycle several symbols in the menu bar on an interval, from cached quotes (no extra requests); the click action can pause/resume rotation, holding the current symbol while quotes keep refreshing
- **Currency symbol**: optionally prefix menu bar prices with ¥ / $ / HK$ etc., inferred from the quote currency or the symbol suffix; only formats that show a price are affected
- **Width-aware menu bar**: long names are truncated from the front so the price always survives
- **Honest failure states**: a warning icon plus "retry at 21:30:05" instead of a silently frozen number
- **Price alerts**: a bell in the menu bar when a price crosses your up/down threshold; re-arms after the price returns; optional system notification so you catch it away from the screen; invalid or non-positive input shows an inline hint and disables Add
- **Session sparkline**: the panel plots the prices this run has seen (memory only — it rebuilds after a restart, since the quote APIs carry no intraday series)
- **Reorderable watchlist**: right-click a row to move it up or down, copy its quote or open its quote page, or drag a row to a new position; the rotation order follows and the focused symbol stays put
- **No blank start**: the last fetched quote is cached, so a cold start or dropped network still shows it (labelled as the saved one) until fresh data arrives
- **Watchlist in the panel**: with rotation on, the panel lists every symbol with its price and change — click a row to focus it; each row carries a tiny session sparkline
- **Copy quote**: the panel's copy button or a watchlist row's «Copy quote» context item puts `Name (CODE) price change%` on the clipboard for sharing
- **Quote pages**: the panel's external-link button or a row's «Open quote page» context item opens the matching Yahoo Finance or EastMoney page for the symbol on the active data source
- **Offline backoff**: repeated failures stretch the refresh interval (2×, 4× … up to 5 minutes) and snap back to your setting once a refresh succeeds

What it looks like:

```
🔍  WiFi  ⚡  100%  ┆  AAPL 305.26  ┆  9:41
```

## 📥 Install

### Homebrew (recommended, upgrades included)

```bash
brew tap huandc/stockbar https://github.com/huandc/StockBar
brew trust --cask huandc/stockbar/stockbar   # Homebrew 7+ asks you to trust third-party taps
brew install --cask stockbar
```

Upgrade with `brew upgrade --cask stockbar`; remove with `brew uninstall --cask stockbar` (add `--zap` to delete preferences too).

### Manual

1. Download the latest build from [Releases](https://github.com/huandc/StockBar/releases) and unzip it
2. Drag `StockBar.app` into `/Applications`
3. First launch: right-click → **Open** → confirm (the app is not notarised)

## 🚀 Usage

Click the number in the menu bar to open the panel; ⚙️ in the top-right opens settings. Hit **Save** when done.

| Setting | What it does |
| --- | --- |
| Symbol | Type a ticker, or pick a recent one from the clock button; clear the history from the bottom of the menu |
| Data source | Yahoo Finance / EastMoney |
| Test connection | Probes Yahoo / EastMoney one by one and reports latency or the failure reason |
| Advanced tools | Diagnostics copy and settings backup live here, collapsed by default |
| Menu bar format | Price, code + price, name + price, change % (▲ only), direction arrow, icon only, or a custom template |
| Currency symbol | Optional ¥ / $ / HK$ prefix before menu bar prices (from the quote currency or symbol suffix); only formats that show a price |
| Custom name | Alias takes priority; hidden when the format has no name |
| Colour scheme | International, Chinese convention, or three custom colours |
| Refresh interval | 5 / 10 / 30 / 60 seconds |
| Refresh in market hours only | Pauses auto refresh while the market is closed; manual refresh still works |
| Trading sessions | Custom open/close times per market (defaults per exchange, editable) |
| Menu bar max width | 120–400 pt slider, or unlimited |
| Watchlist rotation | Toggle, symbol list, and rotation interval (5 / 10 / 30 / 60 s); drag rows in the panel to reorder |
| Language | Follow System / 简体中文 / English, applied instantly |
| Price alerts | Up/down thresholds; the menu bar shows a bell while triggered, re-armed after the price returns; invalid input shows an inline hint |
| Alert notifications | Post a system notification when an alert triggers; the first toggle asks for permission, denied means System Settings › Notifications; once on, use «Send test notification» to verify permission and delivery |
| Diagnostics | One click copies version, source status, failure count and current settings to the clipboard |
| Settings backup | Copy the settings JSON or import it from the clipboard to move between machines; covers watchlist, rotation, alerts and appearance, history excluded |
| Reset to defaults | In Advanced tools, restore symbol, watchlist, rotation, alerts and appearance; history is kept |
| Menu bar click | Open panel / Refresh now / Next symbol / Pause or resume rotation; in the latter modes right-click opens the panel |
| Search settings | Type a keyword at the top of settings to list matching groups and jump there |

Symbol syntax: Shanghai `600519.SS`, Shenzhen `000001.SZ`, Hong Kong `0700.HK`, US tickers as-is (`AAPL`). Common exchange forms such as `SH600519`, `600519.SH`, `SZ000001`, `BJ920001` and `HK00700` are normalised on save.

Template placeholders: `{name}` `{code}` `{price}` `{change}` `{changePercent}`; with the currency symbol on, `{price}` also carries the prefix.
Example: `{name} {price}({changePercent}%)` → `Kweichow Moutai 1341.99(-0.98%)`

## 🔧 Build from source

```bash
git clone https://github.com/huandc/StockBar.git
cd StockBar
swift build -c release
./.build/release/StockBar
```

Only Foundation, SwiftUI and AppKit are used — there are no third-party dependencies.

## ❓ Troubleshooting

- **Menu bar shows `--`?** Check the symbol format and your network, then hit **Refresh now**
- **Yahoo unreachable?** Switch to EastMoney, or enable automatic failover
- **Orange warning icon?** The last refresh failed; hover it to see why, and the panel shows when the next retry happens
- **How do I quit?** Panel → **Quit** (the app has no Dock icon)
- **Want to report a bug?** Open Settings and click "Copy diagnostics" at the bottom, then paste it into the issue
- **Supported systems?** macOS 13 and newer

## 🤝 Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). `main` is protected: changes go through a PR, must pass the `check` workflow, and are squash-merged with a Conventional Commits title.

## 📄 License

[MIT](LICENSE) © 2026
