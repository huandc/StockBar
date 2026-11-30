import Foundation
import Testing

@testable import StockBar

@Suite("行情缓存")
struct QuoteCacheTests {
    private func quote(_ symbol: String, _ price: Double) -> Quote {
        Quote(
            symbol: symbol,
            price: price,
            previousClose: price - 1,
            currency: "USD",
            marketTime: Date(timeIntervalSince1970: 1_800_000_000),
            name: "Test"
        )
    }

    @Test("存入后按大写键取回")
    func storeAndLookup() {
        var cache = QuoteCache()
        cache.store(quote("aapl", 190.5))
        #expect(cache.count == 1)
        #expect(cache.cached(for: " AAPL ")?.quote.price == 190.5)
        #expect(cache.cached(for: "MSFT") == nil)
    }

    @Test("空代码不写入")
    func ignoresEmptySymbol() {
        var cache = QuoteCache()
        cache.store(quote("   ", 1))
        #expect(cache.count == 0)
    }

    @Test("超出上限时保留最新的")
    func trimsToLimit() {
        var cache = QuoteCache()
        for index in 0..<(QuoteCache.maxEntries + 3) {
            cache.store(
                quote("S\(index)", Double(index)),
                at: Date(timeIntervalSince1970: 1_000 + Double(index))
            )
        }
        #expect(cache.count == QuoteCache.maxEntries)
        #expect(cache.cached(for: "S0") == nil)
        #expect(cache.cached(for: "S\(QuoteCache.maxEntries + 2)") != nil)
    }

    @Test("过期条目在 sanitized 时被丢弃")
    func sanitizedDropsExpired() {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        var cache = QuoteCache()
        cache.store(quote("OLD", 1), at: now.addingTimeInterval(-QuoteCache.maxAge - 60))
        cache.store(quote("NEW", 2), at: now.addingTimeInterval(-60))

        let cleaned = cache.sanitized(now: now)
        #expect(cleaned.count == 1)
        #expect(cleaned.cached(for: "OLD") == nil)
        #expect(cleaned.cached(for: "NEW")?.quote.price == 2)
    }

    @Test("JSON 往返保持内容")
    func codableRoundTrip() throws {
        var cache = QuoteCache()
        let saved = Date(timeIntervalSince1970: 1_900_000_000)
        cache.store(quote("600519.SS", 1341.99), at: saved)

        let data = try JSONEncoder().encode(cache)
        let restored = try JSONDecoder().decode(QuoteCache.self, from: data)
        #expect(restored == cache)
        #expect(restored.cached(for: "600519.SS")?.savedAt == saved)
        #expect(restored.cached(for: "600519.SS")?.quote.currency == "USD")
    }
}
