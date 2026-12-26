import Foundation
import Testing

@testable import StockBar

@Suite("提醒阈值输入")
struct AlertThresholdInputTests {
    @Test("接受正数,忽略首尾空白")
    func acceptsPositiveNumbers() {
        #expect(AlertThresholdInput.value("1400") == 1400)
        #expect(AlertThresholdInput.value(" 1.5 ") == 1.5)
        #expect(AlertThresholdInput.value("1e3") == 1000)
        #expect(AlertThresholdInput.value("0.01") == 0.01)
        #expect(AlertThresholdInput.issue("1400") == nil)
    }

    @Test("空输入与非数字无效")
    func rejectsNonNumbers() {
        #expect(AlertThresholdInput.value("") == nil)
        #expect(AlertThresholdInput.value("abc") == nil)
        #expect(AlertThresholdInput.value("nan") == nil)
        #expect(AlertThresholdInput.value("inf") == nil)
        #expect(AlertThresholdInput.issue("abc") == .invalidNumber)
    }

    @Test("零与负数无效,并给出本地化提示")
    func rejectsNonPositiveWithHint() {
        #expect(AlertThresholdInput.value("0") == nil)
        #expect(AlertThresholdInput.value("-5") == nil)
        #expect(AlertThresholdInput.issue("0") == .notPositive)
        #expect(AlertThresholdInput.hint(for: "abc", localization: .english) == "Enter a valid numeric price")
        #expect(AlertThresholdInput.hint(for: "0", localization: .chinese) == "提醒价格必须大于 0")
        #expect(AlertThresholdInput.hint(for: "", localization: .chinese) == nil)
        #expect(AlertThresholdInput.hint(for: "1.5", localization: .chinese) == nil)
    }
}
