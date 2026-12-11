#!/usr/bin/env bash
set -euo pipefail
PKG=${1:?expected package name}
APK_PATH=${2:?expected APK path}
[[ "$PKG" =~ ^[a-zA-Z0-9_.]+$ ]]
adb install -r "$APK_PATH"
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put global hide_error_dialogs 1 || true
adb shell am force-stop com.google.android.apps.nexuslauncher || true

window_state() {
  local dump=/data/local/tmp/lathewise-window.xml
  adb shell "rm -f $dump && uiautomator dump $dump" >&2 || return 1
  adb exec-out cat "$dump" | python3 -c '
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.stdin.buffer).getroot()
markers = ("isn\x27t responding", "aerr_close", "aerr_wait")
window_xml = ET.tostring(root, encoding="unicode").lower().replace("\u2019", "\x27")
if any(marker in window_xml for marker in markers):
    print("anr")
else:
    windows = root.findall("node")
    app_visible = windows and all(node.get("package") == sys.argv[1] for node in windows)
    print("app" if app_visible else "other")
' "$PKG"
}

capture() {
  local output=$1 delay=$2 state attempt
  shift 2
  adb shell am start -W -n "$PKG/.MainActivity" "$@"
  sleep "$delay"
  for attempt in {1..5}; do
    if ! adb shell pidof "$PKG" | grep -Eq '[0-9]'; then
      adb logcat -b crash -d
      return 1
    fi
    if state=$(window_state); then
      case "$state" in
        app)
          adb exec-out screencap -p > "$output"
          test -s "$output"
          return
          ;;
        anr)
          adb shell input keyevent KEYCODE_ENTER || true
          adb shell am force-stop com.google.android.apps.nexuslauncher || true
          ;;
      esac
      adb shell am start -W -n "$PKG/.MainActivity" "$@"
    fi
    sleep 2
  done
  echo "Could not verify an unobstructed $PKG window for $output" >&2
  return 1
}

capture smoke-home.png 5
# adb joins its arguments into a remote shell command. Preserve quotes for that shell.
capture smoke-paywall.png 4 -S --es start_screen paywall --ez ui_tour true --es demo_price "'\$3.99'"
