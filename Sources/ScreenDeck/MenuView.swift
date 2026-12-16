import SwiftUI
import DisplayKit

struct MenuView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var updates: UpdateChecker
    @State private var tab: MenuTab = .displays

    var body: some View {
        _ = model.revision   // değerler değişince yenile
        return VStack(spacing: 0) {
            header
            TabStrip(selection: $tab).padding(.horizontal, 12).padding(.bottom, 8)
            Divider()
            // Sabit yükseklik: sekme değişince menü penceresinin yeniden boyutlanması gerekmez.
            ScrollView {
                VStack(spacing: 10) { content }.padding(12)
            }
            .id(tab)
            .frame(height: 520)
            Divider()
            UpdateRow(updates: updates)
            footer
        }
        .frame(width: 344)
        .onAppear { model.evaluateAccessibility(); model.refreshAppearance(); model.refreshResolutions() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.refreshAppearance()
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "display.2").font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary)
            Text("ScreenDeck").font(.headline)
            Spacer()
            Button { model.rescue() } label: {
                Image(systemName: "lifepreserver").font(.system(size: 14))
            }
            .buttonStyle(.borderless)
            .help("Beni kurtar (⌃⌥⌘0): parlaklığı %70'e getirir, kısmayı sıfırlar")
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var content: some View {
        if !model.accessibilityGranted { permissionCard }
        switch tab {
        case .displays:
            if model.displays.isEmpty {
                Text("Ekranlar aranıyor…").font(.callout).foregroundStyle(.secondary).padding(.vertical, 8)
            }
            ForEach(model.displays, id: \.identity) { display in
                DisplayCard(model: model, display: display)
            }
            if model.visibility.nightShift { nightShiftCard }
        case .windows: card { windowsContent }
        case .care: card { careContent }
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10, content: content)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard()
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Erişilebilirlik izni gerekli", systemImage: "hand.raised")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
            SmallNote("İzin olmadan klavye tuşları ve pencere düzeni çalışmaz, kaydırıcılar çalışır.")
            Button("İzin ver") { model.requestAccessibility() }.controlSize(.small)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }

    private var nightShiftCard: some View {
        SwitchRow(title: "Night Shift", symbol: "moon.stars",
                  isOn: Binding(get: { model.nightShiftOn ?? false }, set: { model.setNightShift($0) }))
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Toggle("Girişte aç", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            Toggle("Klavye tuşları", isOn: Binding(get: { model.keysEnabled }, set: { model.setKeysEnabled($0) }))
            Spacer()
            Button("Çık") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .font(.caption)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func switchRow(_ title: String, symbol: String, isOn: Binding<Bool>) -> some View {
        SwitchRow(title: title, symbol: symbol, isOn: isOn)
    }

    @ViewBuilder
    private var windowsContent: some View {
        switchRow("Kısayollarla yerleştir (⌃⌥)", symbol: "keyboard",
                  isOn: Binding(get: { model.windowKeysOn }, set: { model.setWindowKeys($0) }))
        if model.windowKeysOn {
            ShortcutList(conflicts: model.shortcutConflicts)
                .padding(.vertical, 4)
            if !model.shortcutConflicts.isEmpty {
                SmallNote("Çakışan kısayol (başka bir uygulama almış): \(model.shortcutConflicts.joined(separator: " "))", warning: true)
            }
        }
        switchRow("Kenara sürükleyince yapıştır", symbol: "arrow.up.left.and.arrow.down.right",
                  isOn: Binding(get: { model.edgeSnapOn }, set: { model.setEdgeSnap($0) }))
        if model.edgeSnapOn {
            SmallNote("Sol/sağ kenar yarım, üst kenar tam ekran, köşeler çeyrek.")
        }
        switchRow("⌘ + sürükleyince bölgeleri göster", symbol: "square.grid.2x2",
                  isOn: Binding(get: { model.dragZonesOn }, set: { model.setDragZones($0) }))
        if model.dragZonesOn {
            ZoneLayoutPicker(selection: Binding(get: { model.zoneLayout }, set: { model.setZoneLayout($0) }))
            SmallNote("Pencereyi başlık çubuğundan tutup sürüklerken ⌘'ye bas, bırakınca bölgeye oturur.")
        }
        if !model.accessibilityGranted {
            SmallNote("Pencere taşımak için Erişilebilirlik izni gerekir.", warning: true)
        }
    }

    @ViewBuilder
    private var careContent: some View {
        switchRow("Harici ekranı MacBook'a senkronla", symbol: "arrow.triangle.2.circlepath",
                  isOn: Binding(get: { model.syncEnabled }, set: { model.setSync($0) }))
        if model.syncEnabled {
            SmallNote("Fark: \(model.syncOffset >= 0 ? "+" : "")\(model.syncOffset) puan. macOS'ta Otomatik parlaklık açıksa ışığı da izler; harici ekranı elle ayarlayınca fark öğrenilir.")
        }
        switchRow("20-20-20 göz molası hatırlat", symbol: "eye",
                  isOn: Binding(get: { model.eyeReminderOn }, set: { model.setEyeReminder($0) }))
        switchRow("Boştayken harici ekranı kıs (5 dk)", symbol: "moon.zzz",
                  isOn: Binding(get: { model.idleDimOn }, set: { model.setIdleDim($0) }))
        HStack(spacing: 8) {
            Button { model.rescue() } label: { Label("Beni kurtar", systemImage: "lifepreserver") }
                .controlSize(.small)
            Text("⌃⌥⌘0").font(.caption.monospaced()).foregroundStyle(.secondary)
        }
        SmallNote("Ekranlar çok karardıysa parlaklığı %70'e getirir, kısmayı sıfırlar.")
    }
}
