import Foundation

/// 把当前行情拼成一条适合粘贴到聊天或笔记里的单行文本(纯函数,便于测试)
enum QuoteShare {
    /// 例:`贵州茅台 (600519.SS) 1341.99 -0.98%`;没有名称或名称与代码相同时省略括号
    static func text(quote: Quote, name: String?) -> String {
        let code = quote.symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = cleaned(name)
        let title: String
        if let label, label.caseInsensitiveCompare(code) != .orderedSame {
            title = "\(label) (\(code))"
        } else {
            title = code
        }
        let price = String(format: "%.2f", quote.price)
        let changePercent = String(format: "%+.2f%%", quote.changePercent)
        return "\(title) \(price) \(changePercent)"
    }

    /// 名称来自接口或别名,顺手折叠空白,保证复制结果始终只有一行
    private static func cleaned(_ name: String?) -> String? {
        guard let name else { return nil }
        let collapsed = name.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return collapsed.isEmpty ? nil : collapsed
    }
}
