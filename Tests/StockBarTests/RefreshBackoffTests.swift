import Foundation
import Testing

@testable import StockBar

@Suite("刷新退避")
struct RefreshBackoffTests {
    @Test("正常时不改变用户设定的间隔")
    func keepsBaseInterval() {
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 0) == 10)
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 1) == 10)
    }

    @Test("连续失败后指数拉长")
    func doublesOnFailures() {
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 2) == 20)
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 3) == 40)
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 4) == 80)
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 5) == 160)
    }

    @Test("上限 5 分钟")
    func capsAtMaximum() {
        #expect(RefreshBackoff.interval(base: 10, consecutiveFailures: 6) == RefreshBackoff.maxInterval)
        #expect(RefreshBackoff.interval(base: 60, consecutiveFailures: 4) == RefreshBackoff.maxInterval)
        #expect(RefreshBackoff.interval(base: 600, consecutiveFailures: 0) == 600)
    }

    @Test("间隔过小时按 3 秒兜底")
    func appliesMinimum() {
        #expect(RefreshBackoff.interval(base: 1, consecutiveFailures: 0) == RefreshBackoff.minInterval)
        #expect(RefreshBackoff.interval(base: 1, consecutiveFailures: 2) == 6)
    }

    @Test("基线 60 秒时退避到 4 倍")
    func worksWithSlowerBase() {
        #expect(RefreshBackoff.interval(base: 60, consecutiveFailures: 3) == 240)
    }
}
