import Foundation

/// 连续失败后的刷新退避:断网或接口挂掉时不要每 10 秒打一次,
/// 逐步拉长间隔(2×、4×、8×),上限 5 分钟;一次成功即回到用户设定值。
enum RefreshBackoff {
    /// 退避的上限(秒)
    static let maxInterval: TimeInterval = 300
    /// 至少按这个间隔刷新,避免设置极小值时把接口打爆
    static let minInterval: TimeInterval = 3

    static func interval(base: TimeInterval, consecutiveFailures: Int) -> TimeInterval {
        let floorInterval = max(minInterval, base)
        guard consecutiveFailures >= 2 else { return floorInterval }
        let steps = min(consecutiveFailures - 1, 6)
        let multiplied = floorInterval * pow(2, Double(steps))
        return min(maxInterval, multiplied)
    }
}
