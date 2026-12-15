import Foundation

/// Ön ayar: ekran anahtarı → `Control.rawValue` → değer.
public struct Preset: Codable, Equatable {
    public var name: String
    public var displays: [String: [String: Int]]
    public init(name: String, displays: [String: [String: Int]]) {
        self.name = name
        self.displays = displays
    }
}

/// Ekran değerlerini, ön ayarları ve bayrakları `state.json` içinde saklar.
public final class SettingsStore {
    private struct State: Codable {
        var values: [String: [String: Int]] = [:]
        var presets: [Preset] = []
        var launchAtLogin = false
        var keysEnabled = true
        var schedules: [PresetSchedule] = []
        var syncEnabled = false
        var syncOffset = 0
        var eyeReminder = false
        var idleDim = false
        var windowKeys = true
        var dragZones = true
        var edgeSnap = true
        var zoneLayout: ZoneLayout = .twoColumns

        init() {}

        /// Eski dosyalarda sonradan eklenen alanlar olmayabilir; eksik alan dosyayı bozuk saydırmamalı.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            values = try c.decodeIfPresent([String: [String: Int]].self, forKey: .values) ?? [:]
            presets = try c.decodeIfPresent([Preset].self, forKey: .presets) ?? []
            launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
            keysEnabled = try c.decodeIfPresent(Bool.self, forKey: .keysEnabled) ?? true
            schedules = try c.decodeIfPresent([PresetSchedule].self, forKey: .schedules) ?? []
            syncEnabled = try c.decodeIfPresent(Bool.self, forKey: .syncEnabled) ?? false
            syncOffset = try c.decodeIfPresent(Int.self, forKey: .syncOffset) ?? 0
            eyeReminder = try c.decodeIfPresent(Bool.self, forKey: .eyeReminder) ?? false
            idleDim = try c.decodeIfPresent(Bool.self, forKey: .idleDim) ?? false
            windowKeys = try c.decodeIfPresent(Bool.self, forKey: .windowKeys) ?? true
            dragZones = try c.decodeIfPresent(Bool.self, forKey: .dragZones) ?? true
            edgeSnap = try c.decodeIfPresent(Bool.self, forKey: .edgeSnap) ?? true
            // Bilinmeyen düzen (ör. daha yeni sürümden) dosyayı bozuk saydırmamalı.
            zoneLayout = (try? c.decodeIfPresent(ZoneLayout.self, forKey: .zoneLayout)).flatMap { $0 } ?? .twoColumns
        }
    }

    private let file: URL
    private let directory: URL
    private let lock = NSLock()
    private var state = State()

    public init(directory: URL) {
        self.directory = directory
        self.file = directory.appendingPathComponent("state.json")
        load()
    }

    /// Varsayılan konum: `~/Library/Application Support/EkranKontrol/`.
    public static func defaultDirectory() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("EkranKontrol", isDirectory: true)
    }

    private func load() {
        guard let data = try? Data(contentsOf: file) else { return }
        if let decoded = try? JSONDecoder().decode(State.self, from: data) {
            state = decoded
        } else {
            // Bozuk dosya sessizce ezilmez: yedeklenir, uygulama boş durumla açılır.
            let stamp = Int(Date().timeIntervalSince1970)
            try? FileManager.default.moveItem(at: file, to: directory.appendingPathComponent("state-\(stamp).json.bak"))
        }
    }

    private func save() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) { try? data.write(to: file, options: .atomic) }
    }

    private func locked<T>(_ body: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return body() }

    public func values(for key: String) -> [Control: Int]? {
        locked {
            guard let raw = state.values[key] else { return nil }
            return Dictionary(uniqueKeysWithValues: raw.compactMap { k, v in Control(rawValue: k).map { ($0, v) } })
        }
    }

    public func saveValues(_ v: [Control: Int], for key: String) {
        locked {
            state.values[key] = Dictionary(uniqueKeysWithValues: v.map { ($0.key.rawValue, $0.value) })
            save()
        }
    }

    public var presets: [Preset] { locked { state.presets } }

    public func savePreset(_ p: Preset) {
        locked {
            if let i = state.presets.firstIndex(where: { $0.name == p.name }) { state.presets[i] = p } else { state.presets.append(p) }
            save()
        }
    }

    public func deletePreset(named name: String) {
        locked {
            state.presets.removeAll { $0.name == name }
            state.schedules.removeAll { $0.presetName == name }
            save()
        }
    }

    public var schedules: [PresetSchedule] { locked { state.schedules } }

    public func addSchedule(_ s: PresetSchedule) {
        locked {
            guard !state.schedules.contains(s) else { return }
            state.schedules.append(s)
            save()
        }
    }

    public func removeSchedule(_ s: PresetSchedule) {
        locked { state.schedules.removeAll { $0 == s }; save() }
    }

    public var launchAtLogin: Bool {
        get { locked { state.launchAtLogin } }
        set { locked { state.launchAtLogin = newValue; save() } }
    }

    public var keysEnabled: Bool {
        get { locked { state.keysEnabled } }
        set { locked { state.keysEnabled = newValue; save() } }
    }

    public var syncEnabled: Bool {
        get { locked { state.syncEnabled } }
        set { locked { state.syncEnabled = newValue; save() } }
    }

    public var syncOffset: Int {
        get { locked { state.syncOffset } }
        set { locked { state.syncOffset = newValue; save() } }
    }

    public var eyeReminder: Bool {
        get { locked { state.eyeReminder } }
        set { locked { state.eyeReminder = newValue; save() } }
    }

    public var idleDim: Bool {
        get { locked { state.idleDim } }
        set { locked { state.idleDim = newValue; save() } }
    }

    public var windowKeys: Bool {
        get { locked { state.windowKeys } }
        set { locked { state.windowKeys = newValue; save() } }
    }

    public var dragZones: Bool {
        get { locked { state.dragZones } }
        set { locked { state.dragZones = newValue; save() } }
    }

    public var zoneLayout: ZoneLayout {
        get { locked { state.zoneLayout } }
        set { locked { state.zoneLayout = newValue; save() } }
    }

    public var edgeSnap: Bool {
        get { locked { state.edgeSnap } }
        set { locked { state.edgeSnap = newValue; save() } }
    }
}
