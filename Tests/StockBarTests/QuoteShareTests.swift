import Foundation
import Testing

@testable import StockBar

@Suite("行情分享文本")
struct QuoteShareTests {
    private func quote(
        _ symbol: String, _ price: Double, _ previousClose: Double, name: String?
    ) -> Quote {
        Quote(
            symbol: symbol,
            price: price,
            previousClose: previousClose,
            currency: "CNY",
            marketTime: nil,
            name: name
        )
    }

    @Test("包含名称、代码、价格与涨跌幅")
    func formatsFullLine() {
        let maotai = quote("600519.SS", 1341.99, 1355.30, name: "贵州茅台")
        #expect(QuoteShare.text(quote: maotai, name: "贵州茅台") == "贵州茅台 (600519.SS) 1341.99 -0.98%")
    }

    @Test("没有名称或名称与代码相同时不重复代码")
    func fallsBackToCode() {
        let aapl = quote("AAPL", 201.234, 200, name: nil)
        #expect(QuoteShare.text(quote: aapl, name: nil) == "AAPL 201.23 +0.62%")
        #expect(QuoteShare.text(quote: aapl, name: "  ") == "AAPL 201.23 +0.62%")
        #expect(QuoteShare.text(quote: aapl, name: " aapl ") == "AAPL 201.23 +0.62%")
    }

    @Test("名称空白折叠成单行,零涨跌带正号")
    func normalizesNameAndZeroChange() {
        let flat = quote("AAPL", 400, 400, name: "Apple")
        #expect(QuoteShare.text(quote: flat, name: "  Apple \n Inc.  ") == "Apple Inc. (AAPL) 400.00 +0.00%")
    }
}
