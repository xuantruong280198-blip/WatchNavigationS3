import SwiftUI

@main
struct WatchNavigationPhoneApp: App {
    @StateObject private var planner = RoutePlanner()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(planner)
        }
    }
}
