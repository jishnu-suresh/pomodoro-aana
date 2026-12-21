# Pomodoro ആന 🐘

A tiny native macOS Pomodoro companion, built with SwiftUI.

## Install (no Xcode required)

1. Open the repository's **Releases** page.
2. Download `PomodoroAna-macOS.dmg`.
3. Open the DMG and drag **Pomodoro ആന.app** into **Applications**.
4. Open the app. The first launch may require Control-click → **Open**, because community builds are not signed/notarized with an Apple Developer ID yet.

The release workflow builds a universal app for Apple Silicon and Intel Macs. It runs on macOS 13 or later.

## Features in this source version

- Freely draggable, transparent floating elephant companion (drag the mascot anywhere on screen)
- Remembers the mascot window position between launches
- Right-click the mascot for quick timer controls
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

This workflow intentionally creates an **unsigned** build, so it does not require Apple Developer credentials. macOS may warn that Apple cannot verify the developer. For a small personal project, Control-click the app and choose **Open** on first launch. For frictionless public distribution, configure Developer ID code signing and Apple notarization using an Apple Developer Program account and GitHub Actions secrets.

## Build locally (optional)

Xcode 15 or newer is required only if you want to compile from source:

```bash
./scripts/build-local.sh
```
