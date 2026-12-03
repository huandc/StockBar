import Foundation

/// 面板里自选列表的一行(纯数据,便于测试)
struct WatchlistRow: Equatable, Identifiable {
    let symbol: String
    let name: String?
    /// 价格文本;没有行情时为占位符「—」
    let priceText: String
    /// 涨跌幅文本,如「+1.23%」;没有行情时为空
    let changeText: String
    /// 涨跌幅百分比;没有行情时为 nil
    let changePercent: Double?

    var id: String { symbol }
    var isPlaceholder: Bool { changePercent == nil }
}

/// 把自选列表 + 各符号行情整理成面板可显示的行
enum WatchlistSummary {
    /// 占位符:轮显列表里还没拉到行情的符号显示它,而不是空着
    static let placeholder = "—"

    static func rows(symbols: [String], quotes: [String: Quote]) -> [WatchlistRow] {
        symbols.map { symbol in
            guard let quote = quotes[symbol] else {
                return WatchlistRow(
                    symbol: symbol,
                    name: nil,
                    priceText: placeholder,
                    changeText: "",
                    changePercent: nil
                )
            }
            let changePercent: Double? = {
                guard quote.previousClose > 0 else { return nil }
                return (quote.price - quote.previousClose) / quote.previousClose * 100
            }()
            return WatchlistRow(
                symbol: symbol,
                name: quote.name,
                priceText: String(format: "%.2f", quote.price),
                changeText: changePercent.map { String(format: "%+.2f%%", $0) } ?? "",
                changePercent: changePercent
            )
        }
    }

    /// 点击某一行时,找出它在轮显列表里的下标
    static func index(of symbol: String, in symbols: [String]) -> Int? {
        symbols.firstIndex(of: symbol)
    }
}
