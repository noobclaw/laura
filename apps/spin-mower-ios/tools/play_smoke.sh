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
  # The game owns its accessible button labels in the local WebView.
  adb shell uiautomator dump /sdcard/view.xml >/dev/null
  adb pull /sdcard/view.xml /tmp/game-view.xml >/dev/null
  coords=$(python3 - "$pkg" /tmp/game-view.xml <<'PY'
import re, sys, xml.etree.ElementTree as ET
wanted = ['start mowing','continue / new game'] if 'spinmower' in sys.argv[1] else ['got it','play','collect','claim']
nodes = list(ET.parse(sys.argv[2]).iter('node'))
for word in wanted:
    for n in nodes:
        desc = (n.get('text','') + ' ' + n.get('content-desc','')).strip().lower()
        if desc == word or desc.startswith(word+' '):
            x,y,r,b = map(int,re.findall(r'\d+',n.get('bounds')))
            if r>x and b>y:
                print((x+r)//2,(y+b)//2)
                sys.exit()
PY
)
  if test -n "$coords"; then
    adb shell input tap $coords
    sleep 5
    adb exec-out screencap -p > "tab$tablet-2.png"
  fi
done
