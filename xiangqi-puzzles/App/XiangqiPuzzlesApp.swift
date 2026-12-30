import SwiftUI

@main
struct XiangqiPuzzlesApp: App {
    @State private var progress = ProgressStore()
    @AppStorage("appearance") private var appearance = Appearance.system

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(progress)
                .tint(Theme.textRed)
                .preferredColorScheme(appearance.colorScheme)
        }
    }
}
