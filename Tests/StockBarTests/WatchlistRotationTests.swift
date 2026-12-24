import Foundation
import Testing

@testable import StockBar

@Suite("WatchlistRotation")
struct WatchlistRotationTests {

    @Test("英文逗号分隔、统一大写并去重")
    func normalizeBasic() {
        let list = WatchlistRotation.normalize("aapl, 0700.hk, MSFT , msft")
        #expect(list == ["AAPL", "0700.HK", "MSFT"])
    }

    @Test("中文逗号、分号与换行都可作为分隔符")
    func normalizeSeparators() {
        let raw = "AAPL，TSLA；NVDA\nBABA、0700.HK"
        #expect(WatchlistRotation.normalize(raw) == ["AAPL", "TSLA", "NVDA", "BABA", "0700.HK"])
    }

    @Test("空输入与纯分隔符返回空列表")
    func normalizeEmpty() {
        #expect(WatchlistRotation.normalize("").isEmpty)
        #expect(WatchlistRotation.normalize(" , ，\n ").isEmpty)
    }

    @Test("数量超过上限时截断")
    func normalizeCapsCount() {
        let raw = (1...20).map { "S\($0)" }.joined(separator: ",")
        let list = WatchlistRotation.normalize(raw)
        #expect(list.count == WatchlistRotation.maxSymbols)
        #expect(list.first == "S1")
        #expect(list.last == "S\(WatchlistRotation.maxSymbols)")
    }

    @Test("回写文本可被再次解析")
    func joinRoundTrip() {
        let symbols = ["AAPL", "0700.HK", "MSFT"]
        #expect(WatchlistRotation.normalize(WatchlistRotation.join(symbols)) == symbols)
    }

    @Test("自选输入中的交易所写法会先规范化再去重")
    func normalizesExchangePrefixes() {
        let list = WatchlistRotation.normalize("sh600519, 600519.SH, hk700, SZ000001, hk00700")
        #expect(list == ["600519.SS", "0700.HK", "000001.SZ"])
    }

    @Test("关闭轮显或只有一个符号时不轮显")
    func rotationSymbolsGate() {
        #expect(WatchlistRotation.rotationSymbols(watchlist: ["AAPL", "MSFT"], enabled: false).isEmpty)
        #expect(WatchlistRotation.rotationSymbols(watchlist: ["AAPL"], enabled: true).isEmpty)
        #expect(WatchlistRotation.rotationSymbols(watchlist: [], enabled: true).isEmpty)
        #expect(WatchlistRotation.rotationSymbols(watchlist: ["AAPL", "MSFT"], enabled: true) == ["AAPL", "MSFT"])
    }

    @Test("下标循环推进")
    func nextIndexWraps() {
        #expect(WatchlistRotation.nextIndex(after: 0, count: 3) == 1)
        #expect(WatchlistRotation.nextIndex(after: 2, count: 3) == 0)
        #expect(WatchlistRotation.nextIndex(after: 5, count: 3) == 0)
        #expect(WatchlistRotation.nextIndex(after: 0, count: 0) == 0)
    }

    @Test("越界下标被收敛到合法范围")
    func clampIndex() {
        #expect(WatchlistRotation.clampIndex(9, count: 3) == 2)
        #expect(WatchlistRotation.clampIndex(-2, count: 3) == 0)
        #expect(WatchlistRotation.clampIndex(1, count: 3) == 1)
        #expect(WatchlistRotation.clampIndex(4, count: 0) == 0)
    }

    @Test("上移一位")
    func movesItemUp() {
        let moved = WatchlistRotation.move(in: ["AAPL", "MSFT", "TSLA"], from: 1, to: 0)
        #expect(moved == ["MSFT", "AAPL", "TSLA"])
    }

    @Test("下移一位")
    func movesItemDown() {
        let moved = WatchlistRotation.move(in: ["AAPL", "MSFT", "TSLA"], from: 0, to: 1)
        #expect(moved == ["MSFT", "AAPL", "TSLA"])
    }

    @Test("原地不动或越界时原样返回")
    func ignoresInvalidMoves() {
        let list = ["AAPL", "MSFT"]
        #expect(WatchlistRotation.move(in: list, from: 1, to: 1) == list)
        #expect(WatchlistRotation.move(in: list, from: -1, to: 0) == list)
        #expect(WatchlistRotation.move(in: list, from: 0, to: 5) == list)
        #expect(WatchlistRotation.move(in: [], from: 0, to: 1).isEmpty)
    }

    @Test("拖拽按符号定位目标位置")
    func movesSymbolOntoAnother() {
        let list = ["AAPL", "MSFT", "TSLA"]
        #expect(WatchlistRotation.move(symbol: "AAPL", onto: "MSFT", in: list) == ["MSFT", "AAPL", "TSLA"])
        #expect(WatchlistRotation.move(symbol: "AAPL", onto: "TSLA", in: list) == ["MSFT", "TSLA", "AAPL"])
        #expect(WatchlistRotation.move(symbol: "TSLA", onto: "AAPL", in: list) == ["TSLA", "AAPL", "MSFT"])
        #expect(WatchlistRotation.move(symbol: "AAPL", onto: "AAPL", in: list) == list)
        #expect(WatchlistRotation.move(symbol: "AAPL", onto: "UNKNOWN", in: list) == list)
        #expect(WatchlistRotation.move(symbol: "UNKNOWN", onto: "AAPL", in: list) == list)
    }

    @Test("暂停开关只在轮显时切换")
    func pauseOnlyChangesWhileRotating() {
        #expect(WatchlistRotation.toggledPause(isPaused: false, isRotating: true))
        #expect(!WatchlistRotation.toggledPause(isPaused: true, isRotating: true))
        #expect(!WatchlistRotation.toggledPause(isPaused: false, isRotating: false))
        #expect(WatchlistRotation.toggledPause(isPaused: true, isRotating: false))
    }
}
