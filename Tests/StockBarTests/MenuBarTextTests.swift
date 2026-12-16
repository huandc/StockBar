import Foundation
import Testing

@testable import StockBar

@Suite("菜单栏文本")
struct MenuBarTextTests {
    private let quote = Quote(
        symbol: "AAPL",
        price: 201.23,
        previousClose: 200,
        currency: "USD",
        marketTime: Date(timeIntervalSince1970: 1_800_000_000),
        name: "Apple"
    )

    private func render(_ format: MenuBarFormat, quote: Quote? = nil, template: String = "") -> String {
        MenuBarText.render(
            format: format,
            code: "AAPL",
            name: "Apple",
            quote: quote ?? self.quote,
            template: template
        )
    }

    @Test("价格、代码+价格、名称+价格")
    func basicFormats() {
        #expect(render(.price) == "201.23")
        #expect(render(.codePrice) == "AAPL 201.23")
        #expect(render(.namePrice) == "Apple 201.23")
    }

    @Test("仅涨跌幅带正负号")
    func percentFormat() {
        #expect(render(.percent) == "+0.61%")
    }

    @Test("箭头按涨跌方向")
    func arrowFormat() {
        #expect(render(.arrow) == "▲")
        let down = Quote(
            symbol: "AAPL", price: 198, previousClose: 200, currency: "USD",
            marketTime: nil, name: nil
        )
        #expect(render(.arrow, quote: down) == "▼")
        let flat = Quote(
            symbol: "AAPL", price: 200, previousClose: 200, currency: "USD",
            marketTime: nil, name: nil
        )
        #expect(render(.arrow, quote: flat) == "–")
    }

    @Test("自定义模板与缺省模板回退")
    func customFormat() {
        #expect(render(.custom, template: "{name} {changePercent}") == "Apple +0.61%")
        #expect(render(.custom, template: "   ") == "AAPL 201.23")
    }

    @Test("仅图标格式不占用文字,由视图使用趋势图标")
    func iconFormat() {
        #expect(render(.icon).isEmpty)
        #expect(MenuBarText.iconOnlySymbol == "chart.line.uptrend.xyaxis")
        let missing = MenuBarText.render(format: .icon, code: "AAPL", name: nil, quote: nil, template: "")
        #expect(missing.isEmpty)
    }

    @Test("没有行情时显示占位")
    func missingQuote() {
        let text = MenuBarText.render(
            format: .price, code: "TSLA", name: nil, quote: nil, template: ""
        )
        #expect(text == "TSLA --")
    }
}
