import SwiftUI
import DisplayKit

@main
struct EkranKontrolApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("EkranKontrol", systemImage: "display") {
            MenuView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
