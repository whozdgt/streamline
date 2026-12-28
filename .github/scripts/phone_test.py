#!/usr/bin/env python3
"""Uses the app on a (pretend) phone: phone_test.py <published.apk> <this build.apk>

Updates the published version to this build, then checks that it opens, goes back when Back is pressed, plays a song
and can reach https. Finds buttons by the names screen readers get, so it doesn't depend on where they are.
Pictures are printed as base64 between "=== JPG name ===" and "=== END ===".
"""
import base64
import io
import math
import re
import struct
import subprocess
import sys
import time
import traceback
import wave
import xml.etree.ElementTree as ET

from PIL import Image

PKG = "io.github.whozdgt.streamline"
failures = []


def adb(*a, check=False, binary=False, timeout=120):
    r = subprocess.run(["adb", *a], capture_output=True, timeout=timeout)
    if check and r.returncode:
        raise SystemExit(f"adb {' '.join(a)} failed:\n{r.stdout.decode(errors='replace')}{r.stderr.decode(errors='replace')}")
    return r.stdout if binary else r.stdout.decode(errors="replace")


def sh(cmd):
    return adb("shell", cmd)


def check(ok, what):
    print(("  ok   " if ok else " FAIL  ") + what, flush=True)
    if not ok:
        failures.append(what)
    return ok


