import SwiftData
import SwiftUI

@main
struct ServeAIApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: ServeAnalysis.self)
    }
}
