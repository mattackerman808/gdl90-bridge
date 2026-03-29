import SwiftUI

@main
struct GDL90BridgeApp: App {
    @StateObject private var bridge = BridgeService()

    var body: some Scene {
        WindowGroup {
            ContentView(bridge: bridge)
        }
    }
}
