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
                if c.status == .unresponsive { c.retry() }
                self.restoreValues(of: c)
            }
        }
    }

    private func restoreValues(of c: DisplayController) {
        guard let stored = store.values(for: c.identity.key) else { return }
        for control in Control.allCases {
            // Dahili parlaklığı sistem kendisi geri yükler; eski kayıtlı değer onu ezmemeli.
            if c.isBuiltIn && control == .brightness { continue }
            if let value = stored[control], c.supported.contains(control) { c.set(control, value) }
        }
    }
}
