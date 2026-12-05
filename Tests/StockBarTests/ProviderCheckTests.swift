import Foundation
import Testing

@testable import StockBar

@Suite("数据源自检")
struct ProviderCheckTests {
    @Test("探测代码按数据源区分")
    func probeSymbols() {
        #expect(ProviderCheck.probeSymbol(for: .yahoo) == "AAPL")
        #expect(ProviderCheck.probeSymbol(for: .eastmoney) == "600519.SS")
    }

    @Test("成功时显示耗时")
    func describesSuccess() {
        let result = ProviderCheckResult(provider: .yahoo, succeeded: true, milliseconds: 312, failureReason: nil)
        #expect(ProviderCheck.describe(result, localization: .chinese) == "Yahoo Finance · 正常(312 ms)")
        #expect(ProviderCheck.describe(result, localization: .english) == "Yahoo Finance · OK (312 ms)")
    }

    @Test("失败时显示原因")
    func describesFailure() {
        let result = ProviderCheckResult(
            provider: .eastmoney,
            succeeded: false,
            milliseconds: 6001,
            failureReason: "请求超时"
        )
        #expect(ProviderCheck.describe(result, localization: .chinese) == "东方财富 · 失败:请求超时")
    }

    @Test("原因为空时回退到通用文案")
    func fallsBackWhenReasonMissing() {
        let result = ProviderCheckResult(provider: .yahoo, succeeded: false, milliseconds: 10, failureReason: nil)
        #expect(ProviderCheck.describe(result, localization: .chinese).hasSuffix("网络不可用"))
    }
}
