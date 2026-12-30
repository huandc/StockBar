import Foundation

/// 设置页里可被搜索定位的一组设置
struct SettingsSection: Identifiable, Equatable {
    /// 与设置页里对应视图的 `.id(...)` 一致
    let id: String
    /// 显示标题的本地化 key(中文原文)
    let titleKey: String
    /// 额外命中词(英文别名、相关概念)
    let keywords: [String]
}

/// 设置项索引:输入关键字列出匹配的组,点击定位过去
enum SettingsSearch {
    static let sections: [SettingsSection] = [
        SettingsSection(id: "symbol", titleKey: "股票代码", keywords: ["symbol", "ticker", "code", "股票"]),
        SettingsSection(
            id: "provider", titleKey: "数据源",
            keywords: ["data source", "provider", "yahoo", "eastmoney", "东方财富", "降级", "备用"]
        ),
        SettingsSection(
            id: "refresh", titleKey: "刷新间隔",
            keywords: ["refresh", "interval", "交易时段", "session", "自动刷新"]
        ),
        SettingsSection(
            id: "format", titleKey: "菜单栏格式",
            keywords: ["format", "模板", "template", "箭头", "涨跌幅", "图标", "icon", "货币", "currency"]
        ),
        SettingsSection(
            id: "click", titleKey: "点击菜单栏图标",
            keywords: ["click", "action", "行为", "暂停", "pause", "轮显", "rotation"]
        ),
        SettingsSection(id: "width", titleKey: "菜单栏最大宽度", keywords: ["width", "截断", "宽度"]),
        SettingsSection(
            id: "rotation", titleKey: "菜单栏轮显自选列表",
            keywords: ["rotation", "watchlist", "自选", "轮显"]
        ),
        SettingsSection(id: "language", titleKey: "界面语言", keywords: ["language", "中文", "english"]),
        SettingsSection(id: "colors", titleKey: "配色方案", keywords: ["color", "颜色", "涨跌"]),
        SettingsSection(
            id: "alerts", titleKey: "价格提醒",
            keywords: ["alert", "阈值", "通知", "notification"]
        ),
        SettingsSection(
            id: "advanced", titleKey: "高级工具",
            keywords: ["诊断", "diagnostics", "备份", "backup", "导入", "导出", "恢复默认", "reset"]
        ),
    ]

    static func matches(_ query: String) -> [SettingsSection] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return [] }
        return sections.filter { section in
            section.titleKey.lowercased().contains(needle)
                || section.keywords.contains { $0.lowercased().contains(needle) }
        }
    }
}