def shot(name):
    print("  (picture: " + name + ")")
    try:
        im = Image.open(io.BytesIO(adb("exec-out", "screencap", "-p", binary=True))).convert("RGB")
        out = io.BytesIO()
        im.resize((380, im.height * 380 // im.width)).save(out, "JPEG", quality=72)
        data = base64.b64encode(out.getvalue()).decode()
    except OSError as e:
        print("  (no picture:", e, ")")
        return
    print(f"=== JPG {name} ===")
    for i in range(0, len(data), 2000):
        print(data[i:i + 2000])
    print("=== END ===", flush=True)


def nodes():
    """[(name, x, y)] of what's on the screen, or [] when Android can't say (it gives up while something keeps moving)."""
    t = time.time()
    try:
        r = subprocess.run(["adb", "shell", "rm -f /sdcard/w.xml; timeout 20 uiautomator dump /sdcard/w.xml"], capture_output=True, timeout=30)
        said = (r.stdout + r.stderr).decode(errors="replace").strip()
    except subprocess.TimeoutExpired:
        sh("pkill -f uiautomator")
        said = "no answer in 30 s"
    x = sh("cat /sdcard/w.xml 2>/dev/null")
    if "<?xml" not in x:
        print(f"  (couldn't read the screen after {time.time() - t:.0f} s: {said[:120]})")
        return []
    out = []
    for n in ET.fromstring(x[x.index("<?xml"):]).iter("node"):
        b = [int(v) for v in re.findall(r"-?\d+", n.get("bounds", ""))]
        t = (n.get("text") or n.get("content-desc") or "").strip()
        if t and len(b) == 4:
            out.append((t, (b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
    return out


def names():
    return [n[0] for n in nodes()]


def find(label, exact=True):
    for t, x, y in nodes():
        if t == label or (not exact and label.lower() in t.lower()):
            return x, y
    return None


# Where things are on the pretend phone (1080 x 2400), for when the screen can't be read
AT = {"Home": (125, 2225), "Library": (293, 2225), "Friends": (458, 2225), "To-dos": (622, 2225), "Study": (790, 2225),
      "Search": (955, 2225), "Settings": (992, 219), "Add a to-do": (455, 600)}


def tap(label, exact=True, wait=2.0, tries=2):
    if label in AT:
        sh("input tap %d %d" % AT[label])
        time.sleep(wait)
        return True
    for _ in range(tries):
        p = find(label, exact)
        if p:
            sh(f"input tap {p[0]} {p[1]}")
            time.sleep(wait)
            return True
        time.sleep(1.5)
    print(f"  (no \"{label}\" on the screen)")
    return False


def front():
    return PKG in sh("dumpsys activity activities | grep -m3 -E 'topResumedActivity|mResumedActivity|ResumedActivity'")


def pid():
    return sh(f"pidof {PKG}").strip()


def start():
    sh(f"am start -W -n {PKG}/org.qtproject.qt.android.bindings.QtActivity")
    time.sleep(12)


def version():
    return re.search(r"versionName=(\S+)", sh(f"dumpsys package {PKG}")).group(1)


def crashes():
    log = adb("logcat", "-d", "-b", "crash")
    return log if PKG in log else ""


def player():
    """(state, position in ms) of the app's media session: 3 = playing, 2 = paused."""
    d = sh("dumpsys media_session")
    i = d.find(PKG)
    m = re.search(r"PlaybackState \{state=(?:[A-Z_]*\()?(\d+)\)?, position=(-?\d+)", d[i:] if i >= 0 else "")
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)


def back():
    sh("input keyevent 4")
    time.sleep(1.5)


def add_todo(title):
    tap("To-dos")
    if not tap("Add a to-do", exact=False, wait=1.0):
        return
    sh("input text '" + title.replace(" ", "%s") + "'")
    time.sleep(0.5)
    sh("input keyevent 66")
    time.sleep(1)
    if "mInputShown=true" in sh("dumpsys input_method | grep mInputShown"):
        back()


def setup():
    print("phone: Android", sh("getprop ro.build.version.release").strip(), sh("getprop ro.product.cpu.abilist").strip())
    for k in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
        sh(f"settings put global {k} 0")
    # a song: three minutes of a quiet tone
    w = wave.open("Test tone.wav", "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(6000 * math.sin(i * 440 * 2 * math.pi / 22050))) for i in range(22050 * 180)))
    w.close()
    adb("push", "Test tone.wav", "/sdcard/Music/Test tone.wav")



def published():
    print("\n1. The published version")
    adb("install", "-g", sys.argv[1], check=True, timeout=300)
    was = version()
    start()
    check(bool(pid()), f"{was} opens")
    print("  on screen:", names()[:40])
    tap("Download and start", wait=5)            # the welcome screen; it also fetches the small AI model
    add_todo("Keep me")
    shot("published")
    check(find("Keep me", exact=False) is not None, "a to-do is added")
    sh(f"am force-stop {PKG}")


def updated():
    print("\n2. Updated to this build")
    out = adb("install", "-r", "-g", sys.argv[2], timeout=300)
    if not check("Success" in out, f"the update installs over it {'' if 'Success' in out else out.strip()[-300:]}"):
        raise SystemExit("can't go on without it")
    adb("logcat", "-c")
    start()
    check(bool(pid()) and front(), f"{version()} opens")
    shot("home")
    print("  on screen:", names()[:60])
    tap("To-dos")
    check(find("Keep me", exact=False) is not None, "the to-do from before the update is still there")


def back_works():
    print("\n3. Back")
    first = pid()
    back()
    check(front() and find("To-dos") is not None, "Back on To-dos stays in the app")
    shot("back-home")
    tap("Study")
    print("  on screen:", names()[:40])
    if tap("Notes", exact=False):
        tap("New note")
        shot("note")
        if tap("Camera", wait=5):
            top = sh("dumpsys activity activities | grep -m1 topResumedActivity")
            check("camera" in top.lower(), "Camera opens the phone's camera: " + top.strip()[-90:])
            shot("camera")
            back()
            time.sleep(2)
            if not front():
                back()
        for _ in range(4):                       # keyboard, note, list, Home
            if not front() or find("Home") is None:
                break
            back()
    sh(f"am start -n {PKG}/org.qtproject.qt.android.bindings.QtActivity")
    time.sleep(3)
    tap("Home")
    back()
    check(not front(), "Back on Home leaves the app")
    check(pid() == first, "which carries on in the background")
    shot("left")
    sh(f"am start -n {PKG}/org.qtproject.qt.android.bindings.QtActivity")
    time.sleep(3)
    check(front() and pid() == first, "and comes back where it was")
    sh("cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural")
    time.sleep(3)
    tap("To-dos")
    sh("input swipe 2 1200 600 1200 120")
    time.sleep(2)
    check(front(), "the Back gesture on To-dos stays in the app")
    shot("gesture")


def music():
    print("\n4. Music")
    tap("Library")
    print("  on screen:", names()[:40])
    if not find("Test tone", exact=False):
        tap("Songs", exact=False)
        time.sleep(3)
    shot("library")
    tap("Test tone", exact=False, wait=4)
    a = player()
    time.sleep(6)
    b = player()
    shot("playing")
    check(a[0] == 3 and b[0] == 3 and b[1] >= a[1], f"the song plays: {a} then {b}")
    sh("input keyevent 3")                       # the Home button
    time.sleep(8)
    c = player()
    check(c[0] == 3, f"and goes on with the app in the background: {c}")
    sh("input keyevent 127")                     # pause, as headphones send it
    time.sleep(2)
    check(player()[0] == 2, f"headphones pause it: {player()}")
    sh("cmd statusbar expand-notifications")
    time.sleep(2)
    shot("notification")
    sh("cmd statusbar collapse")


def internet():
    print("\n5. The internet, over https")
    sh(f"am start -n {PKG}/org.qtproject.qt.android.bindings.QtActivity")
    time.sleep(3)
    tap("Home")
    tap("Settings")
    print("  on screen:", names()[:60])
    tap("About")
    if not find("Check now"):
        tap("Check now", exact=False)
    tap("Check now", wait=8)
    seen = names()
    shot("about")
    print("  on screen:", seen[:60])
    check(any("newest" in t.lower() or "up to date" in t.lower() or "latest" in t.lower() for t in seen), "the update check gets an answer")

    log = adb("logcat", "-d", f"--pid={pid()}") if pid() else ""
    for line in [l for l in log.splitlines() if re.search(r" [EWF] |[Ss]sl|tls", l)][-80:]:
        print("  log:", line[:220])
    check(not crashes(), "nothing crashed " + crashes()[-1500:])


for part in (setup, published, updated, back_works, music, internet):
    try:
        part()
    except Exception:
        check(False, f"{part.__name__}: the test itself stumbled\n{traceback.format_exc()}")
print("\n" + (f"{len(failures)} FAILED: " + "; ".join(failures) if failures else "all passed"))
sys.exit(1 if failures else 0)
