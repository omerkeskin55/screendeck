import SwiftUI
import AppKit

private struct OSDView: View {
    let symbol: String
    let value: Double   // 0...1
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 22)).frame(width: 30)
            ProgressView(value: min(max(value, 0), 1)).frame(width: 150)
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct OSDTextView: View {
    let symbol: String
    let text: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 22)).frame(width: 30)
            Text(text).font(.title3)
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

/// Ekranın altında kısa süre görünen, tıklanmayan küçük gösterge.
final class OSDWindow {
    private static let visibleSeconds = 1.5
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        return p
    }()
    private var hideItem: DispatchWorkItem?

    func show(symbol: String, value: Double, on screen: NSScreen) {
        present(NSHostingView(rootView: OSDView(symbol: symbol, value: value)), on: screen, seconds: Self.visibleSeconds)
    }

    func showText(symbol: String, text: String, on screen: NSScreen, seconds: Double) {
        present(NSHostingView(rootView: OSDTextView(symbol: symbol, text: text)), on: screen, seconds: seconds)
    }

    private func present<V: View>(_ host: NSHostingView<V>, on screen: NSScreen, seconds: Double) {
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        panel.contentView = host
        panel.setContentSize(host.frame.size)
        panel.setFrameOrigin(NSPoint(x: screen.frame.midX - host.frame.width / 2, y: screen.frame.minY + 120))
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        hideItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; self?.panel.animator().alphaValue = 0 },
                                                 completionHandler: { self?.panel.orderOut(nil) })
        }
        hideItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }
}
