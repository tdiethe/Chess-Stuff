import SwiftUI

@main
struct XiangqiPuzzlesApp: App {
    @State private var progress = ProgressStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(progress)
                .tint(Theme.red)
        }
    }
}
