import SwiftUI
import ServiceManagement

private enum Ink {
    static let navy = Color(red: 0.055, green: 0.075, blue: 0.16)
    static let grey = Color(red: 0.63, green: 0.67, blue: 0.84)
    static let light = Color(red: 0.82, green: 0.85, blue: 0.98)
    static let pink = Color(red: 1.0, green: 0.48, blue: 0.60)
    static let green = Color(red: 0.38, green: 0.91, blue: 0.22)
}

struct CompanionView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            ElephantSprite()
                .environmentObject(timer)
                .frame(width: 238, height: 250)
                .contentShape(Rectangle())
                .help("Drag the elephant anywhere on your screen. Use the menu-bar icon for timer controls.")
                .contextMenu {
                    Button(timer.isRunning ? "Pause timer" : "Start timer") { timer.startPause() }
                    Button("Reset timer") { timer.reset() }
                    Button("Skip session") { timer.skip() }
                    Divider()
                    Button("Settings…") { showSettings = true }
                }
            Text(timer.phase == .focus ? "YOU'VE GOT THIS!" : timer.phase.rawValue.uppercased())
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .tracking(1.1)
                .foregroundStyle(Ink.navy.opacity(0.7))
                .padding(.top, -2)
        }
        .padding(4)
        .frame(width: 246, height: 270)
        .background(Color.clear)
        .sheet(isPresented: $showSettings) { SettingsView().environmentObject(timer) }
        .onAppear { timer.requestNotificationPermission() }
    }

}

