import SwiftUI
import AppKit

@main
struct PomodoroAnaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarPanel(controller: appDelegate.controller)
                .environmentObject(appDelegate.controller.timer)
        } label: {
            MenuBarLabel(timer: appDelegate.controller.timer)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    @ObservedObject var timer: PomodoroTimer
    var body: some View {
        HStack(spacing: 5) {
            Text("🐘")
            Text(timer.menuBarTime).monospacedDigit()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = AppController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        controller.timer.requestNotificationPermission()
        controller.showMascotIfNeeded()
    }
}

/// Owns the single floating elephant panel and the settings window.
/// The elephant is one AppKit panel for the whole app run, so it can never be duplicated.
@MainActor
final class AppController: ObservableObject {
    let timer: PomodoroTimer
    @Published private(set) var isMascotVisible: Bool

    private var panel: MascotPanel?
    private var settingsWindow: NSWindow?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private let defaults = UserDefaults.standard
    private static let size = NSSize(width: 246, height: 270)

    init() {
        timer = PomodoroTimer()
        isMascotVisible = UserDefaults.standard.object(forKey: "mascotVisible") as? Bool ?? true
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.keepMascotOnScreen() }
        }
    }

    // MARK: Mascot panel

    func showMascotIfNeeded() {
        if isMascotVisible { showMascot() }
    }

    func showMascot() {
        if panel == nil { panel = makePanel() }
        panel?.orderFrontRegardless()
        setVisible(true)
    }

    func hideMascot() {
        panel?.orderOut(nil)
        setVisible(false)
    }

    func toggleMascot() { isMascotVisible ? hideMascot() : showMascot() }

    private func setVisible(_ visible: Bool) {
        isMascotVisible = visible
        defaults.set(visible, forKey: "mascotVisible")
    }

    private func makePanel() -> MascotPanel {
        let panel = MascotPanel(
            contentRect: NSRect(origin: savedOrigin() ?? defaultOrigin(), size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let host = NSHostingView(rootView: CompanionView(controller: self).environmentObject(timer))
        host.frame = NSRect(origin: .zero, size: Self.size)
        panel.contentView = host
        keepOnScreen(panel)
        return panel
    }

    // MARK: Dragging
    // Dragging is done in screen coordinates from NSEvent.mouseLocation, so it does not
    // depend on isMovableByWindowBackground (which SwiftUI content usually swallows).

    func dragChanged() {
        guard let panel else { return }
        let mouse = NSEvent.mouseLocation
        if dragStartMouse == nil {
            dragStartMouse = mouse
            dragStartOrigin = panel.frame.origin
        }
        guard let startMouse = dragStartMouse, let startOrigin = dragStartOrigin else { return }
        panel.setFrameOrigin(NSPoint(x: startOrigin.x + mouse.x - startMouse.x,
                                     y: startOrigin.y + mouse.y - startMouse.y))
    }

    func dragEnded() {
        dragStartMouse = nil
        dragStartOrigin = nil
        guard let panel else { return }
        keepOnScreen(panel)
        defaults.set(Double(panel.frame.origin.x), forKey: "mascotX")
        defaults.set(Double(panel.frame.origin.y), forKey: "mascotY")
    }

    private func savedOrigin() -> NSPoint? {
        guard defaults.object(forKey: "mascotX") != nil else { return nil }
        return NSPoint(x: defaults.double(forKey: "mascotX"), y: defaults.double(forKey: "mascotY"))
    }

    private func defaultOrigin() -> NSPoint {
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: visible.maxX - Self.size.width - 24, y: visible.minY + 24)
    }

    private func keepMascotOnScreen() {
        if let panel { keepOnScreen(panel) }
    }

    /// If a display was unplugged or rearranged, pull the elephant back onto the nearest screen.
    private func keepOnScreen(_ panel: NSPanel) {
        let frame = panel.frame
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return }
        let center = NSPoint(x: frame.midX, y: frame.midY)
        if screens.contains(where: { $0.visibleFrame.contains(center) }) { return }
        let target = screens.min(by: { distance($0.visibleFrame, center) < distance($1.visibleFrame, center) })!.visibleFrame
        let x = min(max(frame.minX, target.minX), target.maxX - frame.width)
        let y = min(max(frame.minY, target.minY), target.maxY - frame.height)
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func distance(_ rect: NSRect, _ p: NSPoint) -> CGFloat {
        let dx = max(rect.minX - p.x, 0, p.x - rect.maxX)
        let dy = max(rect.minY - p.y, 0, p.y - rect.maxY)
        return dx * dx + dy * dy
    }

    // MARK: Settings & quit

    func openSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 310, height: 300),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Pomodoro ആന Settings"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(
                rootView: SettingsView(onDone: { [weak window] in window?.close() }).environmentObject(timer)
            )
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func quit() { NSApp.terminate(nil) }
}

/// Borderless, transparent panel that floats above other apps without stealing focus.
final class MascotPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
