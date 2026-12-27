import Foundation
import Testing

@testable import StockBar

@Suite("代码历史")
struct SymbolHistoryTests {
    @Test("新代码放最前,大小写去重")
    func addsNewestFirstAndDeduplicates() {
        var list = ["MSFT", "AAPL"]
        list = SymbolHistory.adding("aapl", to: list)
        #expect(list == ["AAPL", "MSFT"])
        list = SymbolHistory.adding("TSLA", to: list)
        #expect(list == ["TSLA", "AAPL", "MSFT"])
    }

    @Test("空输入不改变历史")
    func ignoresBlank() {
        let list = ["AAPL"]
        #expect(SymbolHistory.adding("   ", to: list) == list)
        #expect(SymbolHistory.adding("", to: list) == list)
    }

    @Test("最多保留 10 条")
    func capsAtTen() {
        var list: [String] = []
        for index in 0..<15 {
            list = SymbolHistory.adding("S\(index)", to: list)
        }
        #expect(list.count == 10)
        #expect(list.first == "S14")
        #expect(list.last == "S5")
    }
}
