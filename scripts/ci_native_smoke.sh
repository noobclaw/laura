#!/usr/bin/env bash
set -euo pipefail
PKG=${1:?expected package name}
APK_PATH=${2:?expected APK path}
[[ "$PKG" =~ ^[a-zA-Z0-9_.]+$ ]]
adb install -r "$APK_PATH"
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard

capture() {
  if ! adb shell pidof "$PKG" | grep -Eq '[0-9]'; then
    adb logcat -b crash -d
    exit 1
  fi
  adb exec-out screencap -p > "$1"
  test -s "$1"
}

adb shell am start -W -n "$PKG/.MainActivity"
sleep 5
capture smoke-home.png
# adb joins its arguments into a remote shell command. Preserve quotes for that shell.
adb shell am start -W -S -n "$PKG/.MainActivity" --es start_screen paywall --ez ui_tour true --es demo_price "'\$3.99'"
sleep 4
capture smoke-paywall.png
