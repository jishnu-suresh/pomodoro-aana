import Foundation
import Combine
import UserNotifications
import AppKit

@MainActor
final class PomodoroTimer: ObservableObject {
    enum Phase: String, CaseIterable, Identifiable {
        case focus = "Focus"
        case shortBreak = "Short Break"
        case longBreak = "Long Break"
        var id: String { rawValue }
    }

    @Published private(set) var phase: Phase = .focus
    @Published private(set) var remaining: TimeInterval
    @Published private(set) var isRunning = false
    @Published private(set) var completedFocusSessions: Int
    @Published private(set) var todayFocusSessions: Int
    @Published private(set) var isComplete = false
    @Published var focusMinutes: Int { didSet { UserDefaults.standard.set(focusMinutes, forKey: "focusMinutes") } }
    @Published var shortBreakMinutes: Int { didSet { UserDefaults.standard.set(shortBreakMinutes, forKey: "shortBreakMinutes") } }
    @Published var longBreakMinutes: Int { didSet { UserDefaults.standard.set(longBreakMinutes, forKey: "longBreakMinutes") } }
    @Published var autoStartBreaks: Bool { didSet { UserDefaults.standard.set(autoStartBreaks, forKey: "autoStartBreaks") } }
    @Published var autoStartFocus: Bool { didSet { UserDefaults.standard.set(autoStartFocus, forKey: "autoStartFocus") } }
    @Published var longBreakEvery: Int { didSet { UserDefaults.standard.set(longBreakEvery, forKey: "longBreakEvery") } }
    @Published var dailyGoal: Int { didSet { UserDefaults.standard.set(dailyGoal, forKey: "dailyGoal") } }
    /// Name of a built-in macOS sound, or "None" to stay silent.
    @Published var soundName: String { didSet { UserDefaults.standard.set(soundName, forKey: "soundName") } }
    @Published var isMuted: Bool { didSet { UserDefaults.standard.set(isMuted, forKey: "isMuted") } }
    /// Focus sessions and focus minutes per day ("yyyy-MM-dd"), kept for about a year.
    @Published private(set) var sessionHistory: [String: Int]
    @Published private(set) var minuteHistory: [String: Int]

    static let soundChoices = ["Glass", "Hero", "Purr", "Ping", "Submarine", "Funk", "None"]

    /// Called after a session runs out on its own (not when skipped).
    var onSessionFinished: (() -> Void)?
    private var endDate: Date?
    private var ticker: Timer?
    private let defaults = UserDefaults.standard

