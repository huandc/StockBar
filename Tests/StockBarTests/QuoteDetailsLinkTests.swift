import Foundation
import Testing

@testable import StockBar

@Suite("行情详情页链接")
struct QuoteDetailsLinkTests {
    private func link(_ symbol: String, _ provider: QuoteProvider) -> String? {
        QuoteDetailsLink.url(for: symbol, provider: provider)?.absoluteString
    }

    @Test("Yahoo 使用代码页地址并清理空白")
    func yahooURL() {
        #expect(link("AAPL", .yahoo) == "https://finance.yahoo.com/quote/AAPL/")
        #expect(link("  600519.ss ", .yahoo) == "https://finance.yahoo.com/quote/600519.SS/")
        #expect(link("sh600519", .yahoo) == "https://finance.yahoo.com/quote/600519.SS/")
        #expect(link("hk700", .yahoo) == "https://finance.yahoo.com/quote/0700.HK/")
        #expect(QuoteDetailsLink.url(for: "  ", provider: .yahoo) == nil)
    }

    @Test("东方财富沪深港股美股路径")
    func eastMoneyMarkets() {
        #expect(link("600519.SS", .eastmoney) == "https://quote.eastmoney.com/sh600519.html")
        #expect(link("000001.SZ", .eastmoney) == "https://quote.eastmoney.com/sz000001.html")
        #expect(link("0700.HK", .eastmoney) == "https://quote.eastmoney.com/hk/00700.html")
        #expect(link("00700.HK", .eastmoney) == "https://quote.eastmoney.com/hk/00700.html")
        #expect(link("AAPL", .eastmoney) == "https://quote.eastmoney.com/us/AAPL.html")
        #expect(link("SH600519", .eastmoney) == "https://quote.eastmoney.com/sh600519.html")
        #expect(link("600519.SH", .eastmoney) == "https://quote.eastmoney.com/sh600519.html")
        #expect(link("HK700", .eastmoney) == "https://quote.eastmoney.com/hk/00700.html")
    }

    @Test("北交所使用 bj 路径,显式 .SZ 不被数字开头误导")
    func beijingPaths() {
        #expect(link("920001.BJ", .eastmoney) == "https://quote.eastmoney.com/bj/920001.html")
        #expect(link("920001", .eastmoney) == "https://quote.eastmoney.com/bj/920001.html")
        #expect(link("600519", .eastmoney) == "https://quote.eastmoney.com/sh600519.html")
        #expect(link("832000.SZ", .eastmoney) == "https://quote.eastmoney.com/sz832000.html")
    }

    @Test("东方财富无法解析的代码返回 nil")
    func invalidSymbols() {
        #expect(QuoteDetailsLink.url(for: "", provider: .eastmoney) == nil)
        #expect(QuoteDetailsLink.url(for: "AAPL.HK", provider: .eastmoney) == nil)
        #expect(QuoteDetailsLink.url(for: "ABC.XYZ", provider: .eastmoney) == nil)
    }
}
