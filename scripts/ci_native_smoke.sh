#!/usr/bin/env bash
set -euo pipefail
pkg=com.noobclaw.accord
activity="$pkg/.MainActivity"
adb wait-for-device
adb shell wm size 824x1830
adb shell wm density 320
adb shell settings put system font_scale 1.0
adb shell cmd uimode night no
adb shell settings put system screen_off_timeout 600000
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb install -r "${APP_DIR:-apps/accord/android}/app/build/outputs/apk/debug/app-debug.apk"
mkdir -p native-smoke

capture() {
    local screen="$1" heading="$2" second="$3" dest="native-smoke/smoke-$1.png"
    local tree=""
    for attempt in {1..20}; do
        adb shell uiautomator dump /sdcard/accord-ui.xml >/dev/null || continue
        tree=$(adb shell cat /sdcard/accord-ui.xml)
        if [[ "$tree" == *"$heading"* && "$tree" == *"$second"* && "$tree" == *"$pkg"* ]]; then
            adb exec-out screencap -p > "$dest"
            python3 - "$dest" <<'PY'
import struct, sys
from pathlib import Path
data = Path(sys.argv[1]).read_bytes()
assert data[:8] == b'\x89PNG\r\n\x1a\n'
assert struct.unpack('>II', data[16:24]) == (824, 1830)
assert len(data) > 20000
PY
            return
        fi
        sleep 1
    done
    echo "Missing $screen UI markers" >&2
    adb logcat -d -b crash >&2
    return 1
}

adb shell am start -W -S -n "$activity" --ez ui_tour true
capture home 'Bergamot Cologne' '30.000 g'
# adb shell reparses its command line. Keep the dollar sign literal on the device, too.
adb shell "am start -W -S -n '$activity' --es start_screen paywall --ez ui_tour true --es demo_price '\$9.99'"
capture paywall '解锁 Pro' '$9.99'
