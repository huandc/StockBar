import Foundation

/// 一只股票最近一次成功拉到的行情,连同保存时间
struct CachedQuote: Codable, Equatable {
    let quote: Quote
    let savedAt: Date
}

/// 行情缓存:把最近成功拉到的报价存到本地,冷启动或断网时先顶上,
/// 免得面板空白、菜单栏无内容;数据过期后自动丢弃。
struct QuoteCache: Codable, Equatable {
    /// 最多保留多少只(轮显列表再长也不至于无限膨胀)
    static let maxEntries = 24
    /// 超过这个天数的缓存视为不可信,直接丢弃
    static let maxAge: TimeInterval = 7 * 24 * 60 * 60

    private(set) var entries: [String: CachedQuote]

    init(entries: [String: CachedQuote] = [:]) {
        self.entries = entries
    }

    var count: Int { entries.count }

    func cached(for symbol: String) -> CachedQuote? {
        entries[Self.key(symbol)]
    }

    /// 存一只股票的行情;时间取现在
    mutating func store(_ quote: Quote, at date: Date = Date()) {
        let key = Self.key(quote.symbol)
        guard !key.isEmpty else { return }
        entries[key] = CachedQuote(quote: quote, savedAt: date)
        trim(to: Self.maxEntries)
    }

    /// 去掉过期条目与多余条目,解码后调用一次
    func sanitized(now: Date = Date()) -> QuoteCache {
        var copy = self
        copy.entries = entries.filter { now.timeIntervalSince($0.value.savedAt) <= Self.maxAge }
        copy.trim(to: Self.maxEntries)
        return copy
    }

    /// 超出上限时保留最新保存的那些
    private mutating func trim(to limit: Int) {
        guard entries.count > limit else { return }
        let newest = entries.sorted { $0.value.savedAt > $1.value.savedAt }.prefix(limit)
        entries = Dictionary(uniqueKeysWithValues: newest.map { ($0.key, $0.value) })
    }

    /// 缓存键:去空白并大写,保证 AAPL / aapl 命中同一只
    static func key(_ symbol: String) -> String {
        symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}
