#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../apps/groovelens/android"
package=com.noobclaw.groovelens
activity="$package/.MainActivity"
out=build/smoke
mkdir -p "$out"

permissions() {
  local aapt="${ANDROID_HOME:?}/build-tools/35.0.0/aapt2" apk report
  for apk in app/build/outputs/apk/{release,debug}/*.apk; do
    test -s "$apk"
    report="$out/$(basename "$apk").permissions.txt"
    "$aapt" dump permissions "$apk" | tee "$report"
    grep -Fq "name='com.android.vending.BILLING'" "$report"
    grep -Fq "name='android.permission.RECORD_AUDIO'" "$report"
    if grep -Fq 'android.permission.INTERNET' "$report"; then
      echo "Unexpected INTERNET permission in $apk" >&2
      return 1
    fi
  done
}

start_screen() {
  local screen="$1"
  # adb joins remote arguments. Preserve the literal currency symbol through the device shell.
  adb shell "am start -W -n '$activity' --es start_screen '$screen' --ez ui_tour true --es demo_price '\$9.99'"
}

capture() {
  local screen="$1" marker="$2" i xml
  local dump=/sdcard/groovelens-window.xml
  adb shell am force-stop "$package"
  start_screen "$screen"
  for i in {1..30}; do
    if xml=$(adb shell "rm -f '$dump' && uiautomator dump '$dump' >/dev/null && cat '$dump'"); then
      case "$xml" in
        *"isn't responding"*|*"isn&apos;t responding"*|*aerr_close*|*aerr_wait*)
          adb shell input keyevent KEYCODE_ENTER || true
          adb shell am force-stop com.google.android.apps.nexuslauncher || true
          start_screen "$screen"
          ;;
        *"$marker"*)
          adb exec-out screencap -p > "$out/smoke-$screen.png"
          python3 - "$out/smoke-$screen.png" <<'PY'
import struct
import sys
with open(sys.argv[1], "rb") as image:
    header = image.read(24)
assert header[:8] == b"\x89PNG\r\n\x1a\n"
assert struct.unpack(">II", header[16:24]) == (824, 1830)
PY
          return
          ;;
      esac
    fi
    sleep 1
  done
  adb exec-out screencap -p > "$out/debug-$screen.png" || true
  printf 'Last UI dump (first 800 characters): %s\n' "${xml:0:800}" >&2
  adb logcat -d -b crash
  echo "Screen did not become ready: $screen" >&2
  return 1
}

screenshots() {
  adb install -r app/build/outputs/apk/debug/app-debug.apk
  adb shell wm size 824x1830
  adb shell wm density 320
  adb shell settings put system font_scale 1.0
  adb shell input keyevent KEYCODE_WAKEUP
  adb shell wm dismiss-keyguard
  adb shell settings put global hide_error_dialogs 1 || true
  adb shell am force-stop com.google.android.apps.nexuslauncher || true
  capture home '六轨节奏舞台'
  capture paywall '$9.99'
}

case "${1:-}" in
  permissions) permissions ;;
  screenshots) screenshots ;;
  *) echo 'Expected permissions or screenshots' >&2; exit 2 ;;
esac
