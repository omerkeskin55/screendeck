import AppKit
import ApplicationServices
import DisplayKit

/// Pencere sürüklenirken iki yol sunar; ikisinde de pencere fare bırakılınca hedefe oturur:
/// - ⌘ basılıyken bölge düzeni gösterilir;
/// - ⌘'siz, imleç ekran kenarına ya da köşesine gelince Rectangle gibi yarım / tam ekran / çeyrek önizlenir.
/// Yalnızca gerçekten bir pencere taşınıyorsa devreye girer (⌘ ile dosya sürüklemek ya da metin seçmek karışmaz).
final class DragZones {
    var layout: ZoneLayout = .twoColumns
    var commandZonesOn = true
    var edgeSnapOn = true

    private var monitors: [Any] = []
    private var window: AXUIElement?
    private var startOrigin: CGPoint?
    private var mouseDownAt: CGPoint?      // pencere sorgusu ancak sürükleme başlayınca yapılır
    private var target: (area: CGRect, unit: UnitRect)?
    private var lastCheck = Date.distantPast
    private let overlay = ZoneOverlay()

    /// Ayarlar değişince çağrılır: bir özellik açıksa izleme çalışır, ikisi de kapalıysa durur.
    func apply() {
        if commandZonesOn || edgeSnapOn { start() } else { stop() }
    }

    private func start() {
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0) }) {
            monitors.append(m)
        }
    }

    private func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        reset()
    }

    private func reset() {
        window = nil
        startOrigin = nil
        mouseDownAt = nil
        hideOverlay()
    }

    private func hideOverlay() {
        target = nil
        overlay.hide()
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            // Her tıklamada başka uygulamaya Erişilebilirlik sorgusu göndermemek için yalnızca konum saklanır;
            // pencere, sürükleme başlayınca ilk olayda bulunur.
            window = nil
            startOrigin = nil
            mouseDownAt = WindowMover.cursorLocation()
            target = nil
        case .leftMouseDragged:
            resolveWindowIfNeeded()
            updateOverlay(command: event.modifierFlags.contains(.command))
        case .flagsChanged:
            if !event.modifierFlags.contains(.command), commandZonesOn { hideOverlay() }
        case .leftMouseUp:
            if let target, let window {
                WindowMover.setFrame(window, windowFrame(for: target.unit, in: target.area))
            }
            reset()
        default:
            break
        }
    }

    private func resolveWindowIfNeeded() {
        guard window == nil, let down = mouseDownAt else { return }
        mouseDownAt = nil
        window = WindowMover.window(at: down)
        startOrigin = window.flatMap { WindowMover.frame(of: $0) }?.origin
    }

    private func updateOverlay(command: Bool) {
        // Pencere okuması her sürükleme olayında gerekmez.
        guard Date().timeIntervalSince(lastCheck) > 0.03 else { return }
        lastCheck = Date()
        guard let window, let start = startOrigin, let frame = WindowMover.frame(of: window), frame.origin != start else {
            return hideOverlay()
        }
        let cursor = WindowMover.cursorLocation()
        let screens = WindowMover.screens()
        guard let screen = screens.first(where: { $0.frame.contains(cursor) }) else { return hideOverlay() }

        if command && commandZonesOn {
            let index = zoneIndex(at: cursor, in: screen.area, zones: layout.zones)
            target = index.map { (screen.area, layout.zones[$0]) }
            overlay.show(on: screen, zones: layout.zones, highlighted: index)
        } else if edgeSnapOn,
                  let snap = DisplayKit.edgeSnap(cursor: cursor, screen: screen.frame, allScreens: screens.map(\.frame)) {
            target = (screen.area, snap.unit)
            overlay.show(on: screen, zones: [snap.unit], highlighted: 0)
        } else {
            hideOverlay()
        }
    }
}
