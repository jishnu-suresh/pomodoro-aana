#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild \
  -project PomodoroAna.xcodeproj \
  -scheme PomodoroAna \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  build
codesign --force --deep --sign - build/Build/Products/Release/PomodoroAna.app
printf '\nBuilt app: %s\n' "$PWD/build/Build/Products/Release/PomodoroAna.app"
