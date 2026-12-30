import AppKit
import SwiftUI

/// 全局数据模型:持有最新行情、设置项,并负责定时刷新
@MainActor
final class QuoteModel: ObservableObject {
    // MARK: 行情状态

    @Published private(set) var quote: Quote?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?
    /// 连续刷新失败的次数(成功一次即清零,用于菜单栏异常态与面板提示)
    @Published private(set) var consecutiveRefreshFailures = 0
    /// 最近一次失败的用户可读原因(如「请求超时」)
    @Published private(set) var lastFailureReason: String?
    /// 下一次自动刷新时间(休市或未排定时为 nil)
    @Published private(set) var nextRefreshAt: Date?
    /// 当前股票所属市场是否处于开盘时间(用于「仅交易时段自动刷新」)
    @Published private(set) var marketOpen = true
    /// 面板里显示的是上次保存的行情(冷启动或断网,还没拿到新数据)
    @Published private(set) var isShowingCachedQuote = false

    /// 价格提醒触发时是否发系统通知
    @Published private(set) var alertNotifications = false

    /// 用户拒绝过通知权限(设置页据此提示去系统设置)
    @Published private(set) var notificationsDenied = false

    /// 数据源连通性自检结果(设置页「测试连接」)
    @Published private(set) var providerCheckResults: [ProviderCheckResult] = []
    @Published private(set) var isCheckingProviders = false

    // MARK: 设置(自动持久化到 UserDefaults)

    @Published var symbol: String {
        didSet {
            // 文档截图的预览模型只用来渲染,不写 UserDefaults、不发请求
            guard !isPreviewMode else { return }
            UserDefaults.standard.set(symbol, forKey: "symbol")
            recordHistory(symbol)
            restartTimer()
            seedFromCache(for: symbol)
            Task { await refresh() }
        }
    }

    @Published var refreshInterval: Int {
        didSet {
            UserDefaults.standard.set(refreshInterval, forKey: "refreshInterval")
            restartTimer()
        }
    }

    /// 仅交易时段自动刷新(默认开启;休市时暂停定时刷新,手动刷新不受影响)
    @Published var refreshOnlyInSession: Bool {
        didSet {
            UserDefaults.standard.set(refreshOnlyInSession, forKey: "refreshOnlyInSession")
        }
    }

