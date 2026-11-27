import SwiftUI
import AppKit
import WidgetKit

/// Opening Vaanilai (or clicking the widget) shows a window with two tabs:
/// Data (current readings and forecasts) and Customize (pictures and words).
@main struct MyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The window is managed by AppDelegate; this empty scene keeps SwiftUI happy.
        Settings { EmptyView() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        WidgetCenter.shared.reloadAllTimelines()
        showWindow()
    }

    // Clicking the widget (or opening the app) while it's already running shows the window again.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func windowWillClose(_ notification: Notification) {
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func showWindow() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: RootView()))
            w.title = "Vaanilai"
            w.setContentSize(NSSize(width: 980, height: 780))
            w.styleMask.insert([.resizable, .titled, .closable, .miniaturizable])
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            window = w
        }
        NSApp.setActivationPolicy(.regular)   // show a Dock icon while the window is open
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}

/// The window's two tabs.
struct RootView: View {
    // Start on Customize until a location has been chosen.
    @State private var tab = Location.isSet ? "data" : "customize"

    var body: some View {
        TabView(selection: $tab) {
            Tab("Data", systemImage: "chart.line.uptrend.xyaxis", value: "data") { DataView() }
            Tab("Customize", systemImage: "paintbrush", value: "customize") { CustomizeView() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .vaanilaiLocationChanged)) { _ in tab = "data" }
        .frame(minWidth: 820, minHeight: 560)
    }
}
