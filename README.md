# Pomodoro ആന 🐘

A tiny native macOS Pomodoro companion, built with SwiftUI.

## Install (no Xcode required)

1. Open the repository's **Releases** page.
2. Download `PomodoroAna-macOS.dmg`.
3. Open the DMG and drag **Pomodoro ആന.app** into **Applications**.
4. Open the app. Because builds are ad-hoc signed but not notarized with an Apple Developer ID yet, macOS will block the first launch. On macOS 15 (Sequoia) or later, open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. On macOS 13–14, Control-click the app and choose **Open**.

The release workflow builds a universal app for Apple Silicon and Intel Macs. It runs on macOS 13 or later.

## Features in this source version

- Pixel-art elephant that floats on the desktop, with a progress ring in its belly
- Moods for focus, paused, short break, long break (sleeping) and session complete
- Click the elephant to start/pause, drag it anywhere, right-click for more
- Remembers its position and pulls itself back on screen if a display is unplugged
- Hide/show the elephant and Quit from the menu bar or the right-click menu
- Small / Medium / Large elephant sizes
- Session-end sound (choose from built-in macOS sounds, or mute)
- Daily goal, today's focus minutes and a day streak in the menu bar panel
- Global shortcuts: ⌃⌥P start/pause, ⌃⌥E show/hide the elephant
- If the elephant is hidden, open the app again to bring it back
- Focus, short-break and long-break cycles
- Start/pause, reset and skip controls
- Menu-bar countdown and quick controls
- Local macOS notifications
- Editable focus/break durations
- Daily and all-time completed focus-session counts
- Optional launch at login
- Preferences stored locally; no account or server

## Publish a release

1. Create a new GitHub repository (for example `pomodoro-ana`).
2. Upload/push the contents of this folder to the repository's `main` branch.
3. In GitHub, open **Settings → Actions → General** and ensure workflows are allowed. The workflow needs `contents: write` permission to attach files to Releases.
4. Create and push a version tag:

   ```bash
   git tag v0.1.0
   git push origin v0.1.0
   ```

5. GitHub Actions builds the app and creates a Release containing the DMG and ZIP.

You can also run the workflow manually from **Actions → Build macOS app and publish release → Run workflow**; that creates downloadable workflow artifacts, but only a version tag publishes a GitHub Release.

## Signing and Gatekeeper

This workflow creates an **ad-hoc signed** build, so it does not require Apple Developer credentials. macOS will warn that Apple cannot verify the developer; see step 4 above. For frictionless public distribution, configure Developer ID code signing and Apple notarization using an Apple Developer Program account and GitHub Actions secrets.

## Build locally (optional)

Xcode 15 or newer is required only if you want to compile from source:

```bash
./scripts/build-local.sh
```
