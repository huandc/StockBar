import Foundation

/// 菜单栏显示格式
enum MenuBarFormat: String, CaseIterable, Identifiable {
    case price  // 仅价格
    case codePrice  // 代码 + 价格(默认,保持现状)
    case namePrice  // 名称 + 价格
    case percent  // 仅涨跌幅
    case arrow  // 仅涨跌箭头
    case icon  // 仅趋势图标
    case custom  // 自定义模板

    var id: String { rawValue }

    func label(_ l10n: Localization) -> String {
        switch self {
        case .price: return l10n.text("价格")
        case .codePrice: return l10n.text("代码 + 价格")
        case .namePrice: return l10n.text("名称 + 价格")
        case .percent: return l10n.text("涨跌幅")
        case .arrow: return l10n.text("涨跌箭头")
        case .icon: return l10n.text("仅图标")
        case .custom: return l10n.text("自定义模板")
        }
    }
}

/// 按格式拼装菜单栏文本(纯函数,便于测试)
enum MenuBarText {
    /// 「仅图标」格式使用的 SF Symbol
    static let iconOnlySymbol = "chart.line.uptrend.xyaxis"

    static func render(
        format: MenuBarFormat,
        code: String,
        name: String?,
        quote: Quote?,
        template: String,
        showsCurrency: Bool = false
    ) -> String {
        guard let q = quote else { return format == .icon ? "" : code + " --" }
        let currencyPrefix =
            showsCurrency ? CurrencySymbol.prefix(currency: q.currency, symbol: q.symbol) : ""
        let priceText = currencyPrefix + String(format: "%.2f", q.price)
        switch format {
        case .price:
            return priceText
        case .codePrice:
            return code + " " + priceText
        case .namePrice:
            return (name ?? code) + " " + priceText
        case .percent:
            return String(format: "%+.2f%%", q.changePercent)
        case .arrow:
            return arrow(q.change)
        case .icon:
            return ""
        case .custom:
            let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return code + " " + priceText }
            return MenuBarTemplate.render(
                template: trimmed,
                code: code,
                name: name,
                price: q.price,
                change: q.change,
                changePercent: q.changePercent,
                currencyPrefix: currencyPrefix
            )
        }
    }

    /// 涨跌箭头:涨 ▲、跌 ▼、平 –
    static func arrow(_ change: Double) -> String {
        if change > 0 { return "▲" }
        if change < 0 { return "▼" }
        return "–"
    }
}

/// 自定义模板渲染,支持占位符:{name} {code} {price} {change} {changePercent}
enum MenuBarTemplate {
    static func render(
        template: String,
        code: String,
        name: String?,
        price: Double,
        change: Double,
        changePercent: Double,
        currencyPrefix: String = ""
    ) -> String {
        var result = template
        result = result.replacingOccurrences(of: "{name}", with: name ?? code)
        result = result.replacingOccurrences(of: "{code}", with: code)
        result = result.replacingOccurrences(
            of: "{price}", with: currencyPrefix + String(format: "%.2f", price))
        result = result.replacingOccurrences(of: "{change}", with: String(format: "%+.2f", change))
        result = result.replacingOccurrences(of: "{changePercent}", with: String(format: "%+.2f%%", changePercent))
        return result
    }
}
