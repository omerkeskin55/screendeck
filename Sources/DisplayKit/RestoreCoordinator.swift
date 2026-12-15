import Foundation

/// Ekran takılınca ya da Mac uyanınca, kayıtlı değerleri ekranlara geri yazar.
/// Kayıtlı değeri olmayan ekrana hiçbir şey yazmaz.
public final class RestoreCoordinator {
    private static let delayMs = 2000

    private let store: SettingsStore
    private let scheduler: Scheduler
    private let controllers: () -> [DisplayController]

    public init(store: SettingsStore, scheduler: Scheduler, controllers: @escaping () -> [DisplayController]) {
        self.store = store
        self.scheduler = scheduler
        self.controllers = controllers
    }

    public func displaysChanged() { scheduleRestore() }
    public func didWake() { scheduleRestore() }

    /// "Tekrar dene": ekranı yeniden okur ve kayıtlı değerleri yeniden yazar.
    public func retry(_ controller: DisplayController) {
        controller.retry()
        restoreValues(of: controller)
    }

    private func scheduleRestore() {
        scheduler.after(milliseconds: Self.delayMs) { [weak self] in
            guard let self else { return }
            for c in self.controllers() {
                if c.status == .unresponsive { c.retry() } else { c.refresh() }   // uyku/takma sonrası gerçek değerler
                self.restoreValues(of: c)
            }
        }
    }

    private func restoreValues(of c: DisplayController) {
        guard let stored = store.values(for: c.identity.key) else { return }
        for control in Control.allCases {
            // Dahili parlaklığı sistem kendisi geri yükler; eski kayıtlı değer onu ezmemeli.
            if c.isBuiltIn && control == .brightness { continue }
            guard let value = stored[control], c.supported.contains(control) else { continue }
            // Ekranda zaten bu değer varsa yazmak gereksizdir; bazı monitörler her DDC yazmasında kendi göstergesini açar.
            if c.values[control]?.current == value { continue }
            c.set(control, value)
        }
    }
}
