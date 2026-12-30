import Foundation
import Testing

@testable import StockBar

@Suite("货币符号")
struct CurrencySymbolTests {
    @Test("按货币代码映射常见符号")
    func mapsCurrencyCodes() {
        #expect(CurrencySymbol.prefix(currency: "USD", symbol: "AAPL") == "$")
        #expect(CurrencySymbol.prefix(currency: "CNY", symbol: "600519.SS") == "¥")
        #expect(CurrencySymbol.prefix(currency: "HKD", symbol: "0700.HK") == "HK$")
        #expect(CurrencySymbol.prefix(currency: "EUR", symbol: "SAP") == "€")
        #expect(CurrencySymbol.prefix(currency: "SEK", symbol: "VOLV-B") == "SEK ")
    }

    @Test("货币代码缺失时按代码后缀兜底")
    func fallsBackToSymbolSuffix() {
        #expect(CurrencySymbol.prefix(currency: "", symbol: "600519.SS") == "¥")
        #expect(CurrencySymbol.prefix(currency: "", symbol: "000001.SZ") == "¥")
        #expect(CurrencySymbol.prefix(currency: "", symbol: "920001.BJ") == "¥")
        #expect(CurrencySymbol.prefix(currency: "", symbol: "0700.HK") == "HK$")
        #expect(CurrencySymbol.prefix(currency: "", symbol: "AAPL") == "$")
        #expect(CurrencySymbol.prefix(currency: "  ", symbol: "aapl") == "$")
    }
}
