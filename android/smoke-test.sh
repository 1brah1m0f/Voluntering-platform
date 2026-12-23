#!/usr/bin/env bash
# Installs the app on a clean emulator, opens it the ways a person would, and fails if it crashes.
set -euo pipefail
apk=$1
pkg=com.openlyapply.app
launcher=$pkg/com.google.androidbrowserhelper.trusted.LauncherActivity
image='system-images;android-35;google_apis_playstore;x86_64'
bin="$ANDROID_HOME/cmdline-tools/latest/bin"
# avdmanager and the emulator otherwise look for the phone in different folders.
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
export PATH="$bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

# 'yes' ends with an error once sdkmanager has read enough, so it stays outside pipefail.
(set +o pipefail; yes 2> /dev/null | sdkmanager --install "$image" emulator platform-tools > /dev/null)
echo no | avdmanager create avd -n phone -k "$image" -d pixel_6 --force > /dev/null
# Emulators on shared machines sometimes don't come up, which says nothing about the app: try three times.
booted=0
for attempt in 1 2 3; do
  adb kill-server > /dev/null 2>&1 || true
  adb start-server > /dev/null 2>&1
  emulator -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -wipe-data -gpu swiftshader_indirect > emulator.log 2>&1 &
  emulator_pid=$!
  for _ in $(seq 1 60); do
    if [ "$(timeout 10 adb shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ]; then booted=1; break 2; fi
    kill -0 "$emulator_pid" 2> /dev/null || break
    sleep 4
  done
  echo "The emulator did not start (attempt $attempt)"
  tail -5 emulator.log
  kill -9 "$emulator_pid" 2> /dev/null || true
  sleep 5
done
[ "$booted" = 1 ] || { echo '::error::The emulator did not start'; exit 1; }
sleep 10

mkdir -p shots
failed=0
# Without Chrome's own welcome screens.
adb shell am set-debug-app --persistent com.android.chrome
adb shell "echo '_ --disable-fre --no-first-run --no-default-browser-check' > /data/local/tmp/chrome-command-line"
adb install -r "$apk"
adb logcat -c
open() { # name, am start arguments
  local name=$1; shift
  adb shell am start -W "$@" > /dev/null
  sleep "${WAIT:-15}"
  adb exec-out screencap -p > "shots/$name.png"
  local top
  top=$(adb shell dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity' | tr -d '\r' | sed 's/^ *//')
  echo "::notice::$name: $top"
  case "$top" in *chrome* | *"$pkg"*) ;; *) echo "::error::$name: the app is not on the screen"; failed=1 ;; esac
}
WAIT=2 open 1-splash -n "$launcher" -a android.intent.action.MAIN -c android.intent.category.LAUNCHER
WAIT=25 open 2-start -n "$launcher" -a android.intent.action.MAIN -c android.intent.category.LAUNCHER
open 3-map -n "$launcher" -a android.intent.action.MAIN -d https://www.openlyapply.com/app/map
echo "::notice::browser: $(adb shell dumpsys package com.android.chrome | grep -m1 versionName | tr -d '\r ')"
if adb logcat -d -b crash | grep -A15 "$pkg"; then
  echo '::error::The app crashed'
  exit 1
fi
# What the page shows, as text
adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true
adb shell cat /sdcard/ui.xml 2> /dev/null | grep -oE 'text="[^"]{3,60}"' | sort -u | head -25 | tr '\n' ' ' | sed 's/^/::notice::on screen: /' || true
echo
adb emu kill || true
exit $failed
