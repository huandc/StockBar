import Foundation
import Testing

@testable import StockBar

@Suite("提醒通知文案")
struct AlertNotifierTests {
    private func alert(symbol: String = "AAPL", threshold: Double = 200, direction: AlertDirection = .above)
        -> PriceAlert
    {
        PriceAlert(symbol: symbol, threshold: threshold, direction: direction)
    }

    @Test("有名称时标题用名称,正文带方向、阈值与现价")
    func usesDisplayNameInTitle() {
        let message = AlertNotifierContent.message(
            for: alert(),
            price: 201.234,
            displayName: "苹果",
            localization: .chinese
        )
        #expect(message.title == "苹果 触发提醒")
        #expect(message.body == "AAPL 上破 200.00,现价 201.23")
    }

    @Test("没有名称时标题回退到代码")
    func fallsBackToSymbol() {
        let message = AlertNotifierContent.message(
            for: alert(symbol: "600519.SS"),
            price: 1341.99,
            displayName: "   ",
            localization: .chinese
        )
        #expect(message.title == "600519.SS 触发提醒")
        #expect(message.body.hasPrefix("600519.SS "))
    }

    @Test("英文界面用英文方向与文案")
    func englishContent() {
        let message = AlertNotifierContent.message(
            for: alert(symbol: "MSFT", threshold: 400, direction: .below),
            price: 398.456,
            displayName: "Microsoft",
            localization: .english
        )
        #expect(message.title == "Microsoft alert triggered")
        #expect(message.body == "MSFT Crosses below 400.00, now 398.46")
    }

    @Test("测试通知有本地化标题与正文")
    func testMessageLocalized() {
        let chinese = AlertNotifierContent.testMessage(localization: .chinese)
        #expect(chinese.title == "StockBar 通知测试")
        #expect(chinese.body == "如果你看到这条通知,说明系统通知可以正常送达。")
        let english = AlertNotifierContent.testMessage(localization: .english)
        #expect(english.title == "StockBar notification test")
        #expect(english.body.lowercased().contains("notification"))
    }
}
