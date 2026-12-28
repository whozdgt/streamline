#!/usr/bin/env python3
"""Uses the app on a (pretend) phone: phone_test.py <published.apk> <this build.apk> <this build, for the pretend phone>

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

from PIL import Image, ImageOps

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
    """[(text, x, y)] of the lines on the screen, read from a picture of it. (Android can list what's on a screen, but only
    once it stops moving, and something in Streamline always is.)"""
    try:
        im = Image.open(io.BytesIO(adb("exec-out", "screencap", "-p", binary=True))).convert("RGB")
    except OSError:
        return []
    g = im.split()[1]                            # Streamline's green text on black: the green part alone is clearest
    out = []
    # as it is, for dark words on a bright button, and turned round, for bright words on black
    for way in (ImageOps.invert(g), g):
        ImageOps.autocontrast(way, cutoff=1).save("ocr.png")
        r = subprocess.run(["tesseract", "ocr.png", "-", "--psm", "11", "tsv"], capture_output=True, timeout=120)
        lines = {}
        for row in r.stdout.decode(errors="replace").splitlines()[1:]:
            c = row.split("\t")
            if len(c) == 12 and c[11].strip() and float(c[10]) > 20:
                lines.setdefault(tuple(c[1:5]), []).append((c[11], int(c[6]), int(c[7]), int(c[6]) + int(c[8]), int(c[7]) + int(c[9])))
        for ws in lines.values():
            line = (" ".join(w[0] for w in ws), (min(w[1] for w in ws) + max(w[3] for w in ws)) // 2, (min(w[2] for w in ws) + max(w[4] for w in ws)) // 2)
            if not any(o[0] == line[0] for o in out):
                out.append(line)
    return out


def names():
    return [n[0] for n in nodes()]


def find(label, exact=False):
    want = re.sub(r"[^a-z0-9]", "", label.lower())
    for t, x, y in nodes():
        if want in re.sub(r"[^a-z0-9]", "", t.lower()):
            return x, y
    return None


# Where things are on the pretend phone (1080 x 2400), for when the screen can't be read
AT = {"Home": (125, 2225), "Library": (293, 2225), "Friends": (458, 2225), "To-dos": (622, 2225), "Study": (790, 2225),
      "Search": (955, 2225), "Settings": (992, 219), "Add a to-do": (455, 600), "Download and start": (540, 2142), "New note": (904, 484)}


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
    """What Android wrote about the app crashing, from the top ("" if it hasn't)."""
    log = [re.sub(r"^\S+ \S+ +\d+ +\d+ ", "", l) for l in adb("logcat", "-d", "-b", "crash").splitlines()]
    return "\n".join(l[:200] for l in log[:70]) if any(PKG in l for l in log) else ""


def player():
    """(state, position in ms) of the app's media session: 3 = playing, 2 = paused."""
    d = sh("dumpsys media_session")
    i = d.find(PKG)
    m = re.search(r"PlaybackState \{state=(?:[A-Z_]*\()?(\d+)\)?, position=(-?\d+)", d[i:] if i >= 0 else "")
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)


def back():
    sh("input keyevent 4")
    time.sleep(1.5)


def type_in(text):
    for w in re.findall(r"\S+ ?", text):         # a word at a time: the pretend phone's keyboard is slow
        sh("input text '" + w.replace(" ", "%s") + "'")
        time.sleep(1.5)


def add_todo(title):
    tap("To-dos")
    tap("Add a to-do", wait=1.5)
    type_in(title)
    sh("input keyevent 66")
    time.sleep(1.5)
    if "mInputShown=true" in sh("dumpsys input_method | grep mInputShown"):
        back()


