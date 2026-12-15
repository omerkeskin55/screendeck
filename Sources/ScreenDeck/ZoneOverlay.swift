import SwiftUI
import AppKit
import DisplayKit

final class ZoneOverlayModel: ObservableObject {
    @Published var zones: [CGRect] = []        // görünüm koordinatlarında (sol-üst)
    @Published var highlighted: Int?
}

private struct ZoneOverlayView: View {
    @ObservedObject var model: ZoneOverlayModel
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(model.zones.enumerated()), id: \.offset) { index, rect in
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor.opacity(model.highlighted == index ? 0.35 : 0.12))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.accentColor.opacity(model.highlighted == index ? 0.9 : 0.4), lineWidth: 2))
                    .frame(width: rect.width - 8, height: rect.height - 8)
                    .offset(x: rect.minX + 4, y: rect.minY + 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Sürüklerken bölgeleri gösteren, tıklanmayan tam ekran şeffaf panel.
final class ZoneOverlay {
    private let model = ZoneOverlayModel()
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.level = .floating
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]
        p.contentView = NSHostingView(rootView: ZoneOverlayView(model: model))
        return p
    }()

    var isVisible: Bool { panel.isVisible }

    /// `screen`: bölgeler bu ekranda gösterilir; `areaTopLeft` kullanılabilir alan (sol-üst orijin).
    func show(on screen: WindowMover.Screen, zones: [UnitRect], highlighted: Int?) {
        let rects = zones.map { windowFrame(for: $0, in: screen.area) }
            .map { $0.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY) }
        model.zones = rects
        model.highlighted = highlighted
        let height = NSScreen.screens.first?.frame.height ?? 0
        let frame = NSRect(x: screen.frame.minX, y: height - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() { panel.orderOut(nil) }
}
