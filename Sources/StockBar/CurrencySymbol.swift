import Foundation

/// 菜单栏价格前缀用的货币符号(纯函数,便于测试)
enum CurrencySymbol {
    /// 优先按行情里的货币代码映射;代码缺失时按股票代码后缀推断,未知代码回退成代码加空格
    static func prefix(currency: String, symbol: String) -> String {
        let code = currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch code {
        case "USD": return "$"
        case "CNY", "RMB", "JPY": return "¥"
        case "HKD": return "HK$"
        case "EUR": return "€"
        case "GBP": return "£"
        default: break
        }
        if code.isEmpty {
            let upper = symbol.uppercased()
            if upper.hasSuffix(".HK") { return "HK$" }
            if upper.hasSuffix(".SS") || upper.hasSuffix(".SZ") || upper.hasSuffix(".BJ") { return "¥" }
            return "$"
        }
        return code + " "
    }
}
