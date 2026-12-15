import SwiftUI
import DisplayKit

@main
struct ScreenDeckApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("ScreenDeck", systemImage: "display") {
            MenuView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
