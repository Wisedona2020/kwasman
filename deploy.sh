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

# `flutter build web` overwrites index.html with its stock template; restore
# the real app shell (splash, PWA banners, SEO tags) and our service worker.
cp web/flutter_service_worker.js build/web/flutter_service_worker.js
sed 's|\$FLUTTER_BASE_HREF|/|g' web/index.html > build/web/index.html

echo "==> firebase deploy --only hosting"
firebase deploy --only hosting
