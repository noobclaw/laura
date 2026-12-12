#!/usr/bin/env bash
set -euo pipefail
pkg="$1"
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell settings put system screen_off_timeout 600000
adb shell svc power stayon true
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb install -r app-release.apk
adb logcat -c
capture() {
  adb shell am force-stop "$pkg"
  adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1
  for attempt in $(seq 1 36); do
    sleep 4
    adb exec-out screencap -p > "$1"
    if test "$(wc -c < "$1")" -gt 70000 && adb shell dumpsys activity activities | grep 'mResumedActivity\|topResumedActivity' | grep -F "$pkg" > /dev/null; then
      sleep 3
      adb exec-out screencap -p > "$1"
      test "$(wc -c < "$1")" -gt 70000 && return
    fi
  done
  adb logcat -d -s flutter chromium AndroidRuntime
  return 1
}
capture smoke-home.png
adb shell pidof "$pkg"
adb logcat -d > /tmp/play-smoke.log
if grep -F 'FATAL EXCEPTION' /tmp/play-smoke.log; then exit 1; fi
