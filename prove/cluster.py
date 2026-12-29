#!/usr/bin/env python3
"""Istanze Syncthing di prova, isolate dal Syncthing vero di questo PC.

Ogni istanza ha cartella di configurazione, porta API e porta di sincronizzazione proprie.
Scoperta locale e globale, relay, NAT, aggiornamenti e statistiche sono spenti.
I processi si fermano solo per PID (mai per nome: sul PC gira anche un Syncthing vero).

  cluster.py start [nomi]   cluster.py stop [nomi]   cluster.py env
"""
import json
import os
import re
import shutil
import signal
import ssl
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(os.environ.get("ORTIX_PROVE", "/tmp/ortixfoto-prove"))
BIN = os.environ.get("ORTIX_SYNCTHING", str(Path.home() / ".cache/ortixfile-src/bin/syncthing-2.2.0"))
PORTS = {"telefono": (28501, 22501), "pc": (28502, 22502), "raspberry": (28503, 22503), "portatile": (28504, 22504)}


def key(name):
    return f"chiave-di-prova-{name}"


class Node:
    def __init__(self, name, tls=False):
        self.name, self.tls = name, tls
        self.api_port, self.sync_port = PORTS[name]
        self.home = ROOT / name / "home"
        self.data = ROOT / name / "dati"
        self.pidfile = ROOT / name / "pid"

    def generate(self):
        if (self.home / "config.xml").exists():
            return
        self.data.mkdir(parents=True, exist_ok=True)
        subprocess.run([BIN, "generate", f"--home={self.home}", "--no-port-probing"],
                       check=True, capture_output=True)
        path = self.home / "config.xml"
        tree = ET.parse(path)
        root = tree.getroot()
        for folder in root.findall("folder"):
            root.remove(folder)
        gui = root.find("gui")
        gui.set("tls", "true" if self.tls else "false")
        gui.find("address").text = f"127.0.0.1:{self.api_port}"
        gui.find("apikey").text = key(self.name)
        opts = root.find("options")
        for old in opts.findall("listenAddress"):
            opts.remove(old)
        ET.SubElement(opts, "listenAddress").text = f"tcp://127.0.0.1:{self.sync_port}"
        for tag, value in {"globalAnnounceEnabled": "false", "localAnnounceEnabled": "false",
                           "relaysEnabled": "false", "natEnabled": "false", "urAccepted": "-1",
                           "autoUpgradeIntervalH": "0", "crashReportingEnabled": "false",
                           "startBrowser": "false", "reconnectionIntervalS": "3"}.items():
            node = opts.find(tag)
            if node is None:
                node = ET.SubElement(opts, tag)
            node.text = value
        tree.write(path)

    @property
    def id(self):
        out = subprocess.run([BIN, "device-id", f"--home={self.home}"], capture_output=True, text=True, check=True)
        return re.search(r"[A-Z2-7]{7}(-[A-Z2-7]{7}){7}", out.stdout).group(0)

    def start(self):
        self.generate()
        log = open(ROOT / self.name / "log.txt", "ab")
        env = dict(os.environ, STNOUPGRADE="1", STNODEFAULTFOLDER="1")
        proc = subprocess.Popen([BIN, "serve", f"--home={self.home}", "--no-browser", "--no-restart"],
                                stdout=log, stderr=log, env=env, start_new_session=True)
        self.pidfile.write_text(str(proc.pid))
        self.wait(lambda: self.get("system/ping"), "avvio")

    def stop(self):
        if not self.pidfile.exists():
            return
        pid = int(self.pidfile.read_text())
        try:
            cmd = Path(f"/proc/{pid}/cmdline").read_bytes().decode()
            if str(self.home) in cmd:
                os.kill(pid, signal.SIGTERM)
                for _ in range(100):
                    if not Path(f"/proc/{pid}").exists() or "Z" in Path(f"/proc/{pid}/stat").read_text().split(")")[1][:3]:
                        break
                    time.sleep(0.1)
        except FileNotFoundError:
            pass
        self.pidfile.unlink()

    def call(self, method, path, body=None, **query):
        url = f"{'https' if self.tls else 'http'}://127.0.0.1:{self.api_port}/rest/{path}"
        if query:
            url += "?" + urllib.parse.urlencode(query)
        data = None if body is None else json.dumps(body).encode()
        req = urllib.request.Request(url, data=data, method=method, headers={"X-API-Key": key(self.name)})
        ctx = ssl._create_unverified_context() if self.tls else None
        with urllib.request.urlopen(req, timeout=20, context=ctx) as res:
            raw = res.read()
        return json.loads(raw) if raw.strip() else None

    def get(self, path, **query):
        return self.call("GET", path, **query)

    def file(self, folder, name):
        try:
            return self.get("db/file", folder=folder, file=name)
        except urllib.error.HTTPError as err:
            return {"http": err.code}

    def need(self, folder, device):
        return sorted(f["name"] for f in self.get("db/remoteneed", folder=folder, device=device)["files"] or [])

    def scan(self, folder):
        self.call("POST", "db/scan", folder=folder)

    @staticmethod
    def wait(check, what, seconds=30):
        end = time.time() + seconds
        while time.time() < end:
            try:
                if check():
                    return
            except (OSError, urllib.error.URLError):
                pass
            time.sleep(0.2)
        raise TimeoutError(f"Scaduto il tempo: {what}")


def link(nodes, addresses=None):
    """Fa conoscere tra loro i nodi avviati."""
    ids = {n.name: n.id for n in nodes}
    for n in nodes:
        for other in nodes:
            if other is not n:
                addr = (addresses or {}).get((n.name, other.name), f"tcp://127.0.0.1:{other.sync_port}")
                n.call("PUT", f"config/devices/{ids[other.name]}",
                       {"deviceID": ids[other.name], "name": other.name.capitalize(), "addresses": [addr]})
    return ids


def share(nodes, folder, label, ids, **per_node):
    for n in nodes:
        path = n.data / folder
        path.mkdir(parents=True, exist_ok=True)
        body = {"id": folder, "label": label, "path": str(path), "type": "sendreceive",
                "devices": [{"deviceID": ids[m.name]} for m in nodes], "fsWatcherEnabled": False,
                "rescanIntervalS": 3600}
        body.update(per_node.get(n.name, {}))
        n.call("PUT", f"config/folders/{folder}", body)


def reset():
    for name in PORTS:
        Node(name).stop()
    if ROOT.exists():
        shutil.rmtree(ROOT)
    ROOT.mkdir(parents=True)


if __name__ == "__main__":
    action, names = sys.argv[1], sys.argv[2:] or list(PORTS)
    for name in names:
        node = Node(name)
        if action == "start":
            node.start()
        elif action == "stop":
            node.stop()
        elif action == "env":
            print(name, node.api_port, key(name))
