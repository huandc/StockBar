import Foundation
import Testing

@testable import StockBar

@Suite("自选列表行")
struct WatchlistSummaryTests {
    private func quote(_ symbol: String, _ price: Double, _ previousClose: Double, name: String?) -> Quote {
        Quote(
            symbol: symbol,
            price: price,
            previousClose: previousClose,
            currency: "USD",
            marketTime: Date(timeIntervalSince1970: 1_800_000_000),
            name: name
        )
    }

    @Test("按给定顺序生成行,价格与涨跌幅格式正确")
    func buildsRows() {
        let quotes = [
            "AAPL": quote("AAPL", 201.234, 200, name: "Apple"),
            "MSFT": quote("MSFT", 398.456, 400, name: "Microsoft"),
        ]
        let rows = WatchlistSummary.rows(symbols: ["AAPL", "MSFT"], quotes: quotes)

        #expect(rows.map(\.symbol) == ["AAPL", "MSFT"])
        #expect(rows[0].name == "Apple")
        #expect(rows[0].priceText == "201.23")
        #expect(rows[0].changeText == "+0.62%")
        #expect(rows[0].changePercent ?? 0 > 0)
        #expect(rows[1].changeText == "-0.39%")
        #expect(!rows[0].isPlaceholder)
    }

    @Test("没有行情的符号显示占位符")
    func placeholderForMissingQuote() {
        let rows = WatchlistSummary.rows(symbols: ["AAPL", "TSLA"], quotes: [:])
        #expect(rows.count == 2)
        let allPlaceholders = rows.allSatisfy { $0.isPlaceholder }
        #expect(allPlaceholders)
        #expect(rows[0].priceText == WatchlistSummary.placeholder)
        #expect(rows[0].changeText.isEmpty)
        #expect(rows[0].name == nil)
    }

    @Test("previousClose 为 0 时不计算涨跌幅")
    func avoidsDivideByZero() {
        let rows = WatchlistSummary.rows(
            symbols: ["NEW"],
            quotes: ["NEW": quote("NEW", 10, 0, name: nil)]
        )
        #expect(rows[0].changePercent == nil)
        #expect(rows[0].changeText.isEmpty)
        #expect(rows[0].priceText == "10.00")
    }

    @Test("行内走势点来自价格采样,采样不足时为空")
    func sparklinePoints() {
        var trend = PriceTrend()
        for (index, price) in [100.0, 110.0, 105.0].enumerated() {
            trend.append(PriceSample(at: Date(timeIntervalSince1970: Double(index)), price: price))
        }
        let rows = WatchlistSummary.rows(
            symbols: ["AAPL", "MSFT"],
            quotes: ["AAPL": quote("AAPL", 105, 100, name: "Apple")],
            trends: ["AAPL": trend]
        )
        #expect(rows[0].sparkline.count == 3)
        #expect(rows[0].sparkline.first == CGPoint(x: 0, y: 0))
        #expect(rows[1].sparkline.isEmpty)
    }

    @Test("按下标查找,未知符号返回 nil")
    func indexLookup() {
        #expect(WatchlistSummary.index(of: "MSFT", in: ["AAPL", "MSFT"]) == 1)
        #expect(WatchlistSummary.index(of: "TSLA", in: ["AAPL", "MSFT"]) == nil)
    }
}
