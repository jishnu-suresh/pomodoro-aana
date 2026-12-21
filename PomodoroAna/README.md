# Pomodoro ആന 🐘

A tiny native macOS Pomodoro companion, built with SwiftUI.

## Included

- Pixel-art elephant with moods per session type, gentle bobbing and blinking
- Timer embedded in the elephant's belly
- Focus, short-break, and long-break cycles
- Start/pause, reset, and skip controls
- Menu-bar countdown and quick controls
- Local macOS completion notifications
- Editable focus/break durations
- Daily and lifetime focus-session counters (stored locally)
- Optional launch at login (macOS ServiceManagement)
- No account, server, or network connection

## Run on macOS

1. Install Xcode 15 or newer on your Mac.
2. Open `PomodoroAna.xcodeproj`.
3. Select the `PomodoroAna` scheme and your Mac as the run destination.
4. Press **Run** and allow notifications.
5. Open Settings from the elephant to change durations or enable launch at login.

The app is configured as a menu-bar accessory (no Dock icon). The elephant floats above other windows. Click it to start or pause, drag it to move it, and right-click it for Reset, Skip, Settings, Hide and Quit.

## Defaults

- Focus: 25 minutes
- Short break: 5 minutes
- Long break: 15 minutes after every four naturally completed focus sessions

Settings, counters, and preferences are stored locally with `UserDefaults`. Nothing is sent to a server.

## Build note

This project targets macOS 13+. GitHub Actions compiles it on every tagged release; see the top-level README.
