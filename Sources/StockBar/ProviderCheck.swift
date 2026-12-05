import Foundation

/// 数据源连通性自检的一行结果
struct ProviderCheckResult: Equatable, Identifiable {
    let provider: QuoteProvider
    let succeeded: Bool
    let milliseconds: Int
    /// 失败原因(已本地化的短句);成功时为 nil
    let failureReason: String?

    var id: String { provider.rawValue }
}

/// 自检的纯逻辑:探测用代码、结果文案(便于测试)
enum ProviderCheck {
    /// 各数据源用来探活的代码(Yahoo 用美股,东方财富用 A 股)
    static func probeSymbol(for provider: QuoteProvider) -> String {
        switch provider {
        case .yahoo: return "AAPL"
        case .eastmoney: return "600519.SS"
        }
    }

    /// 结果行文案,如「Yahoo Finance · 正常(312 ms)」/「东方财富 · 失败:请求超时」
    static func describe(_ result: ProviderCheckResult, localization l10n: Localization) -> String {
        let name = result.provider.displayName(l10n)
        if result.succeeded {
            return l10n.format("%@ · 正常(%d ms)", name, result.milliseconds)
        }
        return l10n.format("%@ · 失败:%@", name, result.failureReason ?? l10n.text("网络不可用"))
    }
}
