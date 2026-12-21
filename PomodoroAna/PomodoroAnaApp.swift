import SwiftUI
import AppKit
import Carbon.HIToolbox

@main
struct PomodoroAnaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarPanel(controller: appDelegate.controller)
                .environmentObject(appDelegate.controller.timer)
        } label: {
            MenuBarLabel(timer: appDelegate.controller.timer, controller: appDelegate.controller)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    @ObservedObject var timer: PomodoroTimer
    @ObservedObject var controller: AppController
    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.image)
            if controller.showTimeInMenuBar {
                Text(timer.menuBarTime).monospacedDigit()
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = AppController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        controller.timer.requestNotificationPermission()
        controller.showMascot()
        controller.startUpdateChecks()
        let modifiers = controlKey | optionKey
        HotKeys.shared.register(keyCode: kVK_ANSI_P, modifiers: modifiers, id: 1) { [weak controller] in
            Task { @MainActor in controller?.timer.startPause() }
        }
        HotKeys.shared.register(keyCode: kVK_ANSI_E, modifiers: modifiers, id: 2) { [weak controller] in
            Task { @MainActor in controller?.toggleMascot() }
        }
    }

    /// Opening the app again (from Finder, Spotlight or Launchpad) always brings the elephant back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller.showMascot()
        return false
    }
}

/// Owns the single floating elephant panel and the settings window.
/// The elephant is one AppKit panel for the whole app run, so it can never be duplicated.
@MainActor
final class AppController: ObservableObject {
    let timer: PomodoroTimer
    @Published private(set) var isMascotVisible = false
    @Published var mascotScale: Double {
        didSet {
            defaults.set(mascotScale, forKey: "mascotScale")
            resizePanel()
        }
    }
    @Published var showTimeInMenuBar: Bool {
        didSet { defaults.set(showTimeInMenuBar, forKey: "showTimeInMenuBar") }
    }
    struct SizeChoice: Hashable { let name: String; let scale: Double }
    static let sizeChoices = [SizeChoice(name: "Small", scale: 0.55), SizeChoice(name: "Medium", scale: 0.75), SizeChoice(name: "Large", scale: 1.0)]

    private var panel: MascotPanel?
    private var settingsWindow: NSWindow?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private var isDragging = false { didSet { updateWalking() } }
    /// True while the elephant is dragged or running, so its feet take steps.
    @Published private(set) var isWalking = false

    @Published var alwaysOnTop: Bool {
        didSet {
            defaults.set(alwaysOnTop, forKey: "alwaysOnTop")
            panel?.level = alwaysOnTop ? .floating : .normal
        }
    }
    @Published var pauseOnSleep: Bool {
        didSet { defaults.set(pauseOnSleep, forKey: "pauseOnSleep") }
    }
    @Published var checksForUpdates: Bool {
        didSet {
            defaults.set(checksForUpdates, forKey: "checksForUpdates")
            if checksForUpdates { checkForUpdates() } else { availableUpdate = nil }
        }
    }
    struct Update: Equatable { let version: String; let url: URL }
    @Published private(set) var availableUpdate: Update?
    private var updateTimer: Timer?
    static let releasesAPI = URL(string: "https://api.github.com/repos/jishnu-suresh/pomodoro-aana/releases/latest")!
    private static let clickSlop: CGFloat = 4

    @Published var runsWhenTimeIsUp: Bool {
        didSet { defaults.set(runsWhenTimeIsUp, forKey: "runsWhenTimeIsUp") }
    }
    /// While running across the screen: which running frame to show, and which way it faces.
    @Published private(set) var isDashing = false
    @Published private(set) var runFrame = 0
    @Published private(set) var runFacingLeft = false
    private var runTimer: Timer? { didSet { updateWalking() } }
    var isRunningAcross: Bool { runTimer != nil }
    private let defaults = UserDefaults.standard
    static let baseSize = NSSize(width: 246, height: 270)
    private var panelSize: NSSize {
        NSSize(width: Self.baseSize.width * mascotScale, height: Self.baseSize.height * mascotScale)
    }

