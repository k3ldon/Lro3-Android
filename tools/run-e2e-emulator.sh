#!/usr/bin/env bash
set -euo pipefail

adb install -r e2e-build/ro3-e2e.apk
adb logcat -c
adb shell am start -n com.ro3emu.client/com.ro3emu.launcher.LauncherActivity --ez e2eAuto true

deadline=$((SECONDS + 120))
while [ "$SECONDS" -lt "$deadline" ]; do
  adb logcat -d -s Ro3E2E > e2e-logcat.txt || true
  if grep -q '\[E2E\] FAIL' e2e-logcat.txt; then
    cat e2e-logcat.txt
    exit 1
  fi
  if grep -q '\[E2E\] step=ALL-PASS' e2e-logcat.txt; then
    break
  fi
  sleep 2
done

adb exec-out screencap -p > e2e-screen.png || true
cat e2e-logcat.txt

for step in launched ui-labels-verified server-status-verified server-picker-verified \
            custom-server-persistence-verified storage-sha256-verified native-libs-loaded \
            play-button-verified lang-en lang-pt lang-es news-alert-verified \
            verification-verified unity-handoff-verified ALL-PASS; do
  if ! grep -q "\[E2E\] step=$step" e2e-logcat.txt; then
    echo "::error::Missing E2E step: $step"
    exit 1
  fi
done
echo "E2E: all 15 assertions green."
