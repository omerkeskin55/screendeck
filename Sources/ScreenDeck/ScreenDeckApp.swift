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
            if updates.hasUpdate {
                Image(systemName: "arrow.down.circle.fill").accessibilityLabel("ScreenDeck: güncelleme var")
            } else {
                Image(nsImage: MenuBarIcon.image)
            }
        }
        .menuBarExtraStyle(.window)
    }
}
