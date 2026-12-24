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
    print(adb("logcat", "-b", "crash,main", "-d", "-t", "300", "flutter:V", "AndroidRuntime:E", "WM-WorkerWrapper:V", "*:S"))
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
# A picture for a story goes to the phone's own share sheet.
tap(wait_for("^Paylaş$"))
tap(wait_for("Story şəkli"))
wait_for("Story hazırla")
time.sleep(2)
picture("04a-story")
tap(wait_for(r"^Paylaş$"))
time.sleep(6)
if on_top() == PACKAGE:
    picture("failed")
    fail("The share sheet did not open")
picture("04a-share-sheet")
note(f"A story picture was handed to {on_top()}")
back()
wait_for("Story hazırla")
back()
scroll_to("Müraciətə hazırlaş")
picture("04b-detail")
scroll_to("Sual-cavab")
wait_for("Hələ sual yoxdur|cavab", 30)
picture("05-questions")
back()

# Without an account the chat answers from the list on the phone.
tap(wait_for(TAB % "AI çat"))
picture("05b-chat")
tap(wait_for("^Mənə nə uyğundur"))
wait_for("Cavab fürsətlər siyahısından")
picture("05c-answer")

# A document is added from the phone's files, and the file chooser of any app then offers it.
pdf = pathlib.Path("sinaq.pdf")
pdf.write_bytes(b"%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[]/Count 0>>endobj\ntrailer<</Root 1 0 R>>\n")
adb("push", str(pdf), "/sdcard/Download/sinaq.pdf")
adb("shell", "content", "call", "--uri", "content://media/external/file", "--method", "scan_volume", "--arg", "external_primary")
tap(wait_for(TAB % "Menyu"))
tap(scroll_to("^Sənədlərim"))
tap(wait_for("^CV"))
tap(wait_for("^Fayl seç"))
time.sleep(3)
picture("05d-chooser")
tap(wait_for(r"^sinaq\.pdf$"))
wait_for(r"^CV\s+sinaq\.pdf, \d+ KB")
picture("05e-documents")
back()
adb("shell", "am", "start", "-a", "android.intent.action.OPEN_DOCUMENT", "-c", "android.intent.category.OPENABLE", "-t", "'*/*'")
time.sleep(4)
tap(wait_for("(?i)show roots|roots"))
# The list of places slides in.
time.sleep(2)
picture("05f-roots")
# The page behind the list offers "Openly" too; the one in the list comes last.
wait_for(r"^Sənədlərim$")
tap([i for i in screen() if i[0] == "Openly"][-1])
wait_for(r"^Files from Openly", 20)
wait_for(r"^sinaq\.pdf$", 20)
picture("05g-openly-folder")
note("The file chooser of other apps shows the Openly folder with the document")
adb("shell", "input", "keyevent", "HOME")
start()
wait_for(TAB % "Menyu")

# Google opens in the browser, and the site's page brings the answer back to the app.
tap(wait_for(TAB % "Menyu"))
for _ in range(2):
    adb("shell", "input", "swipe", "540", "700", "540", "1900", "200")
    time.sleep(1)
picture("06-menu")
tap(wait_for("^Daxil ol və ya hesab yarat"))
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
raw = adb("exec-out", "screencap", binary=True)
width = int.from_bytes(raw[:4], "little")
if sum(raw[16 + 4 * (1800 * width + 540):][:3]) > 200:
    fail("The dark theme did not come at once")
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
# With the app closed, the phone finds openings it hasn't told about yet. To have some, the app's
# memory of the last look is set back, which only a test phone allows.
adb("root")
time.sleep(5)
adb("wait-for-device")
offset = 12 - int(adb("shell", "date", "-u", "+%H"))
# Noon: at night the app stays silent. The network would set the zone back.
adb("shell", "settings", "put", "global", "auto_time_zone", "0")
zone = f"Etc/GMT{-offset:+d}" if offset else "Etc/GMT"
adb("shell", "cmd", "alarm", "set-timezone", zone)
time.sleep(2)
if adb("shell", "date", "+%H").strip() != "12":
    adb("shell", "setprop", "persist.sys.timezone", zone)
note(f"The test phone's clock: {adb('shell', 'date').strip()}")
data = f"/data/data/{PACKAGE}"
adb("shell", "am", "force-stop", PACKAGE)
adb("shell", f"rm -f {data}/no_backup/androidx.work.workdb*")
start()
wait_for(r"\d+ açıq fürsət var", 40)
time.sleep(3)
adb("shell", "input", "keyevent", "HOME")
time.sleep(2)
adb("shell", f"kill -9 $(pidof {PACKAGE})")
settings = f"{data}/shared_prefs/new_openings.xml"
adb("shell", f"sed 's|name=\"since\">[^<]*<|name=\"since\">2020-01-01T00:00:00+00:00<|' {settings} > /data/local/tmp/new.xml && cat /data/local/tmp/new.xml > {settings}")
if "2020-01-01" not in adb("shell", "cat", settings):
    fail("The app did not ask the phone to look for new openings")
adb("shell", "cmd", "connectivity", "airplane-mode", "disable")
for _ in range(60):
    if "yeni fürsət" in adb("shell", "dumpsys", "notification", "--noredact"):
        break
    time.sleep(3)
else:
    print(adb("shell", "logcat", "-d", "-s", "WM-WorkerWrapper", "WM-GreedyScheduler", "AndroidRuntime")[-3000:])
    fail(f"No notification about new openings, the phone's clock: {adb('shell', 'date').strip()}")
adb("shell", "cmd", "statusbar", "expand-notifications")
time.sleep(2)
picture("15-notification")
tap(wait_for(r"\d+ yeni fürsət|Yeni fürsət"))
time.sleep(4)
if on_top() != PACKAGE:
    fail("The notification did not open the app")
picture("16-from-notification")
note("With the app closed the phone found new openings, and the notification opens the app")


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
