#!/usr/bin/env python3
"""controllo_percorsi.py FILE... : fallisce se un APK o uno zip, anche annidato, contiene la cartella
personale, il nome utente o le cartelle di lavoro di chi compila. Cerca in UTF-8 e UTF-16.
Si lancia con `python3 -I`."""
import getpass
import io
import os
import re
import sys
import zipfile

# Spezzati, perché questo file finisce nello zip dei sorgenti che controlla.
FISSI = ["orca/" + "workspaces", "Documenti/" + "LeMieApp", "claude-" + "profiles", "agent-session-" + "attachments"]
UTENTE = getpass.getuser()
CASA = os.path.expanduser("~")


def schemi():
    testi = [CASA, UTENTE, "file://" + "/home/", *FISSI, *os.environ.get("ORTIX_ALTRI_PERCORSI", "").split()]
    return [(t, t.encode()) for t in testi] + [(t + " (UTF-16)", t.encode("utf-16-le")) for t in testi]


def controlla(nome, dati, trovati, conta):
    conta[0] += 1
    for etichetta, byte in SCHEMI:
        if byte in dati or byte in nome.encode():
            trovati.append((nome, etichetta))
    # anche lo schema generico: un percorso sotto /home di chiunque lavori qui
    for m in re.finditer(rb"/home/" + re.escape(UTENTE.encode()) + rb"[^\x00\s\"']*", dati):
        trovati.append((nome, m.group().decode(errors="replace")))
        break
    if dati[:2] == b"PK":
        try:
            with zipfile.ZipFile(io.BytesIO(dati)) as z:
                trovati.extend((nome, f"commento: {e}") for e, b in SCHEMI if b in z.comment)
                for voce in z.infolist():
                    if not voce.is_dir():
                        controlla(f"{nome}!{voce.filename}", z.read(voce), trovati, conta)
        except zipfile.BadZipFile:
            pass


SCHEMI = schemi()
trovati, conta = [], [0]
if len(sys.argv) < 2 or len(UTENTE) < 3:
    sys.exit("uso: controllo_percorsi.py FILE...")
for percorso in sys.argv[1:]:
    with open(percorso, "rb") as f:
        controlla(os.path.basename(percorso), f.read(), trovati, conta)
for nome, che in sorted(set(trovati)):
    print(f"{nome}: {che.replace(UTENTE, '<utente>')}")
print(f"{conta[0]} file controllati, {len(set(trovati))} percorsi trovati")
sys.exit(1 if trovati else 0)
