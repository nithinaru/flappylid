import SwiftUI
import AppKit

@main
enum Main {
    @MainActor static func main() {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--shot"), a.count > i + 1 {
            exit(Shot.run(a[i + 1], a.count > i + 2 ? a[i + 2] : "ready") ? 0 : 1)
        }
        FlappyLidApp.main()
    }
}

struct FlappyLidApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var lid = Lid()
    private let clock = Clock()

    var body: some Scene {
        WindowGroup("Flappy Lid") {
            Screen(lid: lid, clock: clock)
                .frame(minWidth: 960, minHeight: 600)
                .onAppear { lid.boot(); goFull(8) }
        }
        .windowStyle(.hiddenTitleBar)
    }

    // macOS ignores fullscreen while the app's still coming to the front, so keep asking until it sticks
    private func goFull(_ tries: Int) {
        guard tries > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + (tries == 8 ? 0.2 : 1)) {
            if let w = NSApp.windows.first(where: { $0.canBecomeMain }) {
                if w.styleMask.contains(.fullScreen) { return }
                w.collectionBehavior.insert(.fullScreenPrimary)
                if NSApp.isActive { w.toggleFullScreen(nil) } else { NSApp.activate(ignoringOtherApps: true) }
            }
            goFull(tries - 1)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}
