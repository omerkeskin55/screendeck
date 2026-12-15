import SwiftUI
import DisplayKit

@main
struct EkranKontrolApp: App {
    var body: some Scene {
        MenuBarExtra("EkranKontrol", systemImage: "display") {
            Button("Çık") { NSApplication.shared.terminate(nil) }
        }
    }
}