    /// 自定义交易时段(开启后按自定义时段判断开收盘,否则用市场默认)
    @Published var customSessionsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(customSessionsEnabled, forKey: "customSessionsEnabled")
        }
    }

    /// 自定义交易时段列表(分钟数,市场本地时间;JSON 持久化)
    @Published var customSessions: [SessionRange] {
        didSet {
            if let data = try? JSONEncoder().encode(customSessions) {
                UserDefaults.standard.set(data, forKey: "customSessions")
            }
        }
    }

    /// 配色方案(默认国际:绿涨红跌;旧版「红涨绿跌」开关自动迁移)
    @Published var colorPreset: ColorPreset {
        didSet {
            UserDefaults.standard.set(colorPreset.rawValue, forKey: "colorPreset")
        }
    }

    /// 自定义涨色(默认绿 #22C55E)
    @Published var upColor: Color {
        didSet { persistColor(upColor, forKey: "upColorRGB") }
    }

    /// 自定义跌色(默认红 #EF4444)
    @Published var downColor: Color {
        didSet { persistColor(downColor, forKey: "downColorRGB") }
    }

    /// 自定义平盘色(默认灰 #9CA3AF)
    @Published var flatColor: Color {
        didSet { persistColor(flatColor, forKey: "flatColorRGB") }
    }

    /// 数据源(默认 Yahoo Finance)
    @Published var selectedProvider: QuoteProvider {
        didSet {
            UserDefaults.standard.set(selectedProvider.rawValue, forKey: "dataSource")
            sourceStatus.selected = selectedProvider
            sourceStatus.active = selectedProvider  // 用户切换数据源时重置当前生效源
            sourceStatus.consecutiveFailures = 0
            restartTimer()
            Task { await refresh() }
        }
    }

    /// 主源失败自动切换备用源(默认开启)
    @Published var enableFallback: Bool {
        didSet {
            UserDefaults.standard.set(enableFallback, forKey: "enableFallback")
        }
    }

    /// 数据源健康状态:当前生效源、最近一次自动切换原因、连续失败次数
    @Published private(set) var sourceStatus: SourceStatus

    /// 当前实际生效的数据源(开启降级后可能与 selectedProvider 不同)
    var activeProvider: QuoteProvider { sourceStatus.active }

    /// 设置页展示的数据源状态说明
    var sourceStatusText: String { sourceStatus.summary(localization: localization) }

    /// 菜单栏显示格式(默认代码 + 价格,保持现状)
    @Published var menuBarFormat: MenuBarFormat {
        didSet {
            UserDefaults.standard.set(menuBarFormat.rawValue, forKey: "menuBarFormat")
        }
    }

    /// 菜单栏价格前是否显示货币符号(¥ / $ / HK$;默认关闭)
    @Published var menuBarShowsCurrency: Bool {
        didSet {
            UserDefaults.standard.set(menuBarShowsCurrency, forKey: "menuBarShowsCurrency")
        }
    }

    /// 菜单栏文本最大宽度(点);0 表示不限制。超出时从开头截断,保留代码与数值
    @Published var menuBarMaxWidth: Double {
        didSet {
            UserDefaults.standard.set(menuBarMaxWidth, forKey: "menuBarMaxWidth")
        }
    }

    /// 点击菜单栏图标的行为(默认弹面板)
    @Published var menuBarClickAction: MenuBarClickAction {
        didSet {
            UserDefaults.standard.set(menuBarClickAction.rawValue, forKey: "menuBarClickAction")
        }
    }

    /// 自定义模板(仅 menuBarFormat == .custom 生效)
    @Published var menuBarTemplate: String {
        didSet {
            UserDefaults.standard.set(menuBarTemplate, forKey: "menuBarTemplate")
        }
    }

    /// 本次运行期间的价格采样(仅内存,用于面板小走势图)
    private(set) var trends: [String: PriceTrend] = [:]

    /// 价格提醒(按设置顺序持久化)
    @Published private(set) var alerts: [PriceAlert] {
        didSet {
            if let data = try? JSONEncoder().encode(alerts) {
                UserDefaults.standard.set(data, forKey: "priceAlerts")
            }
        }
    }

    /// 已触发、尚未回落的提醒(面板与菜单栏用)
    var triggeredAlerts: [PriceAlert] { alerts.filter { !$0.isArmed } }

    /// 界面语言(跟随系统 / 简体中文 / English)
    @Published var appLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(appLanguage.rawValue, forKey: "appLanguage")
        }
    }

    /// 当前生效的语言(把「跟随系统」解析成具体语言)
    var localization: Localization {
        Localization.resolve(appLanguage)
    }

    /// 取文案(中文原文作 key,英文界面走翻译表)
    func tr(_ key: String) -> String {
        localization.text(key)
    }

    /// 取带占位符的文案
    func trf(_ key: String, _ args: CVarArg...) -> String {
        localization.format(key, args)
    }

    // MARK: 诊断

    /// 当前运行状态的一次性快照(供「复制诊断信息」与测试使用)
    var diagnosticsSnapshot: DiagnosticsSnapshot {
        DiagnosticsSnapshot(
            version: DiagnosticsReport.appVersion(),
            osVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            languageSetting: appLanguage.rawValue,
            language: localization.language.rawValue,
            symbol: displayedSymbol,
            quote: quote,
            lastUpdated: lastUpdated,
            selectedProvider: selectedProvider.displayName(localization),
            activeProvider: activeProvider.displayName(localization),
            sourceStatusLine: sourceStatus.isDegraded ? sourceStatusText : nil,
            consecutiveFailures: consecutiveRefreshFailures,
            lastFailureReason: lastFailureReason,
            refreshInterval: refreshInterval,
            refreshOnlyInSession: refreshOnlyInSession,
            marketOpen: marketOpen,
            watchlistCount: watchlist.count,
            rotationEnabled: rotationEnabled,
            rotationInterval: rotationInterval,
            alertCount: alerts.count,
            triggeredAlertCount: triggeredAlerts.count,
            trendSampleCount: trend(for: displayedSymbol).samples.count
        )
    }

    /// 渲染成可直接贴进 Issue 的多行文本
    func diagnosticsText(now: Date = Date(), timeZone: TimeZone = .current) -> String {
        DiagnosticsReport.text(diagnosticsSnapshot, generatedAt: now, timeZone: timeZone)
    }

    // MARK: 设置导入导出

    /// 当前设置的可移植快照(不含行情、历史与运行期采样)
    func settingsSnapshot() -> SettingsSnapshot {
        SettingsSnapshot(
            symbol: symbol,
            provider: selectedProvider.rawValue,
            enableFallback: enableFallback,
            refreshInterval: refreshInterval,
            refreshOnlyInSession: refreshOnlyInSession,
            customSessionsEnabled: customSessionsEnabled,
            customSessions: customSessions,
            menuBarFormat: menuBarFormat.rawValue,
            menuBarShowsCurrency: menuBarShowsCurrency,
            menuBarClickAction: menuBarClickAction.rawValue,
            menuBarTemplate: menuBarTemplate,
            menuBarMaxWidth: menuBarMaxWidth,
            watchlist: watchlist,
            rotationEnabled: rotationEnabled,
            rotationInterval: rotationInterval,
            displayName: displayName,
            colorPreset: colorPreset.rawValue,
            upColor: upColor.rgb,
            downColor: downColor.rgb,
            flatColor: flatColor.rgb,
            appLanguage: appLanguage.rawValue,
            alerts: alerts
        )
    }

    /// 序列化成 JSON 文本,供复制或落盘备份
    func exportSettingsText() -> String {
        SettingsTransfer.encode(settingsSnapshot())
    }

    /// 解析并导入 JSON 设置;失败时原样保留当前设置,返回实际改变的字段数
    @discardableResult
    func importSettings(from text: String) throws -> Int {
        apply(try SettingsTransfer.decode(text))
    }

    /// 把一份(已收敛的)快照写回当前设置
    @discardableResult
    func apply(_ snapshot: SettingsSnapshot) -> Int {
        var changed = 0

        if snapshot.symbol != symbol {
            symbol = snapshot.symbol
            changed += 1
        }
        if let provider = QuoteProvider(rawValue: snapshot.provider), provider != selectedProvider {
            selectedProvider = provider
            changed += 1
        }
        if snapshot.enableFallback != enableFallback {
            enableFallback = snapshot.enableFallback
            changed += 1
        }
        if snapshot.refreshInterval != refreshInterval {
            refreshInterval = snapshot.refreshInterval
            changed += 1
        }
        if snapshot.refreshOnlyInSession != refreshOnlyInSession {
            refreshOnlyInSession = snapshot.refreshOnlyInSession
            changed += 1
        }
        if snapshot.customSessions != customSessions {
            customSessions = snapshot.customSessions
            changed += 1
        }
        if snapshot.customSessionsEnabled != customSessionsEnabled {
            customSessionsEnabled = snapshot.customSessionsEnabled
            changed += 1
        }
        if let format = MenuBarFormat(rawValue: snapshot.menuBarFormat), format != menuBarFormat {
            menuBarFormat = format
            changed += 1
        }
        if snapshot.menuBarShowsCurrency != menuBarShowsCurrency {
            menuBarShowsCurrency = snapshot.menuBarShowsCurrency
            changed += 1
        }
        if let action = MenuBarClickAction(rawValue: snapshot.menuBarClickAction),
            action != menuBarClickAction
        {
            menuBarClickAction = action
            changed += 1
        }
        if snapshot.menuBarTemplate != menuBarTemplate {
            menuBarTemplate = snapshot.menuBarTemplate
            changed += 1
        }
        if snapshot.menuBarMaxWidth != menuBarMaxWidth {
            menuBarMaxWidth = snapshot.menuBarMaxWidth
            changed += 1
        }
        if snapshot.watchlist != watchlist {
            updateWatchlist(from: WatchlistRotation.join(snapshot.watchlist))
            changed += 1
        }
        if snapshot.rotationEnabled != rotationEnabled {
            rotationEnabled = snapshot.rotationEnabled
            changed += 1
        }
        if snapshot.rotationInterval != rotationInterval {
            rotationInterval = snapshot.rotationInterval
            changed += 1
        }
        if snapshot.displayName != displayName {
            displayName = snapshot.displayName
            changed += 1
        }
        if let preset = ColorPreset(rawValue: snapshot.colorPreset), preset != colorPreset {
            colorPreset = preset
            changed += 1
        }
        if let color = snapshot.upColor?.color, color != upColor {
            upColor = color
            changed += 1
        }
        if let color = snapshot.downColor?.color, color != downColor {
            downColor = color
            changed += 1
        }
        if let color = snapshot.flatColor?.color, color != flatColor {
            flatColor = color
            changed += 1
        }
        if let language = AppLanguage(rawValue: snapshot.appLanguage), language != appLanguage {
            appLanguage = language
            changed += 1
        }
        if snapshot.alerts != alerts {
            alerts = snapshot.alerts
            changed += 1
        }

        return changed
    }

    /// 自定义显示名,留空使用接口返回的名称
    @Published var displayName: String {
        didSet {
            UserDefaults.standard.set(displayName, forKey: "displayName")
        }
    }

    /// 最近输入的股票代码(供设置面板快捷选择),最新的在最前
    @Published private(set) var symbolHistory: [String]

    // MARK: 多符号轮显

    /// 自选列表(菜单栏轮显用)
    @Published private(set) var watchlist: [String] {
        didSet {
            UserDefaults.standard.set(watchlist, forKey: "watchlist")
        }
    }

    /// 是否在菜单栏轮显自选列表
    @Published var rotationEnabled: Bool {
        didSet {
            UserDefaults.standard.set(rotationEnabled, forKey: "rotationEnabled")
            rotationIndex = 0
            restartRotationTimer()
            Task { await refresh() }
        }
    }

    /// 轮显间隔(秒),只影响切换显示,不额外拉行情
    @Published var rotationInterval: Int {
        didSet {
            UserDefaults.standard.set(rotationInterval, forKey: "rotationInterval")
            restartRotationTimer()
        }
    }

    /// 当前轮显到第几个,越界时由 `displayedSymbol` 收敛
    @Published private(set) var rotationIndex = 0

    /// 是否暂停自动轮显(运行期临时状态,不写入设置;刷新照常更新当前符号)
    @Published private(set) var isRotationPaused = false

    /// 轮显时各符号的最近行情(避免每次切换都等一次网络请求)
    @Published private(set) var watchQuotes: [String: Quote] = [:]

    /// 本地行情缓存:冷启动、断网时先用上次价格占位
    private var quoteCache = QuoteCache()

    /// 实际参与轮显的符号;为空表示沿用单符号模式
    var rotationSymbols: [String] {
        WatchlistRotation.rotationSymbols(watchlist: watchlist, enabled: rotationEnabled)
    }

    /// 面板自选列表的行(轮显关闭或只有一只时为空)
    var watchlistRows: [WatchlistRow] {
        let list = rotationSymbols
        guard list.count > 1 else { return [] }
        return WatchlistSummary.rows(symbols: list, quotes: watchQuotes, trends: trends)
    }

    /// 点击自选列表的一行:把轮显焦点切到它,并立即用缓存刷新面板
    func focusRotationSymbol(_ symbol: String) {
        let list = rotationSymbols
        guard list.count > 1,
            let index = WatchlistSummary.index(of: symbol, in: list)
        else { return }
        rotationIndex = index
        if let cached = watchQuotes[symbol] {
            quote = cached
            lastUpdated = Date()
            isShowingCachedQuote = false
        }
        restartRotationTimer()
    }

    /// 把自选列表里的一项上移/下移;焦点仍留在原来那只
    func moveWatchlistItem(from: Int, to: Int) {
        let list = rotationSymbols
        guard list.count > 1, list.indices.contains(from), list.indices.contains(to), from != to else {
            return
        }
        applyWatchlistReorder(WatchlistRotation.move(in: list, from: from, to: to))
    }

    /// 拖拽排序:把一行拖到另一行的位置;同样保持当前焦点
    func moveWatchlistItem(symbol dragged: String, onto target: String) {
        let list = rotationSymbols
        let reordered = WatchlistRotation.move(symbol: dragged, onto: target, in: list)
        guard reordered != list else { return }
        applyWatchlistReorder(reordered)
    }

    private func applyWatchlistReorder(_ reordered: [String]) {
        let focused = displayedSymbol
        watchlist = reordered
        rotationIndex = WatchlistSummary.index(of: focused, in: reordered) ?? 0
        restartRotationTimer()
    }

    /// 菜单栏当前展示的符号
    var displayedSymbol: String {
        let list = rotationSymbols
        guard !list.isEmpty else { return symbol.uppercased() }
        return list[WatchlistRotation.clampIndex(rotationIndex, count: list.count)]
    }

    /// 是否正在轮显(菜单栏出现多个符号时才算)
    var isRotating: Bool { !rotationSymbols.isEmpty }

    /// 指定代码在当前生效数据源上的行情详情页
    func quoteDetailsURL(for symbol: String) -> URL? {
        QuoteDetailsLink.url(for: symbol, provider: activeProvider)
    }

    /// 当前代码在当前生效数据源上的行情详情页
    var quoteDetailsURL: URL? {
        quoteDetailsURL(for: displayedSymbol)
    }

    /// 暂停或继续自动轮显;未在轮显时等价于立即刷新当前符号
    func toggleRotationPause() {
        guard isRotating else {
            Task { await refresh() }
            return
        }
        isRotationPaused = WatchlistRotation.toggledPause(isPaused: isRotationPaused, isRotating: true)
        restartRotationTimer()
    }

    /// 从当前符号继续轮显(面板里的「继续轮显」按钮);不重置轮显下标
    func resumeRotation() {
        guard isRotationPaused else { return }
        isRotationPaused = false
        restartRotationTimer()
    }

    private var timer: Timer?
    private var rotationTimer: Timer?

    /// 文档截图用的预览模式:不排定时器、不发请求,保证渲染确定
    private var isPreviewMode = false

    init() {
        let defaults = UserDefaults.standard
        let initialSymbol = SymbolMapper.canonicalSymbol(defaults.string(forKey: "symbol") ?? "AAPL") ?? "AAPL"
        symbol = initialSymbol
        symbolHistory = defaults.stringArray(forKey: "symbolHistory") ?? []
        refreshInterval = defaults.object(forKey: "refreshInterval") as? Int ?? 10
        refreshOnlyInSession = defaults.object(forKey: "refreshOnlyInSession") as? Bool ?? true
        customSessionsEnabled = defaults.bool(forKey: "customSessionsEnabled")
        if let data = defaults.data(forKey: "customSessions"),
            let saved = try? JSONDecoder().decode([SessionRange].self, from: data)
        {
            customSessions = saved
        } else {
            customSessions = Market.detect(from: initialSymbol).defaultSessionRanges
        }
        let provider = QuoteProvider(rawValue: defaults.string(forKey: "dataSource") ?? "") ?? .yahoo
        selectedProvider = provider
        sourceStatus = SourceStatus(selected: provider, active: provider)
        enableFallback = defaults.object(forKey: "enableFallback") as? Bool ?? true
        menuBarFormat = MenuBarFormat(rawValue: defaults.string(forKey: "menuBarFormat") ?? "") ?? .codePrice
        menuBarShowsCurrency = defaults.bool(forKey: "menuBarShowsCurrency")
        menuBarMaxWidth = defaults.object(forKey: "menuBarMaxWidth") as? Double ?? MenuBarLayout.defaultMaxWidth
        menuBarClickAction =
            MenuBarClickAction(rawValue: defaults.string(forKey: "menuBarClickAction") ?? "") ?? .openPanel
        menuBarTemplate = defaults.string(forKey: "menuBarTemplate") ?? ""
        displayName = defaults.string(forKey: "displayName") ?? ""
        appLanguage = AppLanguage(rawValue: defaults.string(forKey: "appLanguage") ?? "") ?? .system
        if let data = defaults.data(forKey: "priceAlerts"),
            let saved = try? JSONDecoder().decode([PriceAlert].self, from: data)
        {
            alerts = saved
        } else {
            alerts = []
        }
        watchlist = defaults.stringArray(forKey: "watchlist") ?? []
        rotationEnabled = defaults.object(forKey: "rotationEnabled") as? Bool ?? false
        rotationInterval = defaults.object(forKey: "rotationInterval") as? Int ?? 10
        // 配色:新键 colorPreset 优先;老用户按旧开关 redUpGreenDown 迁移
        if let presetRaw = defaults.string(forKey: "colorPreset") {
            colorPreset = ColorPreset(rawValue: presetRaw) ?? .international
        } else {
            colorPreset = defaults.bool(forKey: "redUpGreenDown") ? .chinese : .international
        }
        upColor = RGBColor.decode(defaults.data(forKey: "upColorRGB") ?? Data())?.color ?? ColorPreset.defaultUp
        downColor = RGBColor.decode(defaults.data(forKey: "downColorRGB") ?? Data())?.color ?? ColorPreset.defaultDown
        flatColor = RGBColor.decode(defaults.data(forKey: "flatColorRGB") ?? Data())?.color ?? ColorPreset.defaultFlat
        if let data = defaults.data(forKey: "quoteCache"),
            let saved = try? JSONDecoder().decode(QuoteCache.self, from: data)
        {
            quoteCache = saved.sanitized()
        }
        seedFromCache(for: symbol)
        alertNotifications = defaults.bool(forKey: "alertNotifications")
        if alertNotifications {
            Task { await AlertNotifier.shared.refreshAuthorization() }
        }
        restartTimer()
        restartRotationTimer()
    }

    private func persistColor(_ color: Color, forKey key: String) {
        UserDefaults.standard.set(color.rgb?.encodeData(), forKey: key)
    }

    /// 文档截图 / 预览用:直接注入一只行情,不触发网络请求。
    /// 仅用于 `DocSnapshots` 渲染文档图片,正常运行时不会调用。
    func seedPreview(
        quote previewQuote: Quote, symbol previewSymbol: String, lastUpdated updated: Date?,
        nextRefreshAt next: Date? = nil, trend prices: [Double] = [],
        watchlist previewWatchlist: [Quote] = [],
        trends extraTrends: [String: [Double]] = [:]
    ) {
        isPreviewMode = true
        timer?.invalidate()
        timer = nil
        rotationTimer?.invalidate()
        rotationTimer = nil
        symbol = previewSymbol
        quote = previewQuote
        lastUpdated = updated
        nextRefreshAt = next
        if !prices.isEmpty {
            var seeded = PriceTrend()
            for (index, price) in prices.enumerated() {
                seeded.append(PriceSample(at: Date(timeIntervalSince1970: Double(index) * 10), price: price))
            }
            trends[previewSymbol] = seeded
        }
        for (symbol, prices) in extraTrends {
            var seeded = PriceTrend()
            for (index, price) in prices.enumerated() {
                seeded.append(PriceSample(at: Date(timeIntervalSince1970: Double(index) * 10), price: price))
            }
            trends[symbol] = seeded
        }
        if !previewWatchlist.isEmpty {
            watchlist = previewWatchlist.map(\.symbol)
            rotationEnabled = true
            rotationIndex = WatchlistSummary.index(of: previewSymbol, in: watchlist) ?? 0
            watchQuotes = Dictionary(uniqueKeysWithValues: previewWatchlist.map { ($0.symbol, $0) })
        }
        errorMessage = nil
        consecutiveRefreshFailures = 0
        lastFailureReason = nil
    }

    /// 记录股票代码到历史(去重、最新在前、最多 10 条)
    func recordHistory(_ symbol: String) {
        let updated = SymbolHistory.adding(symbol, to: symbolHistory)
        guard updated != symbolHistory else { return }
        symbolHistory = updated
        UserDefaults.standard.set(updated, forKey: "symbolHistory")
    }

    /// 清空最近使用的代码历史;当前代码、自选与提醒都不受影响
    func clearSymbolHistory() {
        symbolHistory = []
        UserDefaults.standard.removeObject(forKey: "symbolHistory")
    }

    // MARK: 刷新

    func refresh() async {
        updateMarketState()
        let list = rotationSymbols
        if list.isEmpty {
            rotationIndex = 0
            await refreshSingle(symbol)
        } else {
            await refreshRotation(list)
        }
        evaluateAlerts()
        if refreshOnlyInSession && !marketOpen {
            nextRefreshAt = nil
        } else {
            restartTimer()
        }
    }

    // MARK: 价格提醒

    /// 加一条提醒;同一代码+方向+价格重复时忽略
    func addAlert(symbol rawSymbol: String, threshold: Double, direction: AlertDirection) {
        let trimmed = SymbolMapper.canonicalSymbol(rawSymbol) ?? ""
        guard !trimmed.isEmpty, threshold > 0 else { return }
        let duplicated = alerts.contains {
            $0.symbol == trimmed && $0.direction == direction && abs($0.threshold - threshold) < 0.0001
        }
        guard !duplicated else { return }
        alerts.append(PriceAlert(symbol: trimmed, threshold: threshold, direction: direction))
    }

    func removeAlert(id: UUID) {
        alerts.removeAll { $0.id == id }
    }

    /// 逐个探测数据源(用各自的探活代码),结果写进 providerCheckResults
    func runProviderCheck() async {
        guard !isCheckingProviders else { return }
        isCheckingProviders = true
        var results: [ProviderCheckResult] = []
        for provider in QuoteProvider.allCases {
            let start = Date()
            do {
                _ = try await provider.provider.fetch(symbol: ProviderCheck.probeSymbol(for: provider))
                results.append(
                    ProviderCheckResult(
                        provider: provider,
                        succeeded: true,
                        milliseconds: Int(Date().timeIntervalSince(start) * 1000),
                        failureReason: nil
                    )
                )
            } catch {
                let reason = FetchError.map(error).userFacingReason(localization)
                results.append(
                    ProviderCheckResult(
                        provider: provider,
                        succeeded: false,
                        milliseconds: Int(Date().timeIntervalSince(start) * 1000),
                        failureReason: reason
                    )
                )
            }
        }
        providerCheckResults = results
        isCheckingProviders = false
    }

    /// 打开/关闭提醒通知;打开时请求系统权限,被拒则回退为关闭
    func setAlertNotifications(_ enabled: Bool) {
        guard enabled else {
            alertNotifications = false
            UserDefaults.standard.set(false, forKey: "alertNotifications")
            return
        }
        alertNotifications = true
        UserDefaults.standard.set(true, forKey: "alertNotifications")
        Task { @MainActor in
            let granted = await AlertNotifier.shared.requestAuthorization()
            notificationsDenied = !granted
            if !granted {
                alertNotifications = false
                UserDefaults.standard.set(false, forKey: "alertNotifications")
            }
        }
    }

    /// 发送一条测试通知,验证系统权限与通知文案。
    /// 不依赖「触发时发系统通知」是否已保存打开,但会先请求授权;
    /// 返回 false 表示无法送达(无 bundle、未授权或被拒)。
    @discardableResult
    func sendTestNotification() async -> Bool {
        guard AlertNotifier.shared.isAvailable else { return false }
        let granted = await AlertNotifier.shared.requestAuthorization()
        notificationsDenied = !granted
        guard granted else { return false }
        AlertNotifier.shared.send(AlertNotifierContent.testMessage(localization: localization))
        return true
    }

    /// 记录一次采样(按代码分桶)
    private func recordSample(for fetched: Quote) {
        var trend = trends[fetched.symbol] ?? PriceTrend()
        trend.append(PriceSample(at: Date(), price: fetched.price))
        trends[fetched.symbol] = trend
    }

    /// 面板小走势图用的采样;当前只没有采样时返回空
    func trend(for symbol: String) -> PriceTrend {
        trends[symbol] ?? PriceTrend()
    }

    /// 用本地缓存先把界面填上;轮显模式下顺带填好各符号的缓存
    private func seedFromCache(for symbol: String) {
        let list = rotationSymbols
        var seeded = false
        if list.count > 1 {
            for item in list {
                guard let cached = quoteCache.cached(for: item) else { continue }
                watchQuotes[item] = cached.quote
            }
            let shown = displayedSymbol
            if let cached = quoteCache.cached(for: shown) {
                quote = cached.quote
                lastUpdated = cached.savedAt
                seeded = true
            }
        } else if let cached = quoteCache.cached(for: symbol) {
            quote = cached.quote
            lastUpdated = cached.savedAt
            seeded = true
        }
        guard seeded, let saved = lastUpdated else { return }
        isShowingCachedQuote = true
        let age = Int(Date().timeIntervalSince(saved) / 60)
        QuoteLog.fetch.notice("使用本地缓存行情 ageMinutes=\(age, privacy: .public)")
    }

    /// 刷新成功后记住这只股票的行情
    private func remember(_ fetched: Quote) {
        quoteCache.store(fetched)
        persistCache()
        isShowingCachedQuote = false
    }

    private func persistCache() {
        guard let data = try? JSONEncoder().encode(quoteCache) else { return }
        UserDefaults.standard.set(data, forKey: "quoteCache")
    }

    /// 用当前已知价格评估所有提醒;触发与回落都写日志便于排查
    private func evaluateAlerts() {
        guard !alerts.isEmpty else { return }
        var prices: [String: Double] = [:]
        for (symbol, cached) in watchQuotes { prices[symbol] = cached.price }
        if let current = quote { prices[current.symbol] = current.price }
        let events = AlertEvaluator.evaluate(&alerts, priceFor: { prices[$0] })
        for event in events {
            switch event {
            case .triggered(let alert):
                QuoteLog.fetch.notice(
                    "价格提醒触发 \(alert.symbol, privacy: .public) \(alert.direction.rawValue, privacy: .public) \(alert.threshold, privacy: .public)"
                )
                postNotificationIfNeeded(for: alert, price: prices[alert.symbol])
            case .rearmed(let alert):
                QuoteLog.fetch.notice("价格提醒复位 \(alert.symbol, privacy: .public) \(alert.threshold, privacy: .public)")
            }
        }
    }

    /// 提醒触发后按需发一条系统通知(用户没开开关就什么都不做)
    private func postNotificationIfNeeded(for alert: PriceAlert, price: Double?) {
        guard alertNotifications, let price else { return }
        let cachedName = watchQuotes[alert.symbol]?.name
        let currentName = quote?.symbol == alert.symbol ? quote?.name : nil
        let message = AlertNotifierContent.message(
            for: alert,
            price: price,
            displayName: cachedName ?? currentName,
            localization: localization
        )
        AlertNotifier.shared.send(message)
    }

    /// 单符号刷新(原有逻辑)
    private func refreshSingle(_ rawSymbol: String) async {
        let trimmed = rawSymbol.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = tr("请输入股票代码")
            return
        }
        do {
            let fetched = try await fetchWithFallback(trimmed)
            quote = fetched
            recordSample(for: fetched)
            remember(fetched)
            errorMessage = nil
            lastUpdated = Date()
            consecutiveRefreshFailures = 0
            lastFailureReason = nil
        } catch {
            let fetchError = FetchError.map(error)
            consecutiveRefreshFailures += 1
            lastFailureReason = fetchError.userFacingReason(localization)
            let failCount = consecutiveRefreshFailures
            QuoteLog.fetch.error(
                "刷新失败 symbol=\(trimmed, privacy: .public) reason=\(fetchError.logReason, privacy: .public) failures=\(failCount, privacy: .public)"
            )
            errorMessage = fetchError.message(localization)
        }
    }

    /// 轮显模式:一轮把自选列表全部拉一次,菜单栏只展示当前下标对应的行情
    private func refreshRotation(_ list: [String]) async {
        var cache = watchQuotes
        var failures: [String: FetchError] = [:]
        for item in list {
            do {
                cache[item] = try await fetchWithFallback(item)
            } catch {
                failures[item] = FetchError.map(error)
            }
        }
        watchQuotes = cache
        for (symbol, fetched) in cache where failures[symbol] == nil {
            recordSample(for: fetched)
            quoteCache.store(fetched)
        }
        if !cache.isEmpty { persistCache() }
        let shown = displayedSymbol
        if let q = cache[shown] {
            quote = q
            errorMessage = nil
            lastUpdated = Date()
            consecutiveRefreshFailures = 0
            lastFailureReason = nil
            isShowingCachedQuote = false
        } else {
            let failure = failures[shown] ?? failures.values.first ?? .noData
            consecutiveRefreshFailures += 1
            lastFailureReason = failure.userFacingReason(localization)
            errorMessage = failure.message(localization)
        }
        let failedCount = failures.count
        let total = list.count
        QuoteLog.fetch.error(
            "轮显刷新完成 total=\(total, privacy: .public) failed=\(failedCount, privacy: .public) shown=\(shown, privacy: .public)"
        )
    }

    /// 当前生效的刷新间隔:连续失败时指数退避,成功后回到设定值
    var effectiveRefreshInterval: TimeInterval {
        RefreshBackoff.interval(
            base: TimeInterval(refreshInterval),
            consecutiveFailures: consecutiveRefreshFailures
        )
    }

    /// 定时刷新入口:开启「仅交易时段自动刷新」且休市时跳过(手动刷新不受影响);
    /// 处于退避窗口内时本次直接跳过,等真正到点再请求
    func timedRefresh() {
        guard !isPreviewMode else { return }
        updateMarketState()
        guard !(refreshOnlyInSession && !marketOpen) else {
            nextRefreshAt = nil
            return
        }
        if let due = nextRefreshAt, due > Date() { return }
        nextRefreshAt = Date().addingTimeInterval(effectiveRefreshInterval)
        Task { await refresh() }
    }

    private func updateMarketState() {
        let market = Market.detect(from: displayedSymbol)
        marketOpen = market.isOpen(at: Date(), customSessions: customSessionsEnabled ? customSessions : nil)
    }

    /// 优先用所选数据源;连续失败 2 次自动切到备用源;降级期间每轮尝试恢复所选源。
    /// 每次切换都会记入 `sourceStatus`,供设置页展示与日志排查。
    private func fetchWithFallback(_ symbol: String) async throws -> Quote {
        // 降级状态:每轮先尝试所选源,成功即切回;失败继续用备用源
        if sourceStatus.isDegraded {
            do {
                let q = try await selectedProvider.provider.fetch(symbol: symbol)
                let primaryName = selectedProvider.displayName
                QuoteLog.fallback.notice("主数据源恢复:\(primaryName, privacy: .public)")
                sourceStatus.active = selectedProvider
                sourceStatus.consecutiveFailures = 0
                return q
            } catch {
                let reason = FetchError.map(error).logReason
                let fallbackName = activeProvider.displayName
                QuoteLog.fallback.notice(
                    "主数据源仍不可用 reason=\(reason, privacy: .public),继续使用 \(fallbackName, privacy: .public)")
                let q = try await activeProvider.provider.fetch(symbol: symbol)
                markSuccess()
                return q
            }
        }

        do {
            let q = try await activeProvider.provider.fetch(symbol: symbol)
            markSuccess()
            return q
        } catch {
            let fetchError = FetchError.map(error)
            let currentProviderName = activeProvider.displayName
            guard enableFallback else { throw fetchError }
            sourceStatus.consecutiveFailures += 1
            guard sourceStatus.consecutiveFailures >= SourceStatus.failureThreshold else {
                let failCount = sourceStatus.consecutiveFailures
                QuoteLog.fallback.notice(
                    "\(currentProviderName, privacy: .public) 失败(\(fetchError.logReason, privacy: .public)),连续失败 \(failCount) 次,\(SourceStatus.failureThreshold) 次后切换备用源"
                )
                throw fetchError
            }
            let previous = activeProvider
            let backup: QuoteProvider = previous == .yahoo ? .eastmoney : .yahoo
            QuoteLog.fallback.notice(
                "切换数据源 \(previous.displayName, privacy: .public) → \(backup.displayName, privacy: .public) reason=\(fetchError.logReason, privacy: .public)"
            )
            sourceStatus.consecutiveFailures = 0
            sourceStatus.active = backup
            sourceStatus.lastSwitch = SourceStatus.SwitchRecord(
                from: previous,
                to: backup,
                reason: fetchError.userFacingReason(localization),
                at: Date()
            )
            let q = try await backup.provider.fetch(symbol: symbol)
            markSuccess()
            return q
        }
    }

    /// 刷新成功:清零失败计数并记录成功时间
    private func markSuccess() {
        sourceStatus.consecutiveFailures = 0
        sourceStatus.lastSuccessAt = Date()
    }

    private func restartTimer() {
        guard !isPreviewMode else { return }
        timer?.invalidate()
        let interval = RefreshBackoff.interval(
            base: TimeInterval(refreshInterval),
            consecutiveFailures: consecutiveRefreshFailures
        )
        nextRefreshAt = Date().addingTimeInterval(interval)
        timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(interval), repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.timedRefresh()
            }
        }
    }

    /// 切换到下一个符号(仅用缓存,不触发网络请求;行情由刷新定时器统一更新)
    func advanceRotation() {
        let list = rotationSymbols
        guard !list.isEmpty else { return }
        rotationIndex = WatchlistRotation.nextIndex(after: rotationIndex, count: list.count)
        if let cached = watchQuotes[displayedSymbol] {
            quote = cached
            errorMessage = nil
        }
    }

    /// 轮显定时器到点后的自动切换;暂停后即使已排队的一拍也不再推进
    private func advanceRotationFromTimer() {
        guard !isRotationPaused else { return }
        advanceRotation()
    }

    /// 保存自选列表(输入框原文,逗号/分号/换行分隔均可)
    func updateWatchlist(from raw: String) {
        let parsed = WatchlistRotation.normalize(raw)
        watchlist = parsed
        rotationIndex = 0
        restartRotationTimer()
        Task { await refresh() }
    }

    private func restartRotationTimer() {
        guard !isPreviewMode else { return }
        rotationTimer?.invalidate()
        rotationTimer = nil
        let list = rotationSymbols
        guard !list.isEmpty else {
            if isRotationPaused { isRotationPaused = false }
            return
        }
        guard !isRotationPaused else { return }
        let interval = TimeInterval(max(3, rotationInterval))
        rotationTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceRotationFromTimer()
            }
        }
    }

    /// 供 UI 调用的无返回值刷新入口(手动刷新,不受交易时段限制)
    func startRefresh() {
        Task { await refresh() }
    }

    // MARK: 展示

    /// 显示名:自定义别名优先,其次接口名称,最后回退代码
    var resolvedName: String? {
        let custom = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        return quote?.name
    }

    var menuBarText: String {
        MenuBarLayout.fittingText(rawMenuBarText, maxWidth: menuBarMaxWidth)
    }

    /// 未裁剪的原始文本(按菜单栏格式拼装)
    private var rawMenuBarText: String {
        MenuBarText.render(
            format: menuBarFormat,
            code: displayedSymbol,
            name: resolvedName,
            quote: quote,
            template: menuBarTemplate,
            showsCurrency: menuBarShowsCurrency
        )
    }

    /// 是否处于失败状态(菜单栏显示异常图标)
    var isFailing: Bool { consecutiveRefreshFailures > 0 }

    /// 菜单栏异常/降级图标;正常时为 nil
    var menuBarSymbol: String? {
        RefreshStatus.menuBarSymbol(isFailing: isFailing, isDegraded: sourceStatus.isDegraded)
    }

    /// 面板里的刷新计划说明(下次刷新 / 失败后重试 / 休市暂停)
    var nextRefreshText: String? {
        RefreshStatus.nextRefreshText(
            next: nextRefreshAt,
            now: Date(),
            isPaused: refreshOnlyInSession && !marketOpen,
            isFailing: isFailing,
            localization: localization
        )
    }

    /// 失败摘要:连续失败次数 + 最近原因
    var failureSummary: String? {
        RefreshStatus.failureText(
            consecutiveFailures: consecutiveRefreshFailures,
            reason: lastFailureReason,
            localization: localization
        )
    }

    var menuBarColor: Color {
        guard let q = quote else { return .secondary }
        return changeColor(q)
    }

    func changeColor(_ q: Quote) -> Color {
        let isUp = q.change > 0
        let isDown = q.change < 0
        switch colorPreset {
        case .international:
            return isUp ? ColorPreset.defaultUp : (isDown ? ColorPreset.defaultDown : ColorPreset.defaultFlat)
        case .chinese:
            return isUp ? ColorPreset.defaultDown : (isDown ? ColorPreset.defaultUp : ColorPreset.defaultFlat)
        case .custom:
            return isUp ? upColor : (isDown ? downColor : flatColor)
        }
    }

    /// 带符号的涨跌幅文本,如 "+1.23 (+0.52%)"
    func changeText(_ q: Quote) -> String {
        let sign = q.change >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", q.change))  (\(sign)\(String(format: "%.2f", q.changePercent))%)"
    }
}
