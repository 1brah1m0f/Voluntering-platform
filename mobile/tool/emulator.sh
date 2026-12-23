#!/usr/bin/env bash
# Starts a clean Android phone on the build machine, then runs the given command.
set -euo pipefail
image='system-images;android-35;google_apis;x86_64'
# avdmanager and the emulator otherwise look for the phone in different folders.
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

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
result=0
"$@" || result=$?
adb emu kill || true
exit $result
