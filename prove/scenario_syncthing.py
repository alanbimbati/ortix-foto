#!/usr/bin/env python3
"""Prepara nell'emulatore DCIM condivisa con due computer finti: copiata, ignorata, modificata, solo qui.

  scenario_syncthing.py avvia | ferma      (ORTIX_SYNCTHING sceglie la versione di Syncthing)
"""
import sys
import time

from cluster import ROOT, Node, key, reset
from telefono_syncthing import SHARED, Phone, adb, link_all, sh, share_with

phone, pc, rasp = Phone(), Node("pc"), Node("raspberry")


def availability(f):
    try:
        return len(phone.file("foto", f).get("availability") or [])
    except Exception:
        return 0


def avvia():
    reset()
    phone.install()
    for n in (pc, rasp, phone):
        n.start()
    ids = link_all(phone, [pc, rasp])
    files = [f for f in sh(f"ls {SHARED}/DCIM/Camera").split() if "syncthing" not in f]
    sh(f"echo 'Camera/{files[1]}' > {SHARED}/DCIM/.stignore")
    for n in (pc, rasp):
        (n.data / "foto").mkdir(parents=True, exist_ok=True)
    share_with(phone, [pc, rasp], "foto", "DCIM", ids)
    phone.scan("foto")
    Node.wait(lambda: availability(f"Camera/{files[-1]}") == 2 and availability(f"Camera/{files[0]}") == 2, "copie", 100)
    print("Syncthing", phone.get("system/version")["version"], "| ignorato:", files[1], "| chiave:", key("telefono"))


def ferma():
    phone.stop()
    pc.stop()
    rasp.stop()


if __name__ == "__main__":
    {"avvia": avvia, "ferma": ferma}[sys.argv[1]]()