    init() {
        timer = PomodoroTimer()
        mascotScale = UserDefaults.standard.object(forKey: "mascotScale") as? Double ?? 0.75
        showTimeInMenuBar = UserDefaults.standard.object(forKey: "showTimeInMenuBar") as? Bool ?? true
        runsWhenTimeIsUp = UserDefaults.standard.object(forKey: "runsWhenTimeIsUp") as? Bool ?? true
        alwaysOnTop = UserDefaults.standard.object(forKey: "alwaysOnTop") as? Bool ?? true
        pauseOnSleep = UserDefaults.standard.object(forKey: "pauseOnSleep") as? Bool ?? true
        checksForUpdates = UserDefaults.standard.object(forKey: "checksForUpdates") as? Bool ?? true
        observeSleepAndLock()
        timer.onSessionFinished = { [weak self] in
            guard let self, self.runsWhenTimeIsUp else { return }
            self.runAcrossScreen()
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.keepMascotOnScreen() }
        }
    }

    // MARK: Mascot panel

    func showMascot() {
        if panel == nil { panel = makePanel() }
        panel?.orderFrontRegardless()
        isMascotVisible = true
    }

    /// Hiding lasts until the elephant is shown from the menu bar or the app is opened again.
    func hideMascot() {
        panel?.orderOut(nil)
        isMascotVisible = false
    }

    func toggleMascot() { isMascotVisible ? hideMascot() : showMascot() }

    /// Resize around the elephant's feet so it stays where it was put.
    private func resizePanel() {
        guard let panel else { return }
        let old = panel.frame
        let size = panelSize
        panel.setFrame(NSRect(x: old.midX - size.width / 2, y: old.minY, width: size.width, height: size.height), display: true)
        keepOnScreen(panel)
    }

    private func makePanel() -> MascotPanel {
        let panel = MascotPanel(
            contentRect: NSRect(origin: savedOrigin() ?? defaultOrigin(), size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = alwaysOnTop ? .floating : .normal
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let host = ClickThroughHostingView(rootView: ScaledCompanion(controller: self).environmentObject(timer))
        host.autoresizingMask = [.width, .height]
        host.frame = NSRect(origin: .zero, size: panelSize)
        panel.contentView = host
        keepOnScreen(panel)
        return panel
    }

    // MARK: Dragging
    // Dragging is done in screen coordinates from NSEvent.mouseLocation, so it does not
    // depend on isMovableByWindowBackground (which SwiftUI content usually swallows).

    func pointerMoved() {
        guard let panel, !isRunningAcross else { return }
        let mouse = NSEvent.mouseLocation
        if dragStartMouse == nil {
            dragStartMouse = mouse
            dragStartOrigin = panel.frame.origin
            isDragging = false
        }
        guard let startMouse = dragStartMouse, let startOrigin = dragStartOrigin else { return }
        let dx = mouse.x - startMouse.x, dy = mouse.y - startMouse.y
        if !isDragging && hypot(dx, dy) < Self.clickSlop { return }
        isDragging = true
        panel.setFrameOrigin(NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy))
    }

    func pointerReleased() {
        let wasDrag = isDragging
        dragStartMouse = nil
        dragStartOrigin = nil
        isDragging = false
        guard !isRunningAcross else { return }
        guard wasDrag else {
            timer.startPause()
            return
        }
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
        return NSPoint(x: visible.maxX - panelSize.width - 24, y: visible.minY + 24)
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

    private func updateWalking() {
        let walking = isDragging || runTimer != nil
        if walking != isWalking { isWalking = walking }
    }

    // MARK: Sleep & lock

    /// Optionally pause the timer when the Mac sleeps, the screens sleep or the screen locks,
    /// so a session doesn't silently finish while you're away. It stays paused afterwards.
    private func observeSleepAndLock() {
        let pauseIfNeeded: (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in
                guard let self, self.pauseOnSleep else { return }
                self.timer.pause()
            }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main, using: pauseIfNeeded)
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main, using: pauseIfNeeded)
    }

    // MARK: Updates

    /// Asks GitHub for the latest release, at launch and once a day. Only the release
    /// version is fetched; nothing about you or your Mac is sent.
    func startUpdateChecks() {
        checkForUpdates()
        updateTimer?.invalidate()
        updateTimer = Timer.scheduledTimer(withTimeInterval: 24 * 60 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkForUpdates() }
        }
    }

    func checkForUpdates() {
        guard checksForUpdates else { return }
        Task {
            var request = URLRequest(url: Self.releasesAPI)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String,
                  let page = (json["html_url"] as? String).flatMap(URL.init(string:)) else { return }
            let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
            availableUpdate = Self.isVersion(tag, newerThan: current) ? Update(version: tag, url: page) : nil
        }
    }

    static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        func parts(_ v: String) -> [Int] {
            v.trimmingCharacters(in: CharacterSet(charactersIn: "vV")).split(separator: ".").map { Int($0) ?? 0 }
        }
        let a = parts(candidate), b = parts(current)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    // MARK: Victory run

    /// When time is up, the elephant dashes to the far side of its screen and back home.
    func runAcrossScreen() {
        guard let panel, isMascotVisible, runTimer == nil else { return }
        let visible = (panel.screen ?? NSScreen.main)?.visibleFrame ?? panel.frame
        let home = panel.frame.origin
        let width = panel.frame.width
        let goRight = panel.frame.midX < visible.midX
        let far = goRight ? visible.maxX - width : visible.minX
        let distance = abs(far - home.x)
        guard distance > 40 else { return }
        let speed: CGFloat = 650                   // points per second
        let legDuration = Double(distance / speed)
        let start = Date()
        let ticker = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let panel = self.panel else { return }
                let t = Date().timeIntervalSince(start)
                if t >= legDuration * 2 {
                    panel.setFrameOrigin(home)
                    self.finishRun()
                    return
                }
                let outbound = t < legDuration
                let p = outbound ? t / legDuration : (t - legDuration) / legDuration
                let eased = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
                let from = outbound ? home.x : far, to = outbound ? far : home.x
                let x = from + (to - from) * CGFloat(eased)
                // The running frames bounce on their own; add just a small hop per stride.
                let hop = abs(sin(t * .pi / 0.28)) * 3
                panel.setFrameOrigin(NSPoint(x: x, y: home.y + hop))
                let frame = Int(t / 0.07) % RunningElephantPixels.frames.count
                if frame != self.runFrame { self.runFrame = frame }
                let facingLeft = to < from
                if facingLeft != self.runFacingLeft { self.runFacingLeft = facingLeft }
            }
        }
        runFrame = 0
        runFacingLeft = !goRight
        isDashing = true
        runTimer = ticker
        RunLoop.main.add(ticker, forMode: .common)
    }

    private func finishRun() {
        runTimer?.invalidate()
        runTimer = nil
        isDashing = false
        runFrame = 0
    }

    // MARK: Settings & quit

    func openSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 360, height: 740),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Pomodoro ആന Settings"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(
                rootView: SettingsView(controller: self, onDone: { [weak window] in window?.close() }).environmentObject(timer)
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

/// Draws the elephant at its full design size, then scales it to the chosen size.
struct ScaledCompanion: View {
    @ObservedObject var controller: AppController
    var body: some View {
        let scale = controller.mascotScale
        CompanionView(controller: controller)
            .frame(width: AppController.baseSize.width, height: AppController.baseSize.height)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: AppController.baseSize.width * scale, height: AppController.baseSize.height * scale, alignment: .topLeading)
    }
}

/// Lets the first click on the elephant act immediately, even while another app is active.
final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
