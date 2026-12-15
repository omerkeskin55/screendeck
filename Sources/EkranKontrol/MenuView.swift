import SwiftUI
import DisplayKit

struct MenuView: View {
    @ObservedObject var model: AppModel
    @State private var newPresetName = ""
    @State private var schedulePreset = ""
    @State private var scheduleTime = Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: Date()) ?? Date()


    var body: some View {
        _ = model.revision   // değerler değişince yenile
        return VStack(alignment: .leading, spacing: 14) {
            if model.displays.isEmpty { Text("Ekranlar aranıyor…").foregroundStyle(.secondary) }
            ForEach(model.displays, id: \.identity) { display in
                DisplaySection(model: model, display: display)
            }
            if !model.accessibilityGranted {
                Button("Tuşlar için Erişilebilirlik izni ver") { model.requestAccessibility() }
                Text("İzin olmadan klavye tuşları çalışmaz, sürgüler çalışır.").font(.caption2).foregroundStyle(.secondary)
            }
            if model.visibility.nightShift {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Gece görünümü").font(.headline)
                    Toggle("Night Shift", isOn: Binding(get: { model.nightShiftOn ?? false },
                                                        set: { model.setNightShift($0) }))
                }
            }
            Divider()
            presetsSection
            Divider()
            windowsSection
            Divider()
            careSection
            Divider()
            Toggle("Girişte aç", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            Toggle("Klavye tuşlarını kullan", isOn: Binding(get: { model.keysEnabled }, set: { model.setKeysEnabled($0) }))
            Button("Çık") { NSApplication.shared.terminate(nil) }
        }
        .padding(14)
        .frame(width: 300)
        .onAppear { model.refreshAppearance() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.refreshAppearance()
        }
    }

    private var windowsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pencere düzeni").font(.headline)
            Toggle("Kısayollarla yerleştir (⌃⌥)", isOn: Binding(get: { model.windowKeysOn }, set: { model.setWindowKeys($0) }))
            if model.windowKeysOn {
                DisclosureGroup("Kısayollar") {
                    VStack(spacing: 3) {
                        ForEach(WindowShortcut.all) { shortcut in
                            HStack {
                                Text(shortcut.title).font(.caption)
                                Spacer()
                                Text(shortcut.label).font(.caption.monospaced())
                                    .foregroundStyle(model.shortcutConflicts.contains(shortcut.label) ? Color.orange : Color.secondary)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                if !model.shortcutConflicts.isEmpty {
                    Text("Çakışan kısayol (başka bir uygulama almış): \(model.shortcutConflicts.joined(separator: " "))")
                        .font(.caption2).foregroundStyle(.orange)
                }
            }
            Toggle("Kenara sürükleyince yapıştır", isOn: Binding(get: { model.edgeSnapOn }, set: { model.setEdgeSnap($0) }))
            if model.edgeSnapOn {
                Text("Sol/sağ kenar yarım, üst kenar tam ekran, köşeler çeyrek.").font(.caption2).foregroundStyle(.secondary)
            }
            Toggle("⌘ + sürükleyince bölgeleri göster", isOn: Binding(get: { model.dragZonesOn }, set: { model.setDragZones($0) }))
            if model.dragZonesOn {
                Picker("Bölge düzeni", selection: Binding(get: { model.zoneLayout }, set: { model.setZoneLayout($0) })) {
                    ForEach(ZoneLayout.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                Text("Pencereyi başlık çubuğundan tutup sürüklerken ⌘'ye bas, bırakınca bölgeye oturur.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if !model.accessibilityGranted {
                Text("Pencere taşımak için Erişilebilirlik izni gerekir.").font(.caption2).foregroundStyle(.orange)
            }
        }
    }

    private var careSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Otomasyon ve bakım").font(.headline)
            Toggle("Harici ekranı MacBook'a senkronla", isOn: Binding(get: { model.syncEnabled }, set: { model.setSync($0) }))
            if model.syncEnabled {
                Text("Fark: \(model.syncOffset >= 0 ? "+" : "")\(model.syncOffset) puan. macOS'ta Otomatik parlaklık açıksa ışığı da izler; Dell'i elle ayarlayınca fark öğrenilir.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Toggle("20-20-20 göz molası hatırlat", isOn: Binding(get: { model.eyeReminderOn }, set: { model.setEyeReminder($0) }))
            Toggle("Boştayken harici ekranı kıs (5 dk)", isOn: Binding(get: { model.idleDimOn }, set: { model.setIdleDim($0) }))
            HStack {
                Button("Beni kurtar") { model.rescue() }
                Text("⌃⌥⌘0").font(.caption).foregroundStyle(.secondary)
            }
            Text("Ekranlar çok karardıysa parlaklığı %70'e getirir, kısmayı sıfırlar.").font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Ön ayarlar").font(.headline)
            ForEach(model.presets, id: \.name) { preset in
                HStack {
                    Button(preset.name) { model.apply(preset) }
                    Spacer()
                    Button { model.deletePreset(named: preset.name) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .help("Sil")
                }
            }
            HStack {
                TextField("Ön ayar adı", text: $newPresetName)
                Button("Kaydet") {
                    model.savePresetFromCurrent(named: newPresetName)
                    newPresetName = ""
                }.disabled(newPresetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text("Mevcut değerleri ön ayar olarak kaydet").font(.caption).foregroundStyle(.secondary)
            if !model.presets.isEmpty { scheduleSection }
        }
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Zamanlı ön ayar").font(.subheadline).padding(.top, 4)
            ForEach(model.schedules, id: \.self) { s in
                HStack {
                    Text(String(format: "%02d:%02d → %@", s.hour, s.minute, s.presetName)).font(.caption).monospacedDigit()
                    Spacer()
                    Button { model.removeSchedule(s) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .help("Sil")
                }
            }
            HStack {
                Picker("", selection: Binding(get: { currentSchedulePreset }, set: { schedulePreset = $0 })) {
                    ForEach(model.presets, id: \.name) { Text($0.name).tag($0.name) }
                }.labelsHidden()
                DatePicker("", selection: $scheduleTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.field).labelsHidden()
                Button("Ekle") {
                    let c = Calendar.current.dateComponents([.hour, .minute], from: scheduleTime)
                    model.addSchedule(presetName: currentSchedulePreset, hour: c.hour ?? 0, minute: c.minute ?? 0)
                }
            }
            Text("Her gün bu saatte uygulanır. Uyku sırasında kaçan saat uyanınca uygulanır.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var currentSchedulePreset: String {
        model.presets.contains { $0.name == schedulePreset } ? schedulePreset : (model.presets.first?.name ?? "")
    }
}

private struct DisplaySection: View {
    @ObservedObject var model: AppModel
    let display: DisplayController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(display.name).font(.headline)
            if display.status == .unresponsive {
                HStack {
                    Text("Bu ekran DDC'ye cevap vermiyor").font(.caption).foregroundStyle(.orange)
                    Spacer()
                    Button("Tekrar dene") { model.retry(display) }.controlSize(.small)
                }
            }
            ForEach(rows, id: \.self) { control in
                row(control)
            }
            if let input = display.inputSource, display.status == .ok {
                inputPicker(current: input)
            }
            if display.isBuiltIn && model.visibility.trueTone {
                Toggle("True Tone", isOn: Binding(get: { model.trueToneOn ?? false },
                                                  set: { model.setTrueTone($0) }))
            }
        }
    }

    private func inputPicker(current: Int) -> some View {
        let codes = InputSource.allCases.map(\.rawValue) + (InputSource(rawValue: current) == nil ? [current] : [])
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Giriş").font(.caption)
                Spacer()
                Picker("", selection: Binding(get: { current }, set: { model.setInputSource($0, on: display) })) {
                    ForEach(codes, id: \.self) { Text(InputSource.title(forCode: $0)).tag($0) }
                }.labelsHidden().fixedSize()
            }
            Text("Sinyal olmayan girişi seçersen ekran bu Mac'ten kopar; ekranın kendi düğmesiyle geri dön.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    /// Dahili ekranda yalnızca desteklenen sürgüler, harici ekranda hepsi (desteklenmeyen gri) görünür.
    private var rows: [Control] {
        Control.allCases.filter { display.isBuiltIn ? display.supported.contains($0) : true }
    }

    private func row(_ control: Control) -> some View {
        let supported = display.supported.contains(control)
        let enabled = supported && display.status == .ok
        let value = display.values[control]
        let max = value?.max ?? (control == .softDim ? 80 : 100)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title(control)).font(.caption)
                Spacer()
                if let value { Text("\(value.current)").font(.caption).monospacedDigit().foregroundStyle(.secondary) }
            }
            Slider(value: Binding(get: { Double(value?.current ?? 0) },
                                  set: { model.userSet(control, Int($0.rounded()), on: display) }),
                   in: 0...Double(max))
                .disabled(!enabled)
            if !supported {
                Text("Bu ekranda desteklenmiyor").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private func title(_ c: Control) -> String {
        switch c {
        case .brightness: return "Parlaklık"
        case .contrast: return "Kontrast"
        case .volume: return "Ses"
        case .softDim: return "Ekstra kısma"
        }
    }
}
