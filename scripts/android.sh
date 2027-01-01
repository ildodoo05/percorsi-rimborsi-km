#!/usr/bin/env bash
set -eu
mkdir -p dist
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk dist/Percorsi-Android.apk
flutter build appbundle --release
cp build/app/outputs/bundle/release/app-release.aab dist/Percorsi-Android.aab
