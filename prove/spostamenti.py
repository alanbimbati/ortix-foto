#!/usr/bin/env python3
"""Sposta o copia foto finte nell'emulatore e scrive quali finestre compaiono.

  spostamenti.py ALBUM sposta|copia QUANTE DESTINAZIONE [scheda] [no=TESTO]

ALBUM e DESTINAZIONE sono i nomi mostrati dall'app; una destinazione con «+» davanti è un album nuovo,
con «scheda» sulla scheda SD. «no=TESTO» annulla la finestra che contiene TESTO.
Con ORTIX_FOTO=PREFISSO salva una schermata di ogni finestra.
"""
import os
import subprocess
import sys
import time

from ui import ADB, find, nodes, sh, tap, wait

SI = ("SPOSTA", "CONTINUA", "Continua", "CONSENTI", "Consenti", "OK", "USA QUESTA CARTELLA")
ATTESA = 5


def finestra():
    testi = [t for t, _ in nodes()]
    fuoco = sh("dumpsys window | grep mCurrentFocus").split("/")[0].split()[-1]
    return fuoco, testi


def tocca_album(nome):
    # il riquadro può risultare largo quanto lo schermo: si tocca la sua copertina, a sinistra
    x, y, _, _ = find(nome)
    sh(f"input tap {x + 170} {y + 150}")


def album(nome):
    # si riparte sempre da capo: così si vede anche che cosa resta ricordato dopo il riavvio
    sh("am force-stop it.ortix.foto; monkey -p it.ortix.foto -c android.intent.category.LAUNCHER 1")
    wait("Apri il menu di navigazione")
    wait("Preferiti")
    sh("input tap 928 2120")
    time.sleep(1.5)
    wait(nome)
    tocca_album(nome)
    wait("Collezione")
    time.sleep(.5)


def seleziona(quante):
    # sotto la prima intestazione, che dice il mese
    sotto = next(b[3] for t, b in nodes() if b[0] == 0 and b[2] == 1080 and 200 < b[1] < 700)
    celle = [(133 + 262 * (i % 4), sotto + 130 + 264 * (i // 4)) for i in range(quante)]
    x, y = celle[0]
    sh(f"input swipe {x} {y} {x} {y} 800")
    time.sleep(.5)
    for x, y in celle[1:]:
        sh(f"input tap {x} {y}")
    wait(f"{quante} element")


def tap_menu():
    # due pulsanti hanno lo stesso nome: serve quello in basso
    x1, y1, x2, y2 = [b for t, b in nodes() if t == "Mostra il menu"][-1]
    sh(f"input tap {(x1 + x2) // 2} {(y1 + y2) // 2}")


def main():
    origine, che, quante, meta, *altro = sys.argv[1:]
    no = next((a[3:] for a in altro if a.startswith("no=")), None)
    foto = os.environ.get("ORTIX_FOTO")
    album(origine)
    seleziona(int(quante))
    if che == "sposta":
        tap("Sposta nell’album")
    else:
        tap_menu()
        wait("Copia nell’album")
        tap("Copia nell’album")
    time.sleep(1)
    if meta.startswith("+"):
        tap("Crea album")
        time.sleep(1)
        if "scheda" in altro:
            tap("/storage/0000-0000")
        tap("[android.widget.EditText]")
        time.sleep(.8)
        sh(f"input text {meta[1:]}")
        time.sleep(.5)
        tap("CREA")
    else:
        wait(meta)
        tocca_album(meta)
    viste, ultima, fine = [], None, time.time() + ATTESA
    while time.time() < fine:
        fuoco, testi = finestra()
        si = next((b for b in SI if b in testi), None)
        if not si or (fuoco, testi) == ultima:
            time.sleep(.2)
            continue
        ultima = (fuoco, testi)
        corpo = " | ".join(t for t in testi if len(t) > 25)
        viste.append(fuoco)
        print(f"  {len(viste)}. [{fuoco}] {corpo}")
        if foto:
            with open(f"{foto}{len(viste)}.png", "wb") as f:
                subprocess.run([*ADB, "exec-out", "screencap", "-p"], stdout=f, check=True)
        if no and no in corpo:
            tap(next(b for b in ("ANNULLA", "NO, GRAZIE", "No, grazie", "RIFIUTA", "Rifiuta") if b in testi))
        else:
            tap(si)
        fine = time.time() + ATTESA
    print(f"{che} {quante} da {origine} a {meta}{' (scheda)' if 'scheda' in altro else ''}: finestre {len(viste)}")


main()
