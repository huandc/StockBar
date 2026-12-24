import Foundation

/// 按数据源把股票代码转换成行情详情页地址(纯函数,便于测试)
enum QuoteDetailsLink {
    static func url(for symbol: String, provider: QuoteProvider) -> URL? {
        let code = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { return nil }
        switch provider {
        case .yahoo:
            var components = URLComponents()
            components.scheme = "https"
            components.host = "finance.yahoo.com"
            components.path = "/quote/\(code)/"
            return components.url
        case .eastmoney:
            guard let path = eastMoneyPath(for: code) else { return nil }
            return URL(string: "https://quote.eastmoney.com/\(path)")
        }
    }

    /// 东方财富不同市场的路径形状不同:沪深是 `sh600519.html`,港美股是 `hk/00700.html` / `us/AAPL.html`
    private static func eastMoneyPath(for symbol: String) -> String? {
        guard let mapped = SymbolMapper.eastMoneyMarketAndCode(symbol) else { return nil }
        switch mapped.market {
        case 1:
            return "sh\(mapped.code).html"
        case 116:
            return "hk/\(mapped.code).html"
        case 105:
            return "us/\(mapped.code).html"
        case 0:
            return isBeijing(symbol: symbol, code: mapped.code)
                ? "bj/\(mapped.code).html" : "sz\(mapped.code).html"
        default:
            return nil
        }
    }

    /// 北交所与深市共用市场号 0,只能从后缀或「无后缀时 4/8/9 开头」的约定区分
    private static func isBeijing(symbol: String, code: String) -> Bool {
        if symbol.hasSuffix(".BJ") { return true }
        if symbol.hasSuffix(".SZ") { return false }
        guard let first = code.first else { return false }
        return "489".contains(first)
    }
}
