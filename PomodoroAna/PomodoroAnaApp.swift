import SwiftUI
import AppKit

@main
struct PomodoroAnaApp: App {
    @StateObject private var timer = PomodoroTimer()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup("Pomodoro ആന", id: "companion") {
            CompanionView()
                .environmentObject(timer)
                .background(WindowConfigurator())
                .onAppear {
                    NSApp.setActivationPolicy(.accessory)
                    NSWindow.allowsAutomaticWindowTabbing = false
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 254, height: 278)

        MenuBarExtra {
            MenuBarPanel()
                .environmentObject(timer)
        } label: {
            HStack(spacing: 5) {
                Text("🐘")
                Text(timer.menuBarTime)
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.level = .floating
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.remove(.titled)
            window.isMovable = true
            // The mascot itself is the drag handle: the transparent window follows it
            // anywhere on the desktop, without a title bar or opaque panel.
            window.isMovableByWindowBackground = true
            window.setFrameAutosaveName("PomodoroAnaMascotPosition")
        }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
