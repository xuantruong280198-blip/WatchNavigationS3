import SwiftUI

@main
struct WatchNavigationWatchApp: App {
    @StateObject private var navigation = WatchNavigationModel()
    var body: some Scene {
        WindowGroup {
            WatchMapView()
                .environmentObject(navigation)
        }
    }
}
