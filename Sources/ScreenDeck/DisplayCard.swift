import SwiftUI
import DisplayKit

/// Tek bir ekranın kartı: başlık, kaydırıcılar, giriş seçici ve (dahili ekranda) True Tone.
struct DisplayCard: View {
    @ObservedObject var model: AppModel
    let display: DisplayController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CardHeader(symbol: display.isBuiltIn ? "laptopcomputer" : "display", title: display.name)
                Spacer()
                if display.status == .unresponsive {
                    Button("Tekrar dene") { model.retry(display) }
                        .controlSize(.small)
                        .buttonStyle(.bordered)
                }
            }
            if display.status == .unresponsive {
                SmallNote("Bu ekran DDC'ye cevap vermiyor.", warning: true)
            }
            ForEach(rows, id: \.self) { control in
                sliderRow(control)
            }
            if let input = display.inputSource, display.status == .ok {
                inputRow(current: input)
            }
            if let entry = model.resolutions[display.identity.key], let current = entry.currentID, entry.modes.count > 1 {
                resolutionRow(entry.modes, current: current)
            }
            if display.isBuiltIn && model.visibility.trueTone {
                SwitchRow(title: "True Tone", symbol: "sun.dust",
                          isOn: Binding(get: { model.trueToneOn ?? false }, set: { model.setTrueTone($0) }))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }

    /// Dahili ekranda yalnızca desteklenen sürgüler, harici ekranda hepsi (desteklenmeyen soluk) görünür.
    private var rows: [Control] {
        Control.allCases.filter { display.isBuiltIn ? display.supported.contains($0) : true }
    }

    private func sliderRow(_ control: Control) -> some View {
        let supported = display.supported.contains(control)
        let enabled = supported && display.status == .ok
        let value = display.values[control]
        let upper = value?.max ?? (control == .softDim ? 80 : 100)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Image(systemName: symbol(control, current: value?.current ?? 1))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                    .help(title(control))
                Slider(value: Binding(get: { Double(value?.current ?? 0) },
                                      set: { model.userSet(control, Int($0.rounded()), on: display) }),
                       in: 0...Double(upper))
                    .controlSize(.small)
                    .disabled(!enabled)
                    .accessibilityLabel(title(control))
                Text(value.map { "\($0.current)" } ?? "–")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .trailing)
            }
            if !supported {
                SmallNote("\(title(control)): bu ekranda desteklenmiyor")
                    .padding(.leading, 28)
            }
        }
        .opacity(supported ? 1 : 0.5)
    }

    private func inputRow(current: Int) -> some View {
        let codes = InputSource.allCases.map(\.rawValue) + (InputSource(rawValue: current) == nil ? [current] : [])
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "cable.connector")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                Text("Giriş").font(.callout)
                Spacer()
                Picker("Giriş", selection: Binding(get: { current }, set: { model.setInputSource($0, on: display) })) {
                    ForEach(codes, id: \.self) { Text(InputSource.title(forCode: $0)).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            SmallNote("Sinyal olmayan girişi seçersen ekran bu Mac'ten kopar; ekranın kendi düğmesiyle geri dön.")
                .padding(.leading, 28)
        }
    }

    private func resolutionRow(_ modes: [ResolutionMode], current: Int32) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "aspectratio")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text("Çözünürlük").font(.callout)
            Spacer()
            Picker("Çözünürlük", selection: Binding(get: { current }, set: { model.setResolution($0, on: display) })) {
                ForEach(modes) { mode in
                    Text("\(mode.width) × \(mode.height)" + (mode.isHiDPI ? "" : " (düşük DPI)")).tag(mode.id)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private func symbol(_ c: Control, current: Int) -> String {
        switch c {
        case .brightness: return "sun.max"
        case .contrast: return "circle.lefthalf.filled"
        case .volume: return current == 0 ? "speaker.slash" : "speaker.wave.2"
        case .softDim: return "moon"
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
