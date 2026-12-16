import SwiftUI
import ServiceManagement
import DisplayKit

final class AppModel: ObservableObject {
    @Published private(set) var displays: [DisplayController] = []
    /// Ekran anahtarı → seçilebilir çözünürlükler. Ekran yapılandırması değişince ve menü açılınca okunur.
    @Published private(set) var resolutions: [String: (modes: [ResolutionMode], currentID: Int32?)] = [:]
    /// Denetleyiciler değer değiştirince artar; görünümü yeniler.
    @Published private(set) var revision = 0
    @Published var accessibilityGranted = false
    @Published private(set) var launchAtLogin = false
    @Published private(set) var keysEnabled = true
    @Published private(set) var visibility = AppearanceVisibility(trueTone: false, nightShift: false)
    @Published private(set) var trueToneOn: Bool?
    @Published private(set) var nightShiftOn: Bool?
    private let trueTone: AppearanceControl = TrueToneControl()
    private let nightShift: AppearanceControl = NightShiftControl()

    let store: SettingsStore
    let work = DispatchQueue(label: "EkranKontrol.work")
    private let restoreScheduler = DispatchScheduler(label: "EkranKontrol.restore")
    private let snapshotLock = NSLock()
    private var snapshot: [DisplayController] = []
    private var coordinator: RestoreCoordinator!
    private var events: SystemEvents?
    private var dirty: [String: [Control: Int]] = [:]
    private var saveItem: DispatchWorkItem?
    let osd = OSDWindow()
    var mutedVolumes: [String: Int] = [:]
    var pollTimer: Timer?
    // Bakım ve otomasyon (AppModel+Care.swift)
    @Published var syncEnabled = false
    @Published var syncOffset = 0
    @Published var eyeReminderOn = false
    @Published var idleDimOn = false
    var careTimer: Timer?
    var eyeCare = EyeCare(start: Date(), remind: false, dimWhenIdle: false)
    var lastSyncSource: Int?
    var lastSyncChange: Date?
    var idleSaved: [String: Int] = [:]
    let hotKeys = HotKeyCenter()
    // Pencere düzeni (AppModel+Windows.swift)
    @Published var windowKeysOn = true
    @Published var dragZonesOn = true
    @Published var edgeSnapOn = true
    @Published var zoneLayout: ZoneLayout = .twoColumns
    var windowKeyIDs: [UInt32] = []
    @Published var shortcutConflicts: [String] = []
    let dragZones = DragZones()
    lazy var keyTap = MediaKeyTap { [weak self] key in self?.handleMediaKey(key) ?? false }

    init(store: SettingsStore = SettingsStore(directory: SettingsStore.defaultDirectory())) {
        self.store = store
        keysEnabled = store.keysEnabled
        launchAtLogin = SMAppService.mainApp.status == .enabled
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
        refreshAppearance()
        rediscover(restore: true)
        startKeyHandling()
        startCare()
        startWindows()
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
            DispatchQueue.main.async { self.displays = found; self.refreshAppearance(); self.refreshResolutions() }
            if restore { self.coordinator.displaysChanged() }
        }
    }

    // MARK: çözünürlük

    func refreshResolutions() {
        resolutions = displays.reduce(into: [:]) { result, d in
            if let id = DisplayModes.displayID(for: d.identity) { result[d.identity.key] = DisplayModes.options(for: id) }
        }
    }

    /// Yapılandırma değişince `SystemEvents` ekranları yeniden bulur; burada yalnızca liste güncellenir.
    func setResolution(_ modeID: Int32, on d: DisplayController) {
        guard let id = DisplayModes.displayID(for: d.identity) else { return }
        DisplayModes.apply(modeID, to: id)
        refreshResolutions()
    }

    // MARK: değer ayarlama

    func userSet(_ control: Control, _ value: Int, on d: DisplayController, showOSD: Bool = true) {
        d.set(control, value)
        if control == .brightness { noteManualBrightness(d) }
        if showOSD { showOnScreen(control, d) }
        let key = d.identity.key
        dirty[key, default: store.values(for: key) ?? [:]][control] = d.values[control]?.current ?? value
        saveItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.flushSaves() }
        saveItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: item)
    }

    private func showOnScreen(_ control: Control, _ d: DisplayController) {
        guard let v = d.values[control], v.max > 0 else { return }
        let screen = NSScreen.screens.first { controller(for: $0) === d } ?? NSScreen.main
        guard let screen else { return }
        let symbol: String
        switch control {
        case .brightness: symbol = "sun.max.fill"
        case .contrast: symbol = "circle.lefthalf.filled"
        case .volume: symbol = v.current == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill"
        case .softDim: symbol = "moon.fill"
        }
        osd.show(symbol: symbol, value: Double(v.current) / Double(v.max), on: screen)
    }

    func controller(for screen: NSScreen) -> DisplayController? {
        guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
        let id = n.uint32Value
        let identity = DisplayIdentity(vendor: CGDisplayVendorNumber(id), model: CGDisplayModelNumber(id),
                                       serial: CGDisplaySerialNumber(id))
        return displays.first { $0.identity == identity }
    }

    func setInputSource(_ code: Int, on d: DisplayController) { d.setInputSource(code) }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            store.launchAtLogin = on
        } catch {
            NSLog("Girişte açma ayarı değiştirilemedi: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setKeysEnabled(_ on: Bool) {
        store.keysEnabled = on
        keysEnabled = on
    }

    private func flushSaves() {
        let pending = dirty
        dirty = [:]
        for (key, values) in pending { store.saveValues(values, for: key) }
    }

    /// Uyku ya da bağlantı yeniden kurulumundan sonra eski DDC tutamacı ölmüş olabilir;
    /// bu yüzden "Tekrar dene" ekranları baştan keşfeder ve kayıtlı değerleri yazar.
    func retry(_ d: DisplayController) {
        rediscover(restore: true)
    }

    // MARK: True Tone / Night Shift

    /// Durumu macOS tutar; menü açılırken ve her değişiklikten sonra gerçek durum yeniden okunur.
    func refreshAppearance() {
        visibility = appearanceVisibility(trueTone: trueTone, nightShift: nightShift,
                                          hasBuiltInDisplay: displays.contains { $0.isBuiltIn })
        trueToneOn = visibility.trueTone ? trueTone.isEnabled() : nil
        nightShiftOn = visibility.nightShift ? nightShift.isEnabled() : nil
    }

    func setTrueTone(_ on: Bool) {
        trueTone.setEnabled(on)
        refreshAppearance()    // yazma başarısız olsa bile anahtar gerçek duruma döner
    }

    func setNightShift(_ on: Bool) {
        nightShift.setEnabled(on)
        refreshAppearance()
    }
}
