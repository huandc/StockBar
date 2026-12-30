import Foundation
import Testing

@testable import StockBar

@Suite("设置项搜索")
struct SettingsSearchTests {
    @Test("空查询不返回结果")
    func emptyQuery() {
        #expect(SettingsSearch.matches("").isEmpty)
        #expect(SettingsSearch.matches("   ").isEmpty)
    }

    @Test("按标题命中(中文子串)")
    func matchesChineseTitle() {
        #expect(SettingsSearch.matches("宽度").map(\.id) == ["width"])
        #expect(SettingsSearch.matches("配色").map(\.id) == ["colors"])
        #expect(SettingsSearch.matches("提醒").map(\.id) == ["alerts"])
    }

    @Test("按关键词命中,忽略大小写")
    func matchesKeywordsCaseInsensitive() {
        #expect(SettingsSearch.matches("yahoo").map(\.id) == ["provider"])
        #expect(SettingsSearch.matches("EASTMONEY").map(\.id) == ["provider"])
        #expect(SettingsSearch.matches("notification").map(\.id) == ["alerts"])
        #expect(SettingsSearch.matches("backup").map(\.id) == ["advanced"])
        #expect(SettingsSearch.matches("pause").map(\.id) == ["click"])
        #expect(SettingsSearch.matches("货币").map(\.id) == ["format"])
    }

    @Test("没有命中时返回空")
    func noMatches() {
        #expect(SettingsSearch.matches("不存在的设置项").isEmpty)
    }

    @Test("每个分组 id 唯一")
    func uniqueIDs() {
        let ids = SettingsSearch.sections.map(\.id)
        #expect(Set(ids).count == ids.count)
    }
}