def setup():
    print("phone: Android", sh("getprop ro.build.version.release").strip(), sh("getprop ro.product.cpu.abilist").strip())
    for k in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
        sh(f"settings put global {k} 0")
    sh("settings put global hide_error_dialogs 1")      # the pretend phone's own "isn't responding" would cover the app
    time.sleep(45)                                       # it's busy with itself just after starting
    # a song: three minutes of a quiet tone
    w = wave.open("Test tone.wav", "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(6000 * math.sin(i * 440 * 2 * math.pi / 22050))) for i in range(22050 * 180)))
    w.close()
    adb("root")
    time.sleep(3)
    adb("wait-for-device")


def update():
    """The real app, made for a real phone's chip. The pretend phone translates it, so it's slow and drawn badly."""
    print("\n5. The published version, updated to this build")
    adb("uninstall", PKG, timeout=300)
    adb("install", "-g", sys.argv[1], check=True, timeout=300)
    was = version()
    start()
    check(bool(pid()), f"{was} opens")
    sh(f"am force-stop {PKG}")
    out = adb("install", "-r", "-g", sys.argv[2], timeout=300)
    check("Success" in out, f"this build installs over it {'' if 'Success' in out else out.strip()[-300:]}")
    adb("logcat", "-b", "all", "-c")
    start()
    time.sleep(10)
    check(bool(pid()) and front(), f"{version()} opens")
    shot("updated")
    check(not crashes(), "nothing crashed " + crashes())


def opens():
    print("\n1. The app, made for the pretend phone's own chip")
    adb("install", "-g", sys.argv[3], check=True, timeout=300)
    # where a new install looks for music until you choose a folder
    sh(f"mkdir -p /sdcard/Android/data/{PKG}/files/Music")
    print("  ", adb("push", "Test tone.wav", f"/sdcard/Android/data/{PKG}/files/Music/Test tone.wav").strip()[-120:])
    adb("logcat", "-c")
    start()
    if not check(bool(pid()) and front(), f"{version()} opens"):
        print(crashes())
        print(sh("cat /proc/cpuinfo | grep -m1 flags"))
        log = adb("logcat", "-d")
        print("\n".join([l[:220] for l in log.splitlines() if re.search(r"[Ss]treamline|Qt|libc |linker", l)][-60:]))
        raise SystemExit("it doesn't start, so there's nothing more to try")
    shot("welcome")
    print("  on screen:", names()[:40])
    tap("Download and start", wait=6)            # the welcome screen; it also fetches the small AI model
    shot("home")
    add_todo("Milk")
    shot("todos")
    check(find("1 to-do open") is not None, "a to-do is added")


def back_works():
    print("\n2. Back")
    first = pid()
    tap("To-dos")
    tap("Add a to-do", wait=2)                   # with the cursor in a text box, and the keyboard put away
    back()
    check(front() and find("Search to-dos") is not None, "the first Back puts the keyboard away")
    back()
    check(front() and find("Playlists") is not None, "the next goes from To-dos to Home")
    shot("back-home")
    tap("Study")
    print("  on screen:", names()[:40])
    if check(tap("Notes", exact=False) and tap("New note"), "a new note opens"):
        shot("note")
        print("  on screen:", names()[:40])
        if tap("Camera", wait=6):
            top = sh("dumpsys activity activities | grep -m1 topResumedActivity")
            check("camera" in top.lower(), "Camera opens the phone's camera: " + top.strip()[-90:])
            shot("camera")
            for _ in range(3):
                if front():
                    break
                back()
        shot("note-after")
        for i in range(4):                       # keyboard, note, list, Home
            back()
            if not front():
                break
        shot("after-backs")
    # how Update now hands the download to Android, and the camera is told where to put a photo
    sh(f"echo shared > /data/data/{PKG}/cache/t.txt; chown $(stat -c %u:%g /data/data/{PKG}) /data/data/{PKG}/cache/t.txt; restorecon /data/data/{PKG}/cache/t.txt")
    for where in ("cache/t.txt", f"root/data/data/{PKG}/cache/t.txt"):
        got = sh(f"content read --uri content://{PKG}.qtprovider/{where} 2>&1").strip()
        check(got == "shared", f"a file can be handed to another app ({where.split('/')[0]}): {got[:160]}")
    open_again()
    tap("Home")
    back()
    check(not front(), "Back on Home leaves the app")
    check(pid() == first, "which carries on in the background")
    open_again()
    check(front() and pid() == first, "and comes back where it was")
    sh("cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural")
    time.sleep(3)
    tap("To-dos")
    sh("input swipe 2 1200 600 1200 120")
    time.sleep(2)
    check(front() and find("Playlists") is not None, "the Back gesture goes from To-dos to Home")
    shot("gesture")


def open_again():
    sh(f"am start -n {PKG}/org.qtproject.qt.android.bindings.QtActivity")
    time.sleep(3)


def music():
    print("\n3. Music")
    open_again()
    tap("Search")
    type_in("tone")
    print("  on screen:", names()[:40])
    shot("search")
    tap("Test tone", exact=False, wait=4)
    a = player()
    time.sleep(6)
    b = player()
    shot("playing")
    check(a[0] == 3 and b[0] == 3 and b[1] >= a[1], f"the song plays: {a} then {b}")
    if not b[0]:
        d = sh("dumpsys media_session")
        print("  ", d[:1500])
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
    print("\n4. The internet, over https")
    open_again()
    if "mInputShown=true" in sh("dumpsys input_method | grep mInputShown"):
        back()
    tap("Home")
    shot("before-settings")
    tap("Settings")
    print("  on screen:", names()[:60])
    tap("About")
    print("  on screen:", names()[:60])
    if not find("Check now"):
        tap("Check now", exact=False)
    tap("Check now", wait=8)
    seen = names()
    shot("about")
    print("  on screen:", seen[:60])
    check(any("newest" in t.lower() or "up to date" in t.lower() or "latest" in t.lower() for t in seen), "the update check gets an answer")
    log = adb("logcat", "-d", f"--pid={pid()}") if pid() else ""
    for line in [l for l in log.splitlines() if re.search(r" [EWF] |[Ss]sl|tls", l) and "Qt A11Y" not in l][-80:]:
        print("  log:", line[:220])
    check(not crashes(), "nothing crashed " + crashes())


for part in (setup, opens, back_works, music, internet, update):
    try:
        part()
    except Exception:
        check(False, f"{part.__name__}: the test itself stumbled\n{traceback.format_exc()}")
print("\n" + (f"{len(failures)} FAILED: " + "; ".join(failures) if failures else "all passed"))
sys.exit(1 if failures else 0)
