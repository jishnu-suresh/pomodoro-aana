import SwiftUI
import ServiceManagement
import AppKit

enum Ink {
    static let navy = Color(red: 0.055, green: 0.075, blue: 0.16)
    static let grey = Color(red: 0.63, green: 0.67, blue: 0.84)
    static let light = Color(red: 0.82, green: 0.85, blue: 0.98)
    static let shade = Color(red: 0.47, green: 0.50, blue: 0.69)
    static let pink = Color(red: 1.0, green: 0.63, blue: 0.63)
    static let earShadow = Color(red: 0.91, green: 0.46, blue: 0.51)
    static let cheek = Color(red: 1.0, green: 0.55, blue: 0.63)
    static let cream = Color(red: 1.0, green: 0.91, blue: 0.82)
    static let green = Color(red: 0.38, green: 0.91, blue: 0.22)

    static func tint(for phase: PomodoroTimer.Phase) -> Color {
        switch phase {
        case .focus: return green
        case .shortBreak: return .blue
        case .longBreak: return .purple
        }
    }
}

/// Which face the elephant shows. Derived from the timer so the floating elephant
/// and the menu bar always agree.
enum ElephantMood {
    case focus, paused, shortBreak, longBreak, celebrating

    @MainActor init(timer: PomodoroTimer) {
        if timer.isComplete && timer.phase != .focus { self = .celebrating }
        else if timer.phase == .longBreak { self = .longBreak }
        else if timer.phase == .shortBreak { self = .shortBreak }
        else if timer.isRunning { self = .focus }
        else { self = .paused }
    }
}

struct CompanionView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @ObservedObject var controller: AppController

    var body: some View {
        VStack(spacing: 0) {
            ElephantSprite(walking: controller.isWalking, sprayStart: controller.sprayStart)
                .frame(width: 238, height: 240)
                // macOS sends clicks on fully transparent pixels to the app behind,
                // so an invisible (1% opacity) oval behind the elephant catches clicks
                // in the gaps between its ears, trunk and feet.
                .background(Ellipse().fill(Color.white.opacity(0.01)).padding(.horizontal, 6).padding(.vertical, 18))
                .contentShape(Ellipse())
                // One gesture for both: a press that barely moves is a click (start/pause),
                // anything more is a drag. Two separate gestures used to fight each other.
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .global)
                        .onChanged { _ in controller.pointerMoved() }
                        .onEnded { _ in controller.pointerReleased() }
                )
                .help("Click to start or pause. Drag to move. Right-click for more.")
                .contextMenu {
                    Button(timer.isRunning ? "Pause" : (timer.remaining < timer.duration ? "Resume" : "Start")) { timer.startPause() }
                    Button("Reset") { timer.reset() }
                    Button("Skip session") { timer.skip() }
                    Divider()
                    Menu("Size") {
                        ForEach(AppController.sizeChoices, id: \.name) { choice in
                            Button((controller.mascotScale == choice.scale ? "✓ " : "") + choice.name) {
                                controller.mascotScale = choice.scale
                            }
                        }
                    }
                    Button("Settings…") { controller.openSettings() }
                    Button("Hide elephant (reopen the app to show it again)") { controller.hideMascot() }
                    Divider()
                    Button("Quit Pomodoro ആന") { controller.quit() }
                }
            Text(caption)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .tracking(1.1)
                .foregroundStyle(.white)
                .shadow(color: Ink.navy.opacity(0.8), radius: 1)
                .padding(.top, 2)
        }
        .padding(4)
        .frame(width: 246, height: 270)
        .background(Color.clear)
    }

    private var caption: String {
        if controller.sprayStart != nil { return "TIME'S UP!" }
        switch ElephantMood(timer: timer) {
        case .focus: return "YOU'VE GOT THIS!"
        case .paused: return timer.goalReached ? "DAILY GOAL DONE! ♥" : "CLICK ME TO FOCUS"
        case .shortBreak: return "SHORT BREAK"
        case .longBreak: return "LONG BREAK"
        case .celebrating: return "SESSION COMPLETE!"
        }
    }
}

