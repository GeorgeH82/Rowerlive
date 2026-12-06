import SwiftUI

@main
struct RowerLiveApp: App {
    @State private var connection = RowerConnection()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(connection)
                .preferredColorScheme(.dark)
        }
    }
}
