#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/apps/rootpass/android/app"
bt="${ANDROID_HOME:?}/build-tools/35.0.0"
apk="$app/build/outputs/apk/release/app-release.apk"
aab="$app/build/outputs/bundle/release/app-release.aab"
out="$app/build/smoke"
pkg=com.laura.rootpass

permissions() {
    local list
    list="$("$bt/aapt2" dump permissions "$1")"
    echo "$list"
    grep -Fwq com.android.vending.BILLING <<< "$list"
    if grep -Fwq android.permission.INTERNET <<< "$list"; then
        echo 'Unexpected network permission in final APK' >&2
        exit 1
    fi
}

capture() {
    local name="$1" expected="$2" found=''
    for _ in {1..30}; do
        if adb shell uiautomator dump /sdcard/rootpass.xml >/dev/null 2>&1 &&
            adb shell cat /sdcard/rootpass.xml | grep -F "$expected" >/dev/null; then
            found=true
            break
        fi
        sleep 1
    done
    if [[ -z "$found" ]]; then
        adb logcat -d -s AndroidRuntime:E >&2
        echo "Missing visible text: $expected" >&2
        exit 1
    fi
    adb exec-out screencap -p > "$out/smoke-$name.png"
    test "$(od -An -tx1 -N8 "$out/smoke-$name.png" | tr -d ' \n')" = '89504e470d0a1a0a'
}

case "${1:-}" in
    permissions)
        "$bt/apksigner" verify "$apk"
        jarsigner -J-Duser.language=en -J-Duser.country=US -verify "$aab" | grep -Fx 'jar verified.'
        permissions "$apk"
        ;;
    screenshots)
        mkdir -p "$out"
        adb install -r "$apk"
        adb shell wm size 1080x2400
        adb shell wm density 420
        adb shell cmd uimode night no
        adb shell input keyevent KEYCODE_WAKEUP
        adb shell wm dismiss-keyguard
        adb shell am start -W -S -n "$pkg/.MainActivity" --ez ui_tour true
        capture home '27 13/16'
        # Quote for the remote shell as well as the runner shell.
        adb shell "am start -W -S -n $pkg/.MainActivity --es start_screen paywall --ez ui_tour true --es demo_price '\$9.99'"
        capture paywall '$9.99'
        ;;
    *) exit 2 ;;
esac
