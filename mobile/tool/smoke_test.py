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


def back():
    adb("shell", "input", "keyevent", "BACK")
    time.sleep(1.5)


def scroll_to(pattern):
    for _ in range(12):
        for item in screen():
            if re.search(pattern, item[0]) and item[2] < 2000:
                return item
        adb("shell", "input", "swipe", "540", "1700", "540", "900", "300")
        time.sleep(1)
    return wait_for(pattern, 1)


# Chrome's documented test switch: no welcome screens on the test phone.
adb("shell", "echo 'chrome --disable-fre --no-first-run --no-default-browser-check' > /data/local/tmp/chrome-command-line")
adb("shell", "am", "set-debug-app", "--persistent", "com.android.chrome")
print(adb("install", "-r", apk))
adb("logcat", "-c")
start()
time.sleep(1)
picture("00-splash")
count = wait_for(r"\d+ açıq fürsət var", 90)
if on_top() != PACKAGE:
    fail(f"another app is in front: {on_top()}")
note(f"Opened by itself, not in a browser. {count[0]}")
time.sleep(3)
picture("01-today")
tap(wait_for(TAB % "Fürsətlər"))
wait_for(r"\d+ açıq fürsət")
picture("02-list")

# Save the first opening, and allow notifications when the phone asks.
tap(wait_for("Siyahıma əlavə et"))
allow = wait_for(r"(?i)^allow$|Siyahıdan çıxar", 20)
if re.search("(?i)allow", allow[0]):
    tap(allow)
wait_for("Siyahıdan çıxar")
time.sleep(3)
alarms = adb("shell", "dumpsys", "alarm").count(f"{PACKAGE}/com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver")
note(f"Saved; reminders in the phone's alarm list: {'yes' if alarms else 'none'}")

# The map is drawn by the app itself. Touching a country brings its card.
tap(wait_for(r"^Xəritə$"))
wait_for(r"\d+ fürsət")
time.sleep(2)
picture("03-map")
tap(wait_for(r"^(?!Onlayn)[^,\n]+, \d+ fürsət$"))
picture("03b-country")
back()
tap(wait_for(TAB % "Siyahım"))
wait_for(r"Hamısı 1")
tap(wait_for(r"(?s)gün qalıb|bitir"))
wait_for("Rəsmi səhifədə müraciət et")
picture("04-detail")
scroll_to("Müraciətə hazırlaş")
picture("04b-detail")
scroll_to("Sual-cavab")
wait_for("Hələ sual yoxdur|cavab", 30)
picture("05-questions")
back()

# Without an account the chat answers from the list on the phone.
tap(wait_for(TAB % "AI çat"))
picture("05b-chat")
tap(wait_for("Xərcləri tam qarşılananlar|Onlayn proqramlar"))
wait_for("Cavab fürsətlər siyahısından")
picture("05c-answer")

# Google opens in the browser, and the site's page brings the answer back to the app.
tap(wait_for(TAB % "Menyu"))
picture("06-menu")
tap(wait_for("Daxil ol və ya hesab yarat"))
tap(wait_for("Google ilə davam et"))
time.sleep(12)
picture("07-google")
opened = on_top()
address = " ".join(i[0] for i in screen())[:300]
if opened == PACKAGE:
    fail("Google did not open")
note(f"Google sign-in opened in {opened}: {address}")
adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", "'https://www.openlyapply.com/app-login?error=access_denied&error_description=cancelled'")
time.sleep(12)
if on_top() != PACKAGE:
    picture("08-return-page")
    # Browsers may ask for a tap before opening an app.
    tap(wait_for("Openly tətbiqini aç", 40))
    time.sleep(3)
wait_for("Google ilə giriş tamamlanmadı", 30)
picture("08-back-in-app")
note("The site's sign-in page returns to the app")
back()

# Dark theme, chosen by hand.
tap(scroll_to("^Parametrlər"))
tap(wait_for(r"^Tünd"))
picture("09-settings")
back()

# Without internet everything is still there after a restart, and a note can be written.
adb("shell", "cmd", "connectivity", "airplane-mode", "enable")
time.sleep(3)
adb("shell", "am", "force-stop", PACKAGE)
start()
wait_for(r"\d+ açıq fürsət var", 40)
tap(wait_for(TAB % "Menyu"))
tap(scroll_to("^Qeydlərim"))
tap(wait_for("^Yeni qeyd"))
adb("shell", "input", "text", "Pasport")
time.sleep(1)
tap(wait_for("^Yadda saxla"))
wait_for("Pasport")
picture("10-offline-note")
back()
tap(wait_for(TAB % "Fürsətlər"))
wait_for("Yenilənmədi", 60)
picture("11-offline-list")
tap(wait_for(r"^Xəritə$"))
wait_for(r"\d+ fürsət")
time.sleep(1)
picture("12-offline-map")
back()
tap(wait_for(TAB % "Ana səhifə"))
picture("13-home")
adb("shell", "input", "swipe", "540", "1700", "540", "500", "300")
time.sleep(1)
picture("14-home-down")
note("Without internet the kept list and the map open and a note is saved")
adb("shell", "cmd", "connectivity", "airplane-mode", "disable")

crash = adb("logcat", "-d", "-b", "crash")
if PACKAGE in crash:
    print(crash)
    fail("the app crashed")
errors = adb("logcat", "-d", "flutter:V", "*:S")
# Map tiles can't load without internet, which is expected.
errors = "\n".join(line for line in errors.splitlines() if "tile" not in line.lower())
if "Exception" in errors or "Reminders were not planned" in errors:
    print(errors)
    fail("the app reported an error")
note("No crash, no errors")
