import AppKit
import ApplicationServices
import DisplayKit

/// ⌘ basılıyken pencere sürüklenince bölgeleri gösterir; fare bırakılınca pencere bölgeye oturur.
/// Yalnızca gerçekten bir pencere taşınıyorsa devreye girer (⌘ ile dosya sürüklemek karışmaz).
final class DragZones {
    var layout: ZoneLayout = .twoColumns
    private var monitors: [Any] = []
    private var window: AXUIElement?
    private var startOrigin: CGPoint?
    private var activeZone: (screen: WindowMover.Screen, index: Int)?
    private var lastCheck = Date.distantPast
    private let overlay = ZoneOverlay()

    var isRunning: Bool { !monitors.isEmpty }

    func start() {
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0) }) {
            monitors.append(m)
        }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        reset()
    }

    private func reset() {
        window = nil
        startOrigin = nil
        activeZone = nil
        overlay.hide()
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            window = WindowMover.window(at: WindowMover.cursorLocation())
            startOrigin = window.flatMap { WindowMover.frame(of: $0) }?.origin
            activeZone = nil
        case .leftMouseDragged:
            guard event.modifierFlags.contains(.command) else { return hideOverlay() }
            updateOverlay()
        case .flagsChanged:
            if !event.modifierFlags.contains(.command) { hideOverlay() }
        case .leftMouseUp:
            if let zone = activeZone, let window {
                WindowMover.setFrame(window, windowFrame(for: layout.zones[zone.index], in: zone.screen.area))
            }
            reset()
        default:
            break
        }
    }

    private func hideOverlay() {
        activeZone = nil
        overlay.hide()
    }

    private func updateOverlay() {
        // Pencere okuması her sürükleme olayında gerekmez.
        guard Date().timeIntervalSince(lastCheck) > 0.03 else { return }
        lastCheck = Date()
        guard let window, let start = startOrigin, let frame = WindowMover.frame(of: window), frame.origin != start else {
            return hideOverlay()
        }
        let cursor = WindowMover.cursorLocation()
        guard let screen = WindowMover.screens().first(where: { $0.frame.contains(cursor) }) else { return hideOverlay() }
        let index = zoneIndex(at: cursor, in: screen.area, zones: layout.zones)
        activeZone = index.map { (screen, $0) }
        overlay.show(on: screen, zones: layout.zones, highlighted: index)
    }
}