/// A deliberately low-resolution sprite drawn on a fixed pixel grid. The subtle bob/blink
/// keeps it lively without shipping a large image or animation framework.
struct ElephantSprite: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @State private var blink = false
    @State private var bob = false
    private let pixels: [String] = [
        "........RR....RR........",
        ".......RLLR..RLLR.......",
        "......RLLLLRRLLLLR......",
        ".....RLLLLLLLLLLLLR.....",
        "....RLLLLLLLLLLLLLLR....",
        "...RLLLLLLLLLLLLLLLLR...",
        "..RLLLLLLLLLLLLLLLLLLR..",
        ".RLLLLLLLLLLLLLLLLLLLLR.",
        ".RLLLPPPLLLLLLLLPPPLLR..",
        "RLLLPPPPPLLLLLLPPPPPLLR.",
        "RLLLPPPPPLLLLLLPPPPPLLLR",
        "RLLLLLLLLLLLLLLLLLLLLLLR",
        "RLLLLLLLLLNNNNLLLLLLLLLR",
        "RLLLLLLLLLNNNNLLLLLLLLLR",
        ".RLLLLLLLLNNNNLLLLLLLLR.",
        "..RRLLLLLLNNNNLLLLLLRR..",
        "...RLLLLLNNNNNNLLLLR....",
        "....RLLLLNNNNNNLLLR.....",
        ".....RRLLNNNNNNLRR......",
        "......RLLLLLLLLR........",
        ".....RLLLLLLLLLLR.......",
        "....RLLLLLLLLLLLLR......",
        "...RLLLR......RLLLR.....",
        "..RRRRR........RRRRR...."
    ]

    var body: some View {
        VStack(spacing: 0) {
            Canvas { context, size in
                let gridW: CGFloat = 24, gridH: CGFloat = 24
                let cell = min(size.width / gridW, size.height / gridH)
                let origin = CGPoint(x: (size.width - cell * gridW) / 2, y: (size.height - cell * gridH) / 2)
                for (y, row) in pixels.enumerated() {
                    for (x, char) in row.enumerated() {
                        guard let color = pixelColor(char) else { continue }
                        let rect = CGRect(x: origin.x + CGFloat(x) * cell, y: origin.y + CGFloat(y) * cell, width: cell + 0.4, height: cell + 0.4)
                        context.fill(Path(rect), with: .color(color))
                    }
                }
                // Eyes and the small curled trunk are crisp pixel blocks.
                let eyeY = origin.y + 9 * cell
                let eyeSize = cell * 1.35
                for eyeX in [origin.x + 7 * cell, origin.x + 16 * cell] {
                    let eyeRect = CGRect(x: eyeX, y: eyeY, width: eyeSize, height: blink ? cell * 0.35 : eyeSize * 1.5)
                    context.fill(Path(eyeRect), with: .color(Ink.navy))
                    if !blink {
                        context.fill(Path(CGRect(x: eyeX + cell * 0.25, y: eyeY + cell * 0.2, width: cell * 0.35, height: cell * 0.35)), with: .color(.white))
                    }
                }
                // Trunk pixels
                let trunk = [(11,11),(12,11),(12,12),(12,13),(13,13),(13,14),(13,15)]
                for (x,y) in trunk {
                    context.fill(Path(CGRect(x: origin.x + CGFloat(x)*cell, y: origin.y + CGFloat(y)*cell, width: cell, height: cell)), with: .color(Ink.grey))
                }
            }
            .frame(width: 218, height: 218)
            .offset(y: bob ? -2 : 2)
            .overlay(alignment: .bottom) {
                VStack(spacing: 2) {
                    Text(timer.phase == .focus ? "FOCUSING" : timer.phase.rawValue.uppercased())
                        .font(.system(size: 7, weight: .black, design: .monospaced)).tracking(1).foregroundStyle(.white.opacity(0.7))
                    Text(timer.formattedTime).font(.system(size: 21, weight: .black, design: .monospaced)).monospacedDigit().foregroundStyle(.white)
                }
                .padding(.vertical, 10).frame(width: 100, height: 67)
                .background(Ink.navy, in: RoundedRectangle(cornerRadius: 13))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(phaseTint, lineWidth: 4))
                .offset(y: -14)
            }
            if timer.phase == .longBreak { Text("z z z").font(.system(size: 14, weight: .black, design: .rounded)).foregroundStyle(Ink.navy) }
            else if timer.isComplete { Text("✦  YAY!  ✦").font(.system(size: 11, weight: .black, design: .rounded)).foregroundStyle(.orange) }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { bob = true }
            Timer.scheduledTimer(withTimeInterval: 3.8, repeats: true) { _ in
                withAnimation(.easeInOut(duration: 0.12)) { blink = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { withAnimation { blink = false } }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pomodoro elephant, \(timer.phase.rawValue), \(timer.formattedTime) remaining")
    }
    private func pixelColor(_ c: Character) -> Color? {
        switch c { case "R", "N": return Ink.navy; case "L": return Ink.grey; case "P": return Ink.pink; default: return nil }
    }
    private var phaseTint: Color {
        switch timer.phase { case .focus: return Ink.green; case .shortBreak: return .cyan; case .longBreak: return .purple }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.dismiss) private var dismiss
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack { Text("Settings").font(.title2.bold()); Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.defaultAction) }
            Text("SESSION LENGTHS").font(.caption.bold()).foregroundStyle(.secondary)
            durationRow("Focus", value: $timer.focusMinutes, range: 5...90)
            durationRow("Short break", value: $timer.shortBreakMinutes, range: 1...30)
            durationRow("Long break", value: $timer.longBreakMinutes, range: 5...60)
            Toggle("Launch at login", isOn: $launchAtLogin).onChange(of: launchAtLogin) { enabled in
                do { if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginError = nil }
                catch { loginError = error.localizedDescription; launchAtLogin = SMAppService.mainApp.status == .enabled }
            }
            if let loginError { Text(loginError).font(.caption).foregroundStyle(.red) }
            Text("Changing durations updates the current timer when it is paused.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(20).frame(width: 310)
    }
    private func durationRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Stepper("\(value.wrappedValue) min", value: value, in: range).frame(width: 150)
        }
        .onChange(of: value.wrappedValue) { _ in timer.updateDurations() }
    }
}

struct PillStyle: ButtonStyle {
    let fill: Color; let foreground: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(foreground)
            .padding(.horizontal, 10).padding(.vertical, 9)
            .background(fill.opacity(configuration.isPressed ? 0.65 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

struct MenuBarPanel: View {
    @EnvironmentObject private var timer: PomodoroTimer
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("🐘  Pomodoro ആന").font(.headline); Spacer(); Text(timer.phase.rawValue.uppercased()).font(.caption2.bold()).foregroundStyle(.secondary) }
            Text(timer.formattedTime).font(.system(size: 34, weight: .black, design: .monospaced)).frame(maxWidth: .infinity)
            ProgressView(value: timer.progress).tint(.green)
            HStack { Button(timer.isRunning ? "Pause" : "Start") { timer.startPause() }; Button("Reset") { timer.reset() }; Button("Skip") { timer.skip() } }.buttonStyle(.bordered)
            Button("Show elephant") { openWindow(id: "companion") }.frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            Text("Today: \(timer.todayFocusSessions) focus sessions · Session \(timer.sessionNumber) of 4").font(.caption).foregroundStyle(.secondary)
        }.padding(14).frame(width: 270)
    }
}
