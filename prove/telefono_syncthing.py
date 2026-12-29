#!/usr/bin/env python3
"""Syncthing dentro l'emulatore di prova, con PC e Raspberry finti sul computer.

Usa solo l'emulatore indicato da ORTIX_SERIALE. Il telefono finto raggiunge gli altri con adb reverse,
quindi funziona anche senza rete nell'emulatore.
"""
import os
import re
import subprocess
import time
import xml.etree.ElementTree as ET
from cluster import BIN, ROOT, Node, reset

SERIAL = os.environ.get("ORTIX_SERIALE", "emulator-5590")
ADB = os.path.expanduser("~/Android/Sdk/platform-tools/adb")
SHARED = "/storage/emulated/0"
REMOTE = "/data/local/tmp/ortixfoto-st"
PKG = "it.ortix.foto"


def adb(*args, check=True, timeout=90):
    return subprocess.run([ADB, "-s", SERIAL, *args], check=check, capture_output=True, text=True,
                          timeout=timeout).stdout


def sh(cmd, check=True, timeout=90):
    return adb("shell", cmd, check=check, timeout=timeout)


class Phone(Node):
    """Stesse chiamate di Node, ma il processo gira nell'emulatore."""

    def __init__(self):
        super().__init__("telefono", tls=True)

    def install(self):
        self.generate()
        config = self.home / "config.xml"
        config.write_text(config.read_text().replace(f"127.0.0.1:{self.api_port}", "127.0.0.1:8384"))
        # Cartella sempre nuova: una prova precedente può averla lasciata con un altro utente.
        adb("root")
        adb("wait-for-device")
        sh(f"rm -rf {REMOTE}; mkdir -p {REMOTE}")
        adb("push", BIN, f"{REMOTE}/syncthing")
        adb("push", str(self.home), f"{REMOTE}/")
        sh(f"chmod 755 {REMOTE}/syncthing")
        adb("forward", f"tcp:{self.api_port}", "tcp:8384")

    def start(self):
        sh(f"cd {REMOTE} && (STNOUPGRADE=1 HOME={REMOTE} nohup ./syncthing serve --home={REMOTE}/home "
           f"--no-browser --no-restart > log.txt 2>&1 & echo $! > pid)")
        self.wait(lambda: self.get("system/ping"), "avvio nel telefono")

    def stop(self):
        sh(f"kill $(cat {REMOTE}/pid)", check=False)
        time.sleep(1.5)


def link_all(phone, others):
    ids = {n.name: n.id for n in [phone, *others]}
    for n in others:
        adb("reverse", f"tcp:{n.sync_port}", f"tcp:{n.sync_port}")
    for n in [phone, *others]:
        for m in [phone, *others]:
            if m is n:
                continue
            n.call("PUT", f"config/devices/{ids[m.name]}",
                   {"deviceID": ids[m.name], "name": m.name.capitalize(),
                    "addresses": [f"tcp://127.0.0.1:{m.sync_port}"]})
    return ids


def share_with(phone, others, folder, label, ids, **extra):
    members = [phone, *others]
    for n in members:
        path = f"{SHARED}/{label}" if n is phone else str(n.data / folder)
        if n is phone:
            sh(f"mkdir -p '{path}'")
        else:
            (n.data / folder).mkdir(parents=True, exist_ok=True)
        body = {"id": folder, "label": label, "path": path, "type": "sendreceive",
                "devices": [{"deviceID": ids[m.name]} for m in members],
                "fsWatcherEnabled": False, "rescanIntervalS": 3600}
        body.update(extra.get(n.name, {}))
        n.call("PUT", f"config/folders/{folder}", body)
