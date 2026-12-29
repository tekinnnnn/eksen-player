import SwiftUI

@main
struct EksenApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let radio = Radio()
    private var menuBar: MenuBar?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = MenuBar(radio: radio, spotify: Spotify())
        Task {
            while true {
                await radio.refresh()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }
}
