import SwiftUI

@main
struct LevelerApp: App {
    private let queue = JobQueue.shared

    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("Leveler", id: "main") {
            ContentView()
                .environment(queue)
                .frame(minWidth: 460, minHeight: 360)
                .task { showSettingsIfRequested() }
        }
        .defaultSize(width: 520, height: 440)
        // When the app is launched by opening files, AppKit skips the default window; make sure
        // the window is up whenever something lands in the queue.
        .onChange(of: queue.jobs.count) { _, count in
            if count > 0 { openWindow(id: "main") }
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { openFiles() }
                    .keyboardShortcut("o")
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { openWindow(id: "settings") }
                    .keyboardShortcut(",")
            }
        }

        // A plain window rather than a `Settings` scene: SwiftUI creates Settings windows without
        // the resizable style bit (and puts it back if it is added), and with every section
        // expanded the settings form is taller than most displays. SettingsView fixes the width,
        // sizes the window to its content and lets the height be dragged.
        Window("Leveler Settings", id: "settings") {
            SettingsView()
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
    }

    /// Debug builds only: `Leveler --show-settings` opens the Settings window on launch, which is
    /// how the Mac screenshots are staged.
    private func showSettingsIfRequested() {
        #if DEBUG
        if CommandLine.arguments.contains("--show-settings") { openWindow(id: "settings") }
        #endif
    }

    private func openFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = JobQueue.acceptedTypes
        panel.message = "Choose video or audio files to level."
        if panel.runModal() == .OK {
            queue.add(panel.urls)
        }
    }
    #else
    @State private var showSettingsOnLaunch = false
    @State private var forcedHingePosture: HingePosture?

    var body: some Scene {
        WindowGroup {
            ContentView(showSettingsOnLaunch: showSettingsOnLaunch, forcedHingePosture: forcedHingePosture)
                .environment(queue)
                .task { seedFromLaunchArguments() }
        }
    }

    /// Simulator only: `xcrun simctl launch <udid> fm.beard.Leveler <file paths…>` queues files,
    /// which is how App Store screenshots are produced without tapping through pickers.
    private func seedFromLaunchArguments() {
        #if targetEnvironment(simulator)
        let paths = CommandLine.arguments.dropFirst().filter { $0.hasPrefix("/") }
        let urls = paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
        if !urls.isEmpty { queue.add(urls) }
        if CommandLine.arguments.contains("--show-settings") { showSettingsOnLaunch = true }
        if let i = CommandLine.arguments.firstIndex(of: "--hinge"), i + 1 < CommandLine.arguments.count {
            forcedHingePosture = HingePosture(rawValue: CommandLine.arguments[i + 1])
        }
        #endif
    }
    #endif
}

#if os(macOS)
/// Receives files opened from the Finder, the Dock icon, or `open -a Leveler file`.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        JobQueue.shared.add(urls)
    }

    /// Quit with the last window unless something is still being leveled.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !JobQueue.shared.jobs.contains { $0.isActive }
    }

}
#endif
