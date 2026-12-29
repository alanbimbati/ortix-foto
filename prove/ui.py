#!/usr/bin/env python3
"""Comandi per l'interfaccia dell'emulatore: testi | tocca TESTO | tieni TESTO | foto FILE | aspetta TESTO"""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ADB = ["adb", "-s", "emulator-5590"]


def sh(c):
    return subprocess.run([*ADB, "shell", c], capture_output=True, text=True, timeout=60).stdout


def nodes():
    for _ in range(6):
        out = sh("uiautomator dump /data/local/tmp/ui.xml >/dev/null 2>&1; cat /data/local/tmp/ui.xml; rm -f /data/local/tmp/ui.xml")
        if out.startswith("<?xml"):
            break
        time.sleep(.5)
    else:
        raise SystemExit("Interfaccia non leggibile")
    res = []
    for n in ET.fromstring(out).iter("node"):
        t = n.get("text") or n.get("content-desc")
        if t:
            res.append((t, [int(v) for v in re.findall(r"\d+", n.get("bounds"))]))
        elif n.get("checkable") == "true" or n.get("class", "").endswith("EditText"):
            res.append((f"[{n.get('class')}]", [int(v) for v in re.findall(r"\d+", n.get("bounds"))]))
    return res


def find(text):
    ns = nodes()
    return next((b for t, b in ns if t == text), None) or next((b for t, b in ns if text.lower() in t.lower()), None)


def tap(text, ms=0):
    b = find(text)
    if not b:
        raise SystemExit(f"Non trovo «{text}» in {[t for t, _ in nodes()]}")
    x, y = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2
    sh(f"input swipe {x} {y} {x} {y} {ms}" if ms else f"input tap {x} {y}")


def wait(text, secs=30):
    end = time.time() + secs
    while time.time() < end:
        if find(text):
            return
        time.sleep(.3)
    raise SystemExit(f"Non compare «{text}» in {[t for t, _ in nodes()]}")


if __name__ == "__main__":
    cmd, *a = sys.argv[1:]
    if cmd == "testi":
        for t, b in nodes():
            print(b, repr(t))
    elif cmd == "tocca":
        for t in a:
            wait(t, 8)
            tap(t)
            time.sleep(.8)
    elif cmd == "tieni":
        tap(a[0], 900)
    elif cmd == "aspetta":
        wait(a[0])
    elif cmd == "foto":
        with open(a[0], "wb") as f:
            subprocess.run([*ADB, "exec-out", "screencap", "-p"], stdout=f, check=True)
