import SwiftUI
import AppKit
import DisplayKit

/// Açılışta ve günde bir GitHub'daki son sürüme bakar; yenisi varsa indirip doğrular.
/// Kurulum (uygulamayı değiştirip yeniden açmak) kullanıcının tıklamasını bekler.
final class UpdateChecker: ObservableObject {
    enum State: Equatable {
        case idle, checking, current, downloading, failed
        case ready(String, URL)       // indirildi ve doğrulandı
        case manual(String)           // yeni sürüm var ama kendimiz kuramıyoruz
    }

    @Published private(set) var state: State = .idle
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"

    static let releasePage = URL(string: "https://github.com/omerkeskin55/screendeck/releases/latest")!
    private static let api = URL(string: "https://api.github.com/repos/omerkeskin55/screendeck/releases/latest")!
    private let daily = NSBackgroundActivityScheduler(identifier: "com.okeskin.ScreenDeck.update")

    /// Menü çubuğu simgesi: bekleyen güncelleme varsa belli olur.
    var menuSymbol: String {
        switch state {
        case .ready, .manual: return "arrow.down.circle.fill"
        default: return "display"
        }
    }

    init() {
        daily.repeats = true
        daily.interval = 24 * 60 * 60
        daily.tolerance = 6 * 60 * 60
        daily.schedule { [weak self] done in
            DispatchQueue.main.async { self?.check(); done(.finished) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in self?.check() }
    }

    func check() {
        switch state {
        case .checking, .downloading, .ready: return
        default: break
        }
        state = .checking
        var request = URLRequest(url: Self.api, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            let ok = (response as? HTTPURLResponse)?.statusCode == 200
            DispatchQueue.main.async {
                guard let self else { return }
                guard ok, let data, let tag = releaseTag(from: data) else { return self.state = .failed }
                guard isNewerVersion(tag, than: self.version) else { return self.state = .current }
                guard let zip = releaseZip(from: data), self.canReplaceItself else { return self.state = .manual(tag) }
                self.download(zip, tag: tag)
            }
        }.resume()
    }

    /// Salt okunur bir yerden (ör. karantinalı İndirilenler) çalışıyorsa kendini değiştiremez.
    private var canReplaceItself: Bool {
        let app = Bundle.main.bundleURL
        return app.pathExtension == "app" && !app.path.contains("/AppTranslocation/")
            && FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path)
    }

    private func download(_ zip: URL, tag: String) {
        state = .downloading
        let version = version
        URLSession.shared.downloadTask(with: zip) { [weak self] file, _, _ in
            // Geçici dosya bu kapanış bitince silinir; açma ve doğrulama burada yapılır.
            var staged: URL?
            if let file, let dir = try? FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                              appropriateFor: Bundle.main.bundleURL, create: true) {
                staged = stageUpdate(zip: file, into: dir, currentVersion: version)
            }
            DispatchQueue.main.async { self?.state = staged.map { .ready(tag, $0) } ?? .manual(tag) }
        }.resume()
    }

    func installAndRelaunch() {
        guard case .ready(let tag, let staged) = state else { return }
        let app = Bundle.main.bundleURL
        do { try installUpdate(staged, over: app) } catch { return state = .manual(tag) }
        // Bu süreç kapanınca yeni sürümü açar.
        _ = try? Process.run(URL(fileURLWithPath: "/bin/sh"), arguments: [
            "-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; open \"$2\"",
            "sh", String(ProcessInfo.processInfo.processIdentifier), app.path,
        ])
        NSApplication.shared.terminate(nil)
    }
}

struct UpdateRow: View {
    @ObservedObject var updates: UpdateChecker

    var body: some View {
        HStack(spacing: 8) {
            Text("Sürüm \(updates.version)").foregroundStyle(.secondary)
            status
            Spacer()
            action
        }
        .font(.caption)
        .controlSize(.small)
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    @ViewBuilder
    private var status: some View {
        switch updates.state {
        case .idle: EmptyView()
        case .checking: Text("Bakılıyor…").foregroundStyle(.secondary)
        case .downloading: Text("İndiriliyor…").foregroundStyle(.secondary)
        case .current: Text("Güncel").foregroundStyle(.secondary)
        case .failed: Text("Denetlenemedi").foregroundStyle(.orange)
        case .ready(let tag, _), .manual(let tag): Text("Yeni sürüm: \(tag)").foregroundStyle(.tint)
        }
    }

    @ViewBuilder
    private var action: some View {
        switch updates.state {
        case .ready:
            Button("Kur ve yeniden aç") { updates.installAndRelaunch() }
                .buttonStyle(.borderedProminent)
        case .manual:
            Button("İndirme sayfası") { NSWorkspace.shared.open(UpdateChecker.releasePage) }
        default:
            Button("Güncelle") { updates.check() }
                .disabled(updates.state == .checking || updates.state == .downloading)
                .help("Yeni sürüm var mı diye GitHub'a bakar")
        }
    }
}