/// Pixel-art elephant drawn from fixed grids, with a progress ring in its belly.
struct ElephantSprite: View {
    @EnvironmentObject private var timer: PomodoroTimer
    /// True while being dragged or running across the screen: the feet take steps.
    var walking: Bool = false
    /// When set, the elephant is spraying water (started at this time).
    var sprayStart: Date? = nil
    @State private var blink = false
    @State private var bob = false
    @State private var step = false
    @State private var earFlap = false
    @State private var trunkAngle: Double = 0

    private static let gridW: CGFloat = 48, gridH: CGFloat = 46
    /// Layout box: a little extra room above and beside the elephant for the water spray.
    private static let layoutW: CGFloat = 52, layoutH: CGFloat = 50
    private static let belly = CGPoint(x: 24, y: 34)
    private static let bellyRadius: CGFloat = 8
    private static let eyes: [CGFloat] = [18, 30]
    private static let eyeRow: CGFloat = 15

    var body: some View {
        let mood = ElephantMood(timer: timer)
        GeometryReader { geo in
            let cell = min(geo.size.width / Self.layoutW, geo.size.height / Self.layoutH)
            let origin = CGPoint(x: (geo.size.width - cell * Self.gridW) / 2,
                                 y: geo.size.height - cell * (Self.gridH + 1))
            ZStack(alignment: .topLeading) {
                // Redraws every frame only while spraying; otherwise only when state changes.
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: sprayStart == nil)) { timeline in
                    Canvas { context, _ in
                        let spraying = sprayStart != nil
                        drawLayers(in: context, origin: origin, cell: cell, spraying: spraying)
                        drawEyes(mood: spraying ? .celebrating : mood, in: &context, origin: origin, cell: cell)
                        drawBelly(mood: spraying ? .celebrating : mood, in: &context, origin: origin, cell: cell)
                        drawGrid(ElephantPixels.arms, in: &context, origin: origin, cell: cell)
                        if let sprayStart {
                            drawSpray(at: timeline.date.timeIntervalSince(sprayStart), in: &context, origin: origin, cell: cell)
                        }
                    }
                }
                // Timer text sits in the belly ring.
                VStack(spacing: 0) {
                    if mood == .celebrating {
                        Text("★").font(.system(size: 18, weight: .black)).foregroundStyle(.yellow)
                    }
                    Text(timer.formattedTime)
                        .font(.system(size: mood == .celebrating ? 12 : 17, weight: .black, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                .frame(width: cell * Self.bellyRadius * 2, height: cell * Self.bellyRadius * 2)
                .position(x: origin.x + Self.belly.x * cell, y: origin.y + (Self.belly.y + 0.6) * cell)

                decoration(mood: mood)
                    .position(x: origin.x + 8 * cell, y: origin.y + 4 * cell)
            }
        }
        .offset(y: bob ? -1.5 : 1.5)
        .onAppear {
            withAnimation(.easeInOut(duration: mood == .longBreak ? 2.4 : 1.3).repeatForever(autoreverses: true)) { bob = true }
        }
        .task {
            // Blink every few seconds; cancelled automatically if the view goes away.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_800_000_000)
                blink = true
                try? await Task.sleep(nanoseconds: 160_000_000)
                blink = false
            }
        }
        .task {
            // Every so often, flap the ears or wiggle the trunk (unless asleep).
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 5_000_000_000...9_000_000_000))
                guard ElephantMood(timer: timer) != .longBreak else { continue }
                if Bool.random() {
                    for _ in 0..<2 {
                        earFlap = true
                        try? await Task.sleep(nanoseconds: 180_000_000)
                        earFlap = false
                        try? await Task.sleep(nanoseconds: 140_000_000)
                    }
                } else {
                    for angle in [7.0, -6.0, 4.0, 0.0] {
                        trunkAngle = angle
                        try? await Task.sleep(nanoseconds: 150_000_000)
                    }
                }
            }
        }
        .task(id: walking) {
            // Alternate feet while walking; stand still otherwise.
            step = false
            while walking && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 140_000_000)
                step.toggle()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pomodoro elephant, \(timer.phase.rawValue), \(timer.formattedTime) remaining")
    }

    @ViewBuilder private func decoration(mood: ElephantMood) -> some View {
        switch mood {
        case .longBreak:
            Text("z Z z").font(.system(size: 15, weight: .black, design: .rounded)).foregroundStyle(.white)
                .shadow(color: Ink.navy, radius: 1)
        case .celebrating:
            Text("✦ ✧ ✦").font(.system(size: 16, weight: .black)).foregroundStyle(.orange)
        case .focus:
            Text("✦").font(.system(size: 14, weight: .black)).foregroundStyle(.yellow)
        case .shortBreak:
            Text("♪").font(.system(size: 16, weight: .black)).foregroundStyle(.yellow)
        case .paused:
            EmptyView()
        }
    }

    /// Draws the layered sprite. Ears, trunk and feet get small transforms for animation;
    /// each layer works on its own copy of the context so transforms don't leak.
    private func drawLayers(in context: GraphicsContext, origin: CGPoint, cell: CGFloat, spraying: Bool) {
        for name in ElephantPixels.order {
            guard var rows = ElephantPixels.layers[name] else { continue }
            if spraying && name == "trunk" { rows = SprayPixels.trunkUp }
            var layer = context
            func pivot(_ x: CGFloat, _ y: CGFloat, _ body: (inout GraphicsContext) -> Void) {
                let p = CGPoint(x: origin.x + x * cell, y: origin.y + y * cell)
                layer.translateBy(x: p.x, y: p.y)
                body(&layer)
                layer.translateBy(x: -p.x, y: -p.y)
            }
            switch name {
            case "earL" where earFlap:
                pivot(15, 17) { $0.rotate(by: .degrees(-6)); $0.scaleBy(x: 1.12, y: 1) }
            case "earR" where earFlap:
                pivot(33, 17) { $0.rotate(by: .degrees(6)); $0.scaleBy(x: 1.12, y: 1) }
            case "trunk" where trunkAngle != 0:
                pivot(24, 16) { $0.rotate(by: .degrees(trunkAngle)) }
            case "footL" where walking && step, "footR" where walking && !step:
                layer.translateBy(x: 0, y: -1.5 * cell)
            default:
                break
            }
            drawGrid(rows, in: &layer, origin: origin, cell: cell)
            if spraying && name == "face" {
                var face = context
                drawGrid(SprayPixels.mouth, in: &face, origin: origin, cell: cell)
            }
        }
    }

    /// A little fountain: three fanned streams of droplets leave the trunk tip,
    /// arc up and to the right under gravity, and fade out.
    private func drawSpray(at t: TimeInterval, in context: inout GraphicsContext, origin: CGPoint, cell: CGFloat) {
        let gravity = 30.0, life = 1.0, emitEvery = 0.009, emitUntil = 1.4
        let water = Color(red: 0.47, green: 0.78, blue: 1.0)
        let deep = Color(red: 0.35, green: 0.67, blue: 0.94)
        let sparkle = Color(red: 0.88, green: 0.96, blue: 1.0)
        let count = Int(min(t, emitUntil) / emitEvery)
        guard count > 0 else { return }
        for i in 0..<count {
            let age = t - Double(i) * emitEvery
            guard age >= 0, age < life else { continue }
            let stream = i % 3
            let vx = [5.0, 8.0, 11.0][stream] + (Self.noise(i, 1) - 0.5) * 3
            let vy = [-14.0, -11.0, -8.0][stream] + (Self.noise(i, 2) - 0.5) * 3
            let x = Double(SprayPixels.nozzle.x) + vx * age
            let y = Double(SprayPixels.nozzle.y) + vy * age + 0.5 * gravity * age * age
            let fade = max(0, 1 - age / life)
            let px = CGFloat(floor(x)), py = CGFloat(floor(y))
            fillCell(x: px, y: py, color: water.opacity(fade), in: &context, origin: origin, cell: cell)
            fillCell(x: px, y: py + 1, color: deep.opacity(fade), in: &context, origin: origin, cell: cell)
            if Self.noise(i, 3) < 0.3 {
                fillCell(x: px + 1, y: py, color: sparkle.opacity(fade), in: &context, origin: origin, cell: cell)
            }
        }
    }

    /// Cheap deterministic pseudo-random number in 0..<1 for droplet i.
    private static func noise(_ i: Int, _ salt: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: i &* 73_856_093 ^ salt &* 19_349_663)
        x ^= x >> 33; x &*= 0xff51afd7ed558ccd; x ^= x >> 33
        return Double(x % 10_000) / 10_000
    }

    private func drawGrid(_ rows: [String], in context: inout GraphicsContext, origin: CGPoint, cell: CGFloat) {
        for (y, row) in rows.enumerated() {
            for (x, char) in row.enumerated() {
                guard let color = pixelColor(char) else { continue }
                fillCell(x: CGFloat(x), y: CGFloat(y), color: color, in: &context, origin: origin, cell: cell)
            }
        }
    }

    private func fillCell(x: CGFloat, y: CGFloat, color: Color, in context: inout GraphicsContext, origin: CGPoint, cell: CGFloat) {
        // A hair of overlap avoids hairline gaps between cells at fractional scales.
        let rect = CGRect(x: origin.x + x * cell, y: origin.y + y * cell, width: cell + 0.3, height: cell + 0.3)
        context.fill(Path(rect), with: .color(color))
    }

    private func drawEyes(mood: ElephantMood, in context: inout GraphicsContext, origin: CGPoint, cell: CGFloat) {
        // Offsets are for the left eye; the right eye is mirrored around the eye's 2-pixel centre.
        let dark: [(CGFloat, CGFloat)]
        var highlight: [(CGFloat, CGFloat)] = []
        if blink && mood != .longBreak && mood != .shortBreak && mood != .celebrating {
            dark = [(-1, 0), (0, 0), (1, 0), (2, 0)]
        } else {
            switch mood {
            case .shortBreak, .celebrating:   // happy ^ ^
                dark = [(-1, 0), (0, -1), (1, -1), (2, 0)]
            case .longBreak:                  // sleeping, eyes closed
                dark = [(-1, 0), (0, 1), (1, 1), (2, 0)]
            case .focus:                      // determined, with slanted brows
                dark = [(0, 0), (1, 0), (0, 1), (1, 1), (-1, -3), (0, -2), (1, -2), (2, -1)]
                highlight = [(0, 0)]
            case .paused:                     // round, attentive
                dark = [(0, -1), (1, -1), (0, 0), (1, 0), (0, 1), (1, 1)]
                highlight = [(0, -1)]
            }
        }
        for (i, eyeX) in Self.eyes.enumerated() {
            let mirror = i == 1
            for (dx, dy) in dark {
                fillCell(x: eyeX + (mirror ? 1 - dx : dx), y: Self.eyeRow + dy, color: Ink.navy, in: &context, origin: origin, cell: cell)
            }
            for (dx, dy) in highlight {
                fillCell(x: eyeX + (mirror ? 1 - dx : dx), y: Self.eyeRow + dy, color: .white, in: &context, origin: origin, cell: cell)
            }
        }
    }

    private func drawBelly(mood: ElephantMood, in context: inout GraphicsContext, origin: CGPoint, cell: CGFloat) {
        let center = CGPoint(x: origin.x + Self.belly.x * cell, y: origin.y + Self.belly.y * cell)
        let radius = Self.bellyRadius * cell
        let disc = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        context.fill(disc, with: .color(Ink.navy))
        let ringWidth = cell * 1.3
        let ringRadius = radius - ringWidth / 2
        var track = Path()
        track.addArc(center: center, radius: ringRadius, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
        context.stroke(track, with: .color(.white.opacity(0.15)), lineWidth: ringWidth)
        // Ring drains clockwise from 12 o'clock as the session runs out.
        let remaining = mood == .celebrating ? 1 : 1 - timer.progress
        var arc = Path()
        arc.addArc(center: center, radius: ringRadius, startAngle: .degrees(-90),
                   endAngle: .degrees(-90 + 360 * remaining), clockwise: false)
        context.stroke(arc, with: .color(mood == .celebrating ? .orange : Ink.tint(for: timer.phase)),
                       style: StrokeStyle(lineWidth: ringWidth, lineCap: .butt))
    }

    private func pixelColor(_ c: Character) -> Color? {
        switch c {
        case "O": return Ink.navy
        case "G": return Ink.grey
        case "L": return Ink.light
        case "S": return Ink.shade
        case "P": return Ink.pink
        case "Q": return Ink.earShadow
        case "C": return Ink.cheek
        case "W": return Ink.cream
        default: return nil
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @ObservedObject var controller: AppController
    var onDone: () -> Void = {}
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack { Text("Settings").font(.title2.bold()); Spacer(); Button("Done") { onDone() }.keyboardShortcut(.defaultAction) }
            Text("SESSION LENGTHS").font(.caption.bold()).foregroundStyle(.secondary)
            durationRow("Focus", value: $timer.focusMinutes, range: 1...180)
            durationRow("Short break", value: $timer.shortBreakMinutes, range: 1...60)
            durationRow("Long break", value: $timer.longBreakMinutes, range: 1...120)
            durationRow("Long break every", value: $timer.longBreakEvery, range: 2...12, unit: "sessions")
            HStack(spacing: 6) {
                Text("Presets").font(.caption).foregroundStyle(.secondary)
                ForEach(Self.presets, id: \.name) { preset in
                    Button(preset.name) {
                        timer.focusMinutes = preset.focus
                        timer.shortBreakMinutes = preset.short
                        timer.longBreakMinutes = preset.long
                        timer.updateDurations()
                    }
                    .controlSize(.small)
                }
            }
            Text("ELEPHANT").font(.caption.bold()).foregroundStyle(.secondary)
            Picker("Size", selection: $controller.mascotScale) {
                ForEach(AppController.sizeChoices, id: \.name) { Text($0.name).tag($0.scale) }
            }
            .pickerStyle(.segmented)
            Toggle("Show countdown in the menu bar", isOn: $controller.showTimeInMenuBar)
            Toggle("Spray water when time is up", isOn: $controller.spraysWhenTimeIsUp)
            Toggle("Start breaks automatically", isOn: $timer.autoStartBreaks)
            Toggle("Start focus automatically after a break", isOn: $timer.autoStartFocus)
            Toggle("Keep the elephant above other windows", isOn: $controller.alwaysOnTop)
            Toggle("Pause when the Mac sleeps or locks", isOn: $controller.pauseOnSleep)
            Toggle("Check GitHub for new versions", isOn: $controller.checksForUpdates)
            Text("GOAL & SOUND").font(.caption.bold()).foregroundStyle(.secondary)
            durationRow("Daily goal", value: $timer.dailyGoal, range: 1...20, unit: "sessions")
            HStack {
                Picker("Session-end sound", selection: $timer.soundName) {
                    ForEach(PomodoroTimer.soundChoices, id: \.self) { Text($0).tag($0) }
                }
                Button { timer.playSound() } label: { Image(systemName: "speaker.wave.2.fill") }
                    .help("Preview")
            }
            Toggle("Mute sounds", isOn: $timer.isMuted)
            Text("Shortcuts: \(Shortcut.startPauseLabel) start/pause · \(Shortcut.toggleElephantLabel) show/hide elephant")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Launch at login", isOn: $launchAtLogin).onChange(of: launchAtLogin) { enabled in
                do { if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginError = nil }
                catch { loginError = error.localizedDescription; launchAtLogin = SMAppService.mainApp.status == .enabled }
            }
            if let loginError { Text(loginError).font(.caption).foregroundStyle(.red) }
            Text("Changing durations updates the current timer when it is paused.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(20).frame(width: 360)
    }

    private static let presets: [(name: String, focus: Int, short: Int, long: Int)] = [
        ("Classic 25/5", 25, 5, 15), ("Long 50/10", 50, 10, 30), ("Deep 90/20", 90, 20, 30)
    ]

    /// Type any whole number in the box, or nudge it with the arrows. Values are kept in range.
    private func durationRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String = "min") -> some View {
        let clamped = Binding<Int>(
            get: { value.wrappedValue },
            set: { value.wrappedValue = min(max($0, range.lowerBound), range.upperBound) }
        )
        return HStack {
            Text(title)
            Spacer()
            TextField(title, value: clamped, format: .number)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(width: 52)
            Stepper(title, value: clamped, in: range).labelsHidden()
            Text(unit).foregroundStyle(.secondary).frame(width: 58, alignment: .leading)
        }
        .onChange(of: value.wrappedValue) { _ in timer.updateDurations() }
    }
}

