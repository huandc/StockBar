import AppKit
import Foundation
import SwiftUI
import Testing

@testable import StockBar

/// 文档图片由 `DocSnapshots` 离屏渲染生成(不是屏幕截图),这里验证它能产出
/// 合法 PNG 且结果可重复 —— 时间相关字段必须冻结,否则每次渲染字节都变。
@MainActor
struct DocSnapshotTests {
    private func renderPair() throws -> (panel: Data, menubar: Data) {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("stockbar-snap-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try DocSnapshots.render(into: root)
        return (
            try Data(contentsOf: root.appendingPathComponent("panel.png")),
            try Data(contentsOf: root.appendingPathComponent("menubar.png"))
        )
    }

    @Test("面板与菜单栏都能渲染成 PNG")
    func rendersPNGs() throws {
        let images = try renderPair()
        for data in [images.panel, images.menubar] {
            #expect(data.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "不是 PNG")
            #expect(data.count > 2_000, "图片太小,可能渲染成了空白")
        }
    }

    @Test("渲染结果稳定(时间字段已冻结)")
    func deterministic() throws {
        // 进程内多次渲染,文字抗锯齿会带来极小的字节差(同进程实测 65513~65522 字节),
        // 所以这里断言「尺寸一致且字节数相差 <0.5%」——时间若漏进画面(日期/秒数变化),
        // 差的不止这几个字节。
        let first = try renderPair()
        let second = try renderPair()
        #expect(first.panel.count > 0 && second.panel.count > 0)
        #expect(abs(first.panel.count - second.panel.count) <= first.panel.count / 200, "panel 字节数漂移过大")
        #expect(abs(first.menubar.count - second.menubar.count) <= first.menubar.count / 200, "menubar 字节数漂移过大")

        let firstSize = try imageSize(first.panel)
        let secondSize = try imageSize(second.panel)
        #expect(firstSize == secondSize)
        #expect(firstSize.width > 0 && firstSize.height > 0)
    }

    @Test("设置页能离屏渲染(折叠分组布局不崩)")
    func settingsRenders() throws {
        _ = NSApplication.shared
        let model = DocSnapshots.sampleModel(language: .zhHans)
        let view = SettingsView(onClose: {})
            .environmentObject(model)
            .background(Color(nsColor: .windowBackgroundColor))
            .frame(width: 380)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        guard let image = renderer.cgImage else {
            Issue.record("设置页渲染失败(可能布局求值出错)")
            return
        }
        #expect(image.width == 380)
        #expect(image.height > 400)
    }

    private func imageSize(_ data: Data) throws -> CGSize {
        guard let rep = NSBitmapImageRep(data: data) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
    }

    @Test("示例行情按当前语言格式化")
    func sampleModelUsesLanguage() {
        let english = DocSnapshots.sampleModel(language: .en)
        #expect(english.menuBarText.contains("600519.SS"))
        #expect(english.sourceStatusText.contains("Healthy"))
        let chinese = DocSnapshots.sampleModel(language: .zhHans)
        #expect(chinese.sourceStatusText.contains("正常"))
    }
}
