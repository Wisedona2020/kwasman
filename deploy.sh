#!/usr/bin/env bash
# Deploy the Flutter web build to Firebase Hosting.
# Requires: flutter, firebase CLI, and `firebase login` (or FIREBASE_TOKEN).
set -euo pipefail

cd "$(dirname "$0")"

command -v flutter  >/dev/null || { echo "ERROR: flutter not found"; exit 1; }
command -v firebase >/dev/null || { echo "ERROR: firebase CLI not found (npm i -g firebase-tools)"; exit 1; }

echo "==> flutter pub get"
flutter pub get

echo "==> flutter build web --release"
flutter build web --release

[ -f build/web/index.html ] || { echo "ERROR: build/web/index.html missing"; exit 1; }

echo "==> firebase deploy --only hosting"
firebase deploy --only hosting