/// The menu-bar popover, laid out after the mockup: header, big countdown,
/// progress bar, actions, and a footer with the session count.
struct MenuBarPanel: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @ObservedObject var controller: AppController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("🐘  Pomodoro ആന").font(.headline)
                Spacer()
                Text(timer.phase.rawValue.uppercased())
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Ink.tint(for: timer.phase), in: Capsule())
            }
            Text(timer.formattedTime)
                .font(.system(size: 40, weight: .black, design: .monospaced))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
            ProgressView(value: timer.progress).tint(Ink.tint(for: timer.phase))
            Divider()
            row(timer.isRunning ? "Pause" : (timer.remaining < timer.duration ? "Resume" : "Start"),
                icon: timer.isRunning ? "pause.fill" : "play.fill", shortcut: Shortcut.startPauseLabel) { timer.startPause() }
            row("Reset", icon: "arrow.counterclockwise") { timer.reset() }
            row("Skip", icon: "forward.end.fill") { timer.skip() }
            row("Settings…", icon: "gearshape.fill") { controller.openSettings() }
            row(controller.isMascotVisible ? "Hide elephant" : "Show elephant",
                icon: controller.isMascotVisible ? "eye.slash" : "eye", shortcut: Shortcut.toggleElephantLabel) { controller.toggleMascot() }
            row(timer.isMuted ? "Unmute sounds" : "Mute sounds",
                icon: timer.isMuted ? "speaker.wave.2" : "speaker.slash") { timer.isMuted.toggle() }
            Divider()
            if let update = controller.availableUpdate {
                row("Update available: \(update.version)", icon: "arrow.down.circle.fill") {
                    NSWorkspace.shared.open(update.url)
                }
                .foregroundStyle(.blue)
            }
            row("Quit", icon: "rectangle.portrait.and.arrow.right") { controller.quit() }
            Divider()
            Text("Session \(timer.sessionNumber) of \(timer.longBreakEvery) · Next: \(timer.nextUpDescription)")
                .font(.caption).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Today: \(timer.todayFocusSessions) of \(timer.dailyGoal) sessions · \(timer.todayFocusMinutes) min")
                    Spacer()
                    if timer.streakDays > 0 { Text("🔥 \(timer.streakDays) day\(timer.streakDays == 1 ? "" : "s")") }
                }
                .font(.caption).foregroundStyle(.secondary)
                ProgressView(value: timer.goalProgress).tint(timer.goalReached ? .orange : .accentColor)
                if timer.goalReached {
                    Text("Daily goal reached. The elephant is proud of you 🐘").font(.caption2).foregroundStyle(.orange)
                }
            }
            WeekSummary(days: timer.lastSevenDays, goal: timer.dailyGoal)
            Text("© 2026 Jishnu Suresh · v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1")")
                .font(.caption2).foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(14)
        .frame(width: 270)
        .onAppear { timer.rolloverDayIfNeeded() }
    }

    private func row(_ title: String, icon: String, shortcut: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 18)
                Text(title)
                Spacer()
                if let shortcut { Text(shortcut).font(.caption).foregroundStyle(.tertiary) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, 2)
    }
}

/// Seven small bars (sessions per day, oldest on the left) with the week's totals.
struct WeekSummary: View {
    let days: [(label: String, sessions: Int, minutes: Int, isToday: Bool)]
    let goal: Int

    var body: some View {
        let peak = max(days.map(\.sessions).max() ?? 0, goal, 1)
        let totalSessions = days.reduce(0) { $0 + $1.sessions }
        let totalMinutes = days.reduce(0) { $0 + $1.minutes }
        VStack(alignment: .leading, spacing: 4) {
            Text("Last 7 days: \(totalSessions) sessions · \(totalMinutes / 60) h \(totalMinutes % 60) min")
                .font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(day.sessions >= goal ? Color.orange : (day.isToday ? Ink.green : Color.secondary.opacity(0.5)))
                            .frame(height: max(2, 34 * CGFloat(day.sessions) / CGFloat(peak)))
                            .help("\(day.sessions) sessions, \(day.minutes) min")
                        Text(day.label)
                            .font(.system(size: 9, weight: day.isToday ? .bold : .regular))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 48, alignment: .bottom)
        }
    }
}
