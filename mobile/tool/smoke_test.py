"""Uses the built app on an emulator the way a person would, with the real list of openings.

Usage: smoke_test.py <apk> <folder for screenshots>
Reads only: it signs in to nothing and sends nothing.
"""

import pathlib
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PACKAGE = "com.openlyapply.app"
# A tab is read out as its name and, on the next line, its place in the row.
TAB = r"^%s(\n|$)"
apk, shots = sys.argv[1], pathlib.Path(sys.argv[2])
shots.mkdir(parents=True, exist_ok=True)


def adb(*args, binary=False):
    done = subprocess.run(["adb", *args], capture_output=True, timeout=120)
    return done.stdout if binary else done.stdout.decode("utf-8", "replace")


def screen():
    """[(text, x, y)] of everything on the screen that has a text."""
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    xml = adb("shell", "cat", "/sdcard/ui.xml")
    found = []
    try:
        nodes = ET.fromstring(xml[xml.index("<?xml"):]).iter("node")
    except (ValueError, ET.ParseError):
        return found
    for node in nodes:
        text = node.get("content-desc") or node.get("text") or node.get("hint") or ""
        left, top, right, bottom = map(int, re.findall(r"\d+", node.get("bounds")))
        if text.strip() and right > left and bottom > top:
            found.append((text, (left + right) // 2, (top + bottom) // 2))
    return found


def wait_for(pattern, seconds=60):
    end = time.time() + seconds
    while True:
        items = screen()
        for item in items:
            if re.search(pattern, item[0]):
                return item
        if time.time() > end:
            picture("failed")
            fail(f"not on the screen: {pattern}. There is: {[i[0][:60] for i in items]}")
        time.sleep(1)


def tap(item):
    adb("shell", "input", "tap", str(item[1]), str(item[2]))
    time.sleep(2)


def picture(name):
    (shots / f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p", binary=True))


def on_top():
    found = re.search(r"(?:topResumedActivity|mResumedActivity).*? (\S+)/", adb("shell", "dumpsys", "activity", "activities"))
    return found[1] if found else ""


def fail(why):
    print(adb("logcat", "-d", "-t", "200", "flutter:V", "AndroidRuntime:E", "*:S"))
    print(f"::error::{why}")
    sys.exit(1)


def start():
    adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/.MainActivity", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER")


def note(text):
    print(f"::notice::{text}")


print(adb("install", "-r", apk))
adb("logcat", "-c")
start()
time.sleep(1)
picture("0-splash")
count = wait_for(r"\d+ açıq fürsət", 90)
if on_top() != PACKAGE:
    fail(f"another app is in front: {on_top()}")
note(f"Opened by itself, not in a browser. {count[0]}")
time.sleep(3)
picture("1-list")

# Save the first opening, and allow notifications when the phone asks.
tap(wait_for("Siyahıma əlavə et"))
allow = wait_for(r"(?i)^allow$|Siyahıdan çıxar", 20)
if re.search("(?i)allow", allow[0]):
    picture("2-permission")
    tap(allow)
wait_for("Siyahıdan çıxar")
time.sleep(3)
alarms = adb("shell", "dumpsys", "alarm").count(f"{PACKAGE}/com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver")
note(f"Saved; reminders in the phone's alarm list: {'yes' if alarms else 'none'}")

tap(wait_for(TAB % "Siyahım"))
wait_for(r"Hamısı 1")
picture("3-saved")
tap(wait_for(r"(?s)gün qalıb|bitir"))
wait_for("Rəsmi səhifədə müraciət et")
picture("4-detail")
adb("shell", "input", "keyevent", "BACK")
time.sleep(1)
tap(wait_for(TAB % "Profil"))
wait_for("Son tarix xatırlatmaları")
picture("5-profile")

# Dark theme, chosen by hand.
tap(wait_for(r"^Tünd"))
tap(wait_for(TAB % "Fürsətlər"))
wait_for(r"\d+ açıq fürsət")
picture("6-dark")

# Without internet the list is still there after a restart.
adb("shell", "cmd", "connectivity", "airplane-mode", "enable")
time.sleep(3)
adb("shell", "am", "force-stop", PACKAGE)
start()
wait_for(r"\d+ açıq fürsət", 40)
wait_for("Yenilənmədi", 60)
picture("7-offline")
note("Without internet the kept list opens")
adb("shell", "cmd", "connectivity", "airplane-mode", "disable")

crash = adb("logcat", "-d", "-b", "crash")
if PACKAGE in crash:
    print(crash)
    fail("the app crashed")
errors = adb("logcat", "-d", "flutter:V", "*:S")
if "Exception" in errors or "Reminders were not planned" in errors:
    print(errors)
    fail("the app reported an error")
note("No crash, no errors")
