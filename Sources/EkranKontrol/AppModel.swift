import SwiftUI
import DisplayKit

final class AppModel: ObservableObject {
    @Published private(set) var displays: [DisplayController] = []
    @Published private(set) var presets: [Preset] = []
    /// Denetleyiciler değer değiştirince artar; görünümü yeniler.
    @Published private(set) var revision = 0
    @Published var accessibilityGranted = false

    let store: SettingsStore
    private let work = DispatchQueue(label: "EkranKontrol.work")
    private let restoreScheduler = DispatchScheduler(label: "EkranKontrol.restore")
    private let snapshotLock = NSLock()
    private var snapshot: [DisplayController] = []
    private var coordinator: RestoreCoordinator!
    private var events: SystemEvents?
    private var dirty: [String: [Control: Int]] = [:]
    private var saveItem: DispatchWorkItem?
    var mutedVolumes: [String: Int] = [:]
    var pollTimer: Timer?
    lazy var keyTap = MediaKeyTap { [weak self] key in self?.handleMediaKey(key) ?? false }

    init(store: SettingsStore = SettingsStore(directory: SettingsStore.defaultDirectory())) {
        self.store = store
        presets = store.presets
        coordinator = RestoreCoordinator(store: store, scheduler: restoreScheduler) { [weak self] in
            self?.currentSnapshot() ?? []
        }
        events = SystemEvents(onDisplaysChanged: { [weak self] in self?.rediscover(restore: true) },
                              onWake: { [weak self] in self?.coordinator.didWake() })
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                               object: nil, queue: nil) { [weak self] _ in
            self?.flushSaves()
            SoftwareDimBackend.restoreAll()
        }
        rediscover(restore: true)
        startKeyHandling()
    }

    private func currentSnapshot() -> [DisplayController] {
        snapshotLock.lock(); defer { snapshotLock.unlock() }
        return snapshot
    }

    func rediscover(restore: Bool) {
        work.async { [weak self] in
            guard let self else { return }
            let found = DisplayCatalog.discover()
            for c in found {
                c.onChange = { [weak self] in DispatchQueue.main.async { self?.revision += 1 } }
            }
            self.snapshotLock.lock(); self.snapshot = found; self.snapshotLock.unlock()
            DispatchQueue.main.async { self.displays = found }
            if restore { self.coordinator.displaysChanged() }
        }
    }

    // MARK: değer ayarlama

    func userSet(_ control: Control, _ value: Int, on d: DisplayController) {
        d.set(control, value)
        let key = d.identity.key
        dirty[key, default: store.values(for: key) ?? [:]][control] = d.values[control]?.current ?? value
        saveItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.flushSaves() }
        saveItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: item)
    }

    private func flushSaves() {
        let pending = dirty
        dirty = [:]
        for (key, values) in pending { store.saveValues(values, for: key) }
    }

    func retry(_ d: DisplayController) {
        work.async { [weak self] in
            self?.coordinator.retry(d)
            DispatchQueue.main.async { self?.revision += 1 }
        }
    }

    // MARK: ön ayarlar

    func savePresetFromCurrent(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        var entries: [String: [String: Int]] = [:]
        for d in displays {
            let values = d.values.filter { d.supported.contains($0.key) }
            if !values.isEmpty { entries[d.identity.key] = values.mapValues(\.current).reduce(into: [:]) { $0[$1.key.rawValue] = $1.value } }
        }
        store.savePreset(Preset(name: name, displays: entries))
        presets = store.presets
    }

    func apply(_ preset: Preset) {
        for d in displays {
            guard let entry = preset.displays[d.identity.key] else { continue }
            for (raw, value) in entry {
                if let control = Control(rawValue: raw) { userSet(control, value, on: d) }
            }
        }
    }

    func deletePreset(named name: String) {
        store.deletePreset(named: name)
        presets = store.presets
    }
}
