#!/usr/bin/env python3
"""Prova il cliente Kotlin contro un Syncthing vero e isolato (ORTIX_SYNCTHING sceglie la versione)."""
import os
import subprocess
import sys

from cluster import Node, key, link, reset, share

QUI = os.path.dirname(os.path.abspath(__file__))

reset()
nodi = [Node("telefono", tls=True), Node("pc"), Node("raspberry")]
try:
    for n in nodi:
        n.start()
    ids = link(nodi)
    share(nodi, "prova", "Prova", ids)
    (nodi[0].data / "prova" / "con spazi & più.txt").write_text("ciao")
    nodi[0].scan("prova")
    Node.wait(lambda: len(nodi[0].file("prova", "con spazi & più.txt").get("availability") or []) == 2, "copie", 60)
    print("Syncthing", nodi[0].get("system/version")["version"], flush=True)
    env = dict(os.environ, ORTIX_API=f"https://127.0.0.1:{nodi[0].api_port}", ORTIX_KEY=key("telefono"))
    # variabili d'ambiente nuove: serve un'esecuzione vera, non quella in memoria
    esito = subprocess.run([f"{QUI}/pesante.sh", "./gradlew", "-Pdev.flutter=1", ":app:testDebugUnitTest", "--rerun",
                            "--tests", "*SyncthingVeroTest*"], cwd=f"{QUI}/../android", env=env)
finally:
    for n in nodi:
        n.stop()
sys.exit(esito.returncode)
