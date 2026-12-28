import Foundation
import UserNotifications

/// 一条待发的系统通知
struct AlertMessage: Equatable {
    let title: String
    let body: String
}

/// 把「触发的提醒 + 报价」拼成通知文案(纯函数,便于测试)
enum AlertNotifierContent {
    static func message(
        for alert: PriceAlert,
        price: Double,
        displayName: String?,
        localization l10n: Localization
    ) -> AlertMessage {
        let name = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let title = l10n.format("%@ 触发提醒", name.isEmpty ? alert.symbol : name)
        let body = l10n.format(
            "%@ %@ %@,现价 %@",
            alert.symbol,
            alert.direction.label(l10n),
            String(format: "%.2f", alert.threshold),
            String(format: "%.2f", price)
        )
        return AlertMessage(title: title, body: body)
    }

    /// 设置页「发送测试通知」的文案:确认系统能显示标题与正文
    static func testMessage(localization l10n: Localization) -> AlertMessage {
        AlertMessage(
            title: l10n.text("StockBar 通知测试"),
            body: l10n.text("如果你看到这条通知,说明系统通知可以正常送达。")
        )
    }
}

/// 系统通知发送器。通知中心只对带 bundle identifier 的 .app 生效,
/// 直接跑 .build/debug 下的可执行文件时静默跳过,不影响其它功能。
@MainActor
final class AlertNotifier {
    static let shared = AlertNotifier()

    private let center: UNUserNotificationCenter?
    private(set) var authorized = false

    init(bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        center = bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
    }

    var isAvailable: Bool { center != nil }

    /// 开启开关时请求授权;用户拒绝或系统未授权时返回 false
    func requestAuthorization() async -> Bool {
        guard let center else { return false }
        do {
            authorized = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            QuoteLog.fetch.error("通知授权失败 \(String(describing: error), privacy: .public)")
            authorized = false
        }
        return authorized
    }

    /// 启动时同步一次权限状态(已授权就不再弹系统对话框)
    func refreshAuthorization() async {
        guard let center else { return }
        let settings = await center.notificationSettings()
        authorized = settings.authorizationStatus == .authorized
    }

    func send(_ message: AlertMessage) {
        guard let center, authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.body = message.body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        center.add(request) { error in
            guard let error else { return }
            QuoteLog.fetch.error("发送通知失败 \(String(describing: error), privacy: .public)")
        }
    }
}
