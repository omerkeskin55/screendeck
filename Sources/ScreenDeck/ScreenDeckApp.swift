import SwiftUI
import DisplayKit

@main
struct ScreenDeckApp: App {
    @StateObject private var model = AppModel()

    @StateObject private var updates = UpdateChecker()

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: model, updates: updates)
        } label: {
            Image(systemName: updates.menuSymbol)
                .accessibilityLabel("ScreenDeck")
        }
        .menuBarExtraStyle(.window)
    }
}
