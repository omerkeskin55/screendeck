import SwiftUI
import DisplayKit

struct MenuView: View {
    @ObservedObject var model: AppModel
    @State private var newPresetName = ""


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
        }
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
            if display.isBuiltIn && model.visibility.trueTone {
                Toggle("True Tone", isOn: Binding(get: { model.trueToneOn ?? false },
                                                  set: { model.setTrueTone($0) }))
            }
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
