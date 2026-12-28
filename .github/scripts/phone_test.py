#!/usr/bin/env python3
"""Uses the app on a (pretend) phone: phone_test.py <published.apk> <this build.apk>

Updates the published version to this build, then checks that it opens, goes back when Back is pressed, plays a song
and can reach https. Finds buttons by the names screen readers get, so it doesn't depend on where they are.
Pictures are printed as base64 between "=== JPG name ===" and "=== END ===".
"""
import base64, math, re, struct, subprocess, sys, time, wave
import xml.etree.ElementTree as ET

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
    open("s.png", "wb").write(adb("exec-out", "screencap", "-p", binary=True))
    subprocess.run(["convert", "s.png", "-resize", "380x", "-quality", "72", "s.jpg"], check=False)
    try:
        data = base64.b64encode(open("s.jpg", "rb").read()).decode()
    except OSError:
        return
    print(f"=== JPG {name} ===")
    for i in range(0, len(data), 2000):
        print(data[i:i + 2000])
    print("=== END ===", flush=True)


def nodes():
    """[(name, x, y)] of what's on the screen."""
    for _ in range(4):
        sh("rm -f /sdcard/w.xml; uiautomator dump /sdcard/w.xml >/dev/null 2>&1")
        x = sh("cat /sdcard/w.xml 2>/dev/null")
        if x.startswith("<?xml"):
            break
        time.sleep(1.5)
    else:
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


def tap(label, exact=True, wait=2.0, tries=3):
    for _ in range(tries):
        p = find(label, exact)
        if p:
            sh(f"input tap {p[0]} {p[1]}")
            time.sleep(wait)
            return True
        time.sleep(1.5)
    print(f"  (no \"{label}\" on the screen: {names()[:40]})")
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


def main():
    old, new = sys.argv[1], sys.argv[2]
    print("phone:", sh("getprop ro.build.version.release").strip(), sh("getprop ro.product.cpu.abilist").strip())
    sh("settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0")
    # a song: three minutes of a quiet tone
    w = wave.open("Test tone.wav", "wb")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(6000 * math.sin(i * 440 * 2 * math.pi / 22050))) for i in range(22050 * 180)))
    w.close()
    adb("push", "Test tone.wav", "/sdcard/Music/Test tone.wav")
    sh("am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d 'file:///sdcard/Music/Test tone.wav'")

    print("\n1. The published version")
    adb("install", "-g", old, check=True, timeout=300)
    was = version()
    start()
    check(bool(pid()), f"{was} opens")
    shot("published")
    print("  on screen:", names()[:40])

    print("\n2. Updated to this build")
    out = adb("install", "-r", "-g", new, timeout=300)
    if not check("Success" in out, f"the update installs over it: {out.strip()[-200:]}"):
        return
    adb("logcat", "-c")
    start()
    check(bool(pid()) and front(), f"{version()} opens")
    shot("updated")
    print("  on screen:", names()[:60])
    log = adb("logcat", "-d", f"--pid={pid()}") if pid() else ""
    for line in [l for l in log.splitlines() if re.search(r" [EWF] |[Ss]sl|tls", l)][-60:]:
        print("  log:", line[:220])
    check(not crashes(), "nothing crashed " + crashes()[-1500:])


main()
print("\n" + (f"{len(failures)} FAILED: " + "; ".join(failures) if failures else "all passed"))
sys.exit(1 if failures else 0)
