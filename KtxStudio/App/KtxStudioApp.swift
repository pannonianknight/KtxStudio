import SwiftUI

@main
struct KtxStudioApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 560, height: 660)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