    init() {
        let d = UserDefaults.standard
        focusMinutes = d.object(forKey: "focusMinutes") as? Int ?? 25
        shortBreakMinutes = d.object(forKey: "shortBreakMinutes") as? Int ?? 5
        longBreakMinutes = d.object(forKey: "longBreakMinutes") as? Int ?? 15
        remaining = TimeInterval((d.object(forKey: "focusMinutes") as? Int ?? 25) * 60)
        let today = Self.dayKey(Date())
        if d.string(forKey: "statsDay") != today {
            d.set(today, forKey: "statsDay")
            d.set(0, forKey: "todayFocusSessions")
        }
        todayFocusSessions = d.integer(forKey: "todayFocusSessions")
        completedFocusSessions = d.integer(forKey: "completedFocusSessions")
        dailyGoal = d.object(forKey: "dailyGoal") as? Int ?? 8
        longBreakEvery = d.object(forKey: "longBreakEvery") as? Int ?? 4
        autoStartBreaks = d.bool(forKey: "autoStartBreaks")
        autoStartFocus = d.bool(forKey: "autoStartFocus")
        soundName = d.string(forKey: "soundName") ?? "Glass"
        isMuted = d.bool(forKey: "isMuted")
        sessionHistory = d.dictionary(forKey: "sessionHistory") as? [String: Int] ?? [:]
        minuteHistory = d.dictionary(forKey: "minuteHistory") as? [String: Int] ?? [:]
        // Reset "today" at midnight even if the app stays open overnight.
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.rolloverDayIfNeeded() }
        }
    }

    var duration: TimeInterval {
        switch phase {
        case .focus: return TimeInterval(focusMinutes * 60)
        case .shortBreak: return TimeInterval(shortBreakMinutes * 60)
        case .longBreak: return TimeInterval(longBreakMinutes * 60)
        }
    }
    var formattedTime: String {
        let seconds = max(0, Int(ceil(remaining)))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
    var menuBarTime: String { formattedTime }
    var progress: Double { duration > 0 ? min(1, max(0, 1 - remaining / duration)) : 0 }
    var sessionNumber: Int { completedFocusSessions % max(longBreakEvery, 1) + 1 }

    // MARK: Stats

    var todayFocusMinutes: Int { minuteHistory[Self.dayKey(Date())] ?? 0 }
    var goalProgress: Double { dailyGoal > 0 ? min(1, Double(todayFocusSessions) / Double(dailyGoal)) : 0 }
    var goalReached: Bool { dailyGoal > 0 && todayFocusSessions >= dailyGoal }
    /// Consecutive days with at least one finished focus session, ending today
    /// (or yesterday, so the streak isn't shown as broken before you start today).
    var streakDays: Int {
        let calendar = Calendar.current
        var day = Date()
        if (sessionHistory[Self.dayKey(day)] ?? 0) == 0 {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var streak = 0
        while (sessionHistory[Self.dayKey(day)] ?? 0) > 0 {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// The last seven days, oldest first, for the weekly summary.
    var lastSevenDays: [(label: String, sessions: Int, minutes: Int, isToday: Bool)] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEEE")   // M, T, W…
        return (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            let key = Self.dayKey(day)
            return (formatter.string(from: day), sessionHistory[key] ?? 0, minuteHistory[key] ?? 0, offset == 0)
        }
    }

    private func recordFocusSession() {
        let today = Self.dayKey(Date())
        sessionHistory[today, default: 0] += 1
        minuteHistory[today, default: 0] += focusMinutes
        // Keep roughly a year of history.
        if sessionHistory.count > 400, let cutoff = Calendar.current.date(byAdding: .day, value: -370, to: Date()) {
            let cutoffKey = Self.dayKey(cutoff)
            sessionHistory = sessionHistory.filter { $0.key >= cutoffKey }
            minuteHistory = minuteHistory.filter { $0.key >= cutoffKey }
        }
        defaults.set(sessionHistory, forKey: "sessionHistory")
        defaults.set(minuteHistory, forKey: "minuteHistory")
    }

    // MARK: Sound

    func playSound(named name: String? = nil) {
        let name = name ?? soundName
        guard name != "None" else { return }
        NSSound(named: NSSound.Name(name))?.play()
    }
    /// True when finishing the current focus session will earn a long break.
    private var nextBreakIsLong: Bool { (completedFocusSessions + 1).isMultiple(of: max(longBreakEvery, 1)) }
    var nextUpDescription: String {
        switch phase {
        case .focus: return nextBreakIsLong ? "\(longBreakMinutes) min long break" : "\(shortBreakMinutes) min break"
        case .shortBreak, .longBreak: return "\(focusMinutes) min focus"
        }
    }

    func startPause() { isRunning ? pause() : start() }
    func start() {
        guard !isRunning else { return }
        isComplete = false
        isRunning = true
        endDate = Date().addingTimeInterval(remaining)
        ticker?.invalidate()
        let newTimer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        ticker = newTimer
        RunLoop.main.add(newTimer, forMode: .common)
    }
    func pause() {
        guard isRunning else { return }
        if let endDate { remaining = max(0, endDate.timeIntervalSinceNow) }
        isRunning = false
        endDate = nil
        ticker?.invalidate()
        ticker = nil
    }
    func reset() {
        pause()
        remaining = duration
        isComplete = false
    }
    func skip() {
        pause()
        advancePhase(completedNaturally: false)
    }
    func setPhase(_ newPhase: Phase) {
        pause()
        phase = newPhase
        remaining = duration
        isComplete = false
    }
    func updateDurations() {
        if !isRunning { remaining = duration }
    }
    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func tick() {
        guard isRunning, let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining <= 0 {
            let finishedPhase = phase
            pause()
            isComplete = true
            notify(finished: finishedPhase)
            if !isMuted { playSound() }
            advancePhase(completedNaturally: true)
            onSessionFinished?()
            if (phase == .focus && autoStartFocus) || (phase != .focus && autoStartBreaks) {
                start()
            }
        }
    }
    func rolloverDayIfNeeded() {
        let today = Self.dayKey(Date())
        guard defaults.string(forKey: "statsDay") != today else { return }
        defaults.set(today, forKey: "statsDay")
        todayFocusSessions = 0
        defaults.set(0, forKey: "todayFocusSessions")
    }

    private func advancePhase(completedNaturally: Bool) {
        if phase == .focus {
            if completedNaturally {
                rolloverDayIfNeeded()
                completedFocusSessions += 1
                todayFocusSessions += 1
                recordFocusSession()
                defaults.set(completedFocusSessions, forKey: "completedFocusSessions")
                defaults.set(todayFocusSessions, forKey: "todayFocusSessions")
                // Only a naturally finished 4th focus session earns the long break;
                // skipping a focus session always leads to a short break.
                phase = completedFocusSessions.isMultiple(of: max(longBreakEvery, 1)) ? .longBreak : .shortBreak
            } else {
                phase = .shortBreak
            }
        } else {
            phase = .focus
        }
        remaining = duration
    }
    private func notify(finished: Phase) {
        let content = UNMutableNotificationContent()
        content.title = "Pomodoro ആന 🐘"
        content.body = finished == .focus ? "Lovely work! Time for a break." : "Break's over. Ready to focus?"
        content.sound = nil   // the app plays its own chosen sound
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }
    private static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
