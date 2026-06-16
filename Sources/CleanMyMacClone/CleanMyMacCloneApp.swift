import SwiftUI

@main
struct CleanMyMacCloneApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 1080, idealWidth: 1280, maxWidth: .infinity,
                       minHeight: 680, idealHeight: 820, maxHeight: .infinity)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 1280, height: 820)
    }
}
