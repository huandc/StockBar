import Foundation

/// 提醒方向:上破 / 下破
enum AlertDirection: String, Codable, CaseIterable, Identifiable {
    case above
    case below

    var id: String { rawValue }

    func label(_ l10n: Localization) -> String {
        switch self {
        case .above: return l10n.text("上破")
        case .below: return l10n.text("下破")
        }
    }
}

/// 一条价格提醒:价格穿越阈值时触发,回落到阈值另一侧后自动重新武装。
struct PriceAlert: Codable, Equatable, Identifiable {
    var id: UUID
    var symbol: String
    var threshold: Double
    var direction: AlertDirection
    /// true = 已武装(等待触发);false = 已触发(等待价格回落)
    var isArmed: Bool

    init(id: UUID = UUID(), symbol: String, threshold: Double, direction: AlertDirection, isArmed: Bool = true) {
        self.id = id
        self.symbol = symbol
        self.threshold = threshold
        self.direction = direction
        self.isArmed = isArmed
    }

    /// 是否已满足触发条件(不考虑当前武装状态)
    func matches(price: Double) -> Bool {
        switch direction {
        case .above: return price >= threshold
        case .below: return price <= threshold
        }
    }

    /// 价格是否已回到阈值另一侧(可以重新武装)
    func isReleased(price: Double) -> Bool {
        switch direction {
        case .above: return price < threshold
        case .below: return price > threshold
        }
    }

    /// 面板里的一行说明,如「600519.SS 上破 1400.00 已触发」
    func line(_ l10n: Localization) -> String {
        let price = String(format: "%.2f", threshold)
        return l10n.format("%@ %@ %@ 已触发", symbol, direction.label(l10n), price)
    }
}

/// 提醒阈值输入校验:空输入、非数字、非正数都不该悄悄丢掉
enum AlertThresholdInput {
    enum Issue: Equatable {
        case invalidNumber
        case notPositive
    }

    /// 数字且有限、并且大于 0 才算有效
    static func issue(_ text: String) -> Issue? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(trimmed), value.isFinite else { return .invalidNumber }
        return value > 0 ? nil : .notPositive
    }

    static func value(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard issue(trimmed) == nil, let parsed = Double(trimmed) else { return nil }
        return parsed
    }

    /// 输入框下方的实时提示;还没输入时保持安静
    static func hint(for text: String, localization: Localization) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch issue(trimmed) {
        case .invalidNumber: return localization.text("请输入有效的数字价格")
        case .notPositive: return localization.text("提醒价格必须大于 0")
        case nil: return nil
        }
    }
}

/// 提醒评估:纯函数,输入行情价格,输出状态变化事件
enum AlertEvaluator {
    enum Event: Equatable {
        case triggered(PriceAlert)
        case rearmed(PriceAlert)
    }

    /// 就地更新 `isArmed`,并返回本次发生的变化。
    /// - Parameter priceFor: 按代码取价格;取不到(如该代码本轮没刷新)则跳过该条提醒
    static func evaluate(_ alerts: inout [PriceAlert], priceFor: (String) -> Double?) -> [Event] {
        var events: [Event] = []
        for index in alerts.indices {
            guard let price = priceFor(alerts[index].symbol) else { continue }
            if alerts[index].isArmed, alerts[index].matches(price: price) {
                alerts[index].isArmed = false
                events.append(.triggered(alerts[index]))
            } else if !alerts[index].isArmed, alerts[index].isReleased(price: price) {
                alerts[index].isArmed = true
                events.append(.rearmed(alerts[index]))
            }
        }
        return events
    }
}
