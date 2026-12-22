import SwiftUI

@main
struct CarRemoteApp: App {
    @StateObject private var client = CarClient()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(client)
                .preferredColorScheme(.dark)
        }
    }
}
