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
emulator -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect > emulator.log 2>&1 &
trap 'tail -30 emulator.log' ERR
timeout 300 adb wait-for-device
timeout 300 bash -c 'until [ "$(adb shell getprop sys.boot_completed | tr -d "\r")" = 1 ]; do sleep 3; done'

mkdir -p shots
adb install -r "$apk"
adb logcat -c
open() { # name, am start arguments
  local name=$1; shift
  adb shell am start -W "$@" > /dev/null
  sleep "${WAIT:-15}"
  adb exec-out screencap -p > "shots/$name.png"
  echo "::notice::$name: $(adb shell dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity' | tr -d '\r' | sed 's/^ *//')"
}
WAIT=2 open 1-splash -n "$launcher" -a android.intent.action.MAIN -c android.intent.category.LAUNCHER
WAIT=25 open 2-start -n "$launcher" -a android.intent.action.MAIN -c android.intent.category.LAUNCHER
open 3-map -n "$launcher" -a android.intent.action.MAIN -d https://www.openlyapply.com/app/map
echo "::notice::browser: $(adb shell dumpsys package com.android.chrome | grep -m1 versionName | tr -d '\r ')"
if adb logcat -d -b crash | grep -A15 "$pkg"; then
  echo '::error::The app crashed'
  exit 1
fi
adb shell pidof com.android.chrome $pkg | sed 's/^/::notice::running: /'
adb emu kill || true
