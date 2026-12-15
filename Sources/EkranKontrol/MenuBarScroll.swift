import AppKit
import DisplayKit

/// Durum çubuğu simgesinin üzerinde kaydırmayı yakalar. Simgenin kendi penceresine gelen olaylar
/// uygulamanın yerel olay izleyicisine düşer; bu yüzden Erişilebilirlik izni gerekmez.
final class MenuBarScrollMonitor {
    private var monitor: Any?
    private var accumulator = ScrollAccumulator()
    private let handler: (NSScreen, Int) -> Void

    /// `handler`: kaydırmanın olduğu menü çubuğunun ekranı ve adım sayısı (yukarı pozitif).
    init(handler: @escaping (NSScreen, Int) -> Void) { self.handler = handler }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, let window = event.window,
                  String(describing: type(of: window)).contains("StatusBar") else { return event }
            let delta = ScrollAccumulator.normalized(delta: Double(event.scrollingDeltaY),
                                                     precise: event.hasPreciseScrollingDeltas,
                                                     invertedFromDevice: event.isDirectionInvertedFromDevice)
            let steps = self.accumulator.add(delta)
            if steps != 0, let screen = window.screen { self.handler(screen, steps) }
            return nil
        }
    }
}
