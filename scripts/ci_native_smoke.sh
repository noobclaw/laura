#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
app="$repo/apps/spindle/android/app"
out="$app/build/smoke"
pkg=com.laura.spindle
activity="$pkg/.MainActivity"
mkdir -p "$out"

permissions() {
  local aapt apk actual expected buildtools
  buildtools="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?}}/build-tools"
  aapt="$(find "$buildtools" -type f -name aapt2 | sort -V | tail -n 1)"
  test -x "$aapt"
  expected="$(printf '%s\n' \
    android.permission.FOREGROUND_SERVICE android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK \
    android.permission.INTERNET android.permission.WAKE_LOCK com.android.vending.BILLING | sort)"
  for apk in "$app"/build/outputs/apk/{debug,release}/*.apk; do
    test -f "$apk"
    local dump="$out/$(basename "$apk" .apk)-permissions.txt"
    "$aapt" dump permissions "$apk" > "$dump"
    actual="$(sed -nE "s/^uses-permission[^:]*: (name=)?'([^']+)'.*/\2/p" "$dump" | sort -u)"
    diff -u <(printf '%s\n' "$expected") <(printf '%s\n' "$actual")
    if grep -Eq "android.permission.(READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE|ACCESS_FINE_LOCATION)" "$dump"; then
      return 1
    fi
  done
}

capture() {
  local screen="$1" token="$2" tree="$out/$1.xml"
  for attempt in $(seq 1 25); do
    if adb shell uiautomator dump /sdcard/spindle-window.xml >/dev/null 2>&1 &&
       adb exec-out cat /sdcard/spindle-window.xml > "$tree" &&
       grep -Fq "$token" "$tree" && grep -Fq "package=\"$pkg\"" "$tree"; then
      adb exec-out screencap -p > "$out/smoke-$screen.png"
      python3 - "$out/smoke-$screen.png" <<'PY'
import struct
import sys
from pathlib import Path
data = Path(sys.argv[1]).read_bytes()
assert data[:8] == b"\x89PNG\r\n\x1a\n" and b"IEND" in data[-16:]
assert struct.unpack(">II", data[16:24]) == (824, 1830)
PY
      return
    fi
    sleep 1
  done
  adb logcat -d -s AndroidRuntime:E > "$out/$screen-errors.txt"
  echo "Expected screen did not appear: $screen" >&2
  return 1
}

screenshots() {
  adb wait-for-device
  adb shell wm size 824x1830
  adb shell wm density 320
  adb shell cmd uimode night no
  adb shell input keyevent KEYCODE_WAKEUP
  adb shell wm dismiss-keyguard
  adb install -r "$app/build/outputs/apk/debug/app-debug.apk"
  adb shell pm clear "$pkg"
  adb shell am start -W -n "$activity" --ez ui_tour true
  capture home 'SPINDLE STACK'
  adb shell am force-stop "$pkg"
  adb shell "am start -W -n '$activity' --es start_screen paywall --ez ui_tour true --es demo_price '\$9.99'"
  capture paywall '$9.99'
  if cmp -s "$out/smoke-home.png" "$out/smoke-paywall.png"; then
    echo 'Both screens produced the same image' >&2
    return 1
  fi
}

case "${1:-}" in
  permissions) permissions ;;
  screenshots) screenshots ;;
  *) echo "Usage: $0 {permissions|screenshots}" >&2; exit 2 ;;
esac
