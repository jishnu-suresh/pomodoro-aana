# Pomodoro ആന 🐘

A tiny native macOS Pomodoro companion, built with SwiftUI.

## Included

- Pixel-grid elephant mascot with gentle bobbing and blinking animation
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

The app is configured as a menu-bar accessory (no Dock icon). The companion window floats above other windows and can be dragged by its background.

## Defaults

- Focus: 25 minutes
- Short break: 5 minutes
- Long break: 15 minutes after every four naturally completed focus sessions

Settings, counters, and preferences are stored locally with `UserDefaults`. Nothing is sent to a server.

## Build note

This project was authored for macOS 13+. It has not been compiled in this environment because an Apple macOS SDK/Xcode build environment is not available here. Build it in Xcode on your Mac.
