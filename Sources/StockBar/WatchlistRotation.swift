import Foundation

/// 自选列表与菜单栏轮显的纯逻辑(便于单测)
enum WatchlistRotation {
    /// 自选列表最多参与的符号数(菜单栏轮显时每个 tick 都要拉一次行情,不宜过大)
    static let maxSymbols = 12

    /// 解析用户输入:`AAPL, 0700.HK` 或换行分隔;统一大写、去重、去掉空项并限制数量
    static func normalize(_ raw: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",，;；、\n\r\t")
        var seen = Set<String>()
        var result: [String] = []
        for part in raw.components(separatedBy: separators) {
            let symbol = part.trimmingCharacters(in: .whitespaces).uppercased()
            guard !symbol.isEmpty, !seen.contains(symbol) else { continue }
            seen.insert(symbol)
            result.append(symbol)
        }
        return Array(result.prefix(maxSymbols))
    }

    /// 回写给输入框的文本形式
    static func join(_ symbols: [String]) -> String {
        symbols.joined(separator: ", ")
    }

    /// 菜单栏实际轮显的符号列表
    /// - Returns: 开启轮显且至少两个符号时返回自选列表;否则返回空数组,表示沿用单符号模式
    static func rotationSymbols(watchlist: [String], enabled: Bool) -> [String] {
        guard enabled else { return [] }
        return watchlist.count > 1 ? Array(watchlist.prefix(maxSymbols)) : []
    }

    /// 把某个符号在列表里挪到新位置(越界或原地不动时原样返回)
    static func move(in symbols: [String], from: Int, to: Int) -> [String] {
        guard symbols.indices.contains(from), symbols.indices.contains(to), from != to else {
            return symbols
        }
        var copy = symbols
        let item = copy.remove(at: from)
        copy.insert(item, at: to)
        return copy
    }

    /// 拖拽排序:按符号定位,把被拖动的一行放到目标行的位置
    static func move(symbol dragged: String, onto target: String, in symbols: [String]) -> [String] {
        guard dragged != target,
            let from = symbols.firstIndex(of: dragged),
            let to = symbols.firstIndex(of: target)
        else { return symbols }
        return move(in: symbols, from: from, to: to)
    }

    /// 下一个轮显下标(到达末尾回到开头)
    static func nextIndex(after index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((index % count) + 1) % count
    }

    /// 把下标收敛到合法范围(自选列表增删后可能越界)
    static func clampIndex(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index, 0), count - 1)
    }

    /// 「暂停/继续轮显」点击后的暂停状态:未在轮显时保持原状
    static func toggledPause(isPaused: Bool, isRotating: Bool) -> Bool {
        isRotating ? !isPaused : isPaused
    }
}
