import Foundation

/// 最近使用过的股票代码历史(纯逻辑,便于测试)
enum SymbolHistory {
    static let maxCount = 10

    /// 记录一个代码:去掉首尾空白、统一大写、去重后放到最前,最多保留 10 条
    static func adding(_ raw: String, to history: [String]) -> [String] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return history }
        let upper = trimmed.uppercased()
        var list = history.filter { $0.uppercased() != upper }
        list.insert(upper, at: 0)
        if list.count > maxCount {
            list = Array(list.prefix(maxCount))
        }
        return list
    }
}
