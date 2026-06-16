import SwiftUI

@main
struct CleanMyMacCloneApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 1000, idealWidth: 1280, maxWidth: .infinity,
                       minHeight: 640, idealHeight: 820, maxHeight: .infinity)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        // .contentSize (not .contentMinSize) so the window opens at a fixed
        // ideal/default size instead of growing to fit tall content — that
        // hands the inner ScrollView a bounded height so scan results scroll.
        // Lower min height (640) fits small laptop screens.
        .windowResizability(.contentSize)
        .defaultSize(width: 1280, height: 820)
    }
}
