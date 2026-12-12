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
for tablet in 7 10; do
  if test "$tablet" = 7; then
    adb shell wm size 1200x1920
    adb shell wm density 300
  else
    adb shell wm size 1600x2560
    adb shell wm density 320
  fi
  capture "tab$tablet-1.png"
  # The Start mowing button sits at the bottom center in the landscape game.
  # WebGL keeps animating, so Android's accessibility idle wait is unsuitable here.
  read -r x y < <(python3 - "tab$tablet-1.png" <<'PY'
import struct, sys
with open(sys.argv[1], "rb") as picture:
    picture.seek(16)
    width, height = struct.unpack(">II", picture.read(8))
print(width // 2, height * 9 // 10)
PY
)
  adb shell input tap "$x" "$y"
  sleep 8
  adb exec-out screencap -p > "tab$tablet-2.png"
  test "$(wc -c < "tab$tablet-2.png")" -gt 70000
  adb shell pidof "$pkg"
done
