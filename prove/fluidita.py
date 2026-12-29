#!/usr/bin/env python3
"""fluidita.py PACCHETTO: scorre la raccolta e conta i fotogrammi arrivati allo schermo (SurfaceFlinger).
Serve a confrontare due app sullo stesso emulatore: con grafica software i valori assoluti non valgono per un telefono."""
import subprocess, sys, time
P = sys.argv[1]; A = ["adb", "-s", "emulator-5590", "shell"]
sh = lambda *a: subprocess.run([*A, *a], capture_output=True, text=True).stdout
sh("am", "start", "-W", "-n", f"{P}/deckers.thibault.aves.MainActivity"); time.sleep(4)
strato = [r for r in sh("dumpsys SurfaceFlinger --list").splitlines() if P in r and "SurfaceView" in r and "BLAST" in r]
nome = strato[-1].split("RequestedLayerState{")[-1].split(" parentId")[0].strip()
tempi = set()
def raccogli():
    for r in sh(f"dumpsys SurfaceFlinger --latency '{nome}'").splitlines()[1:]:
        v = r.split()
        if len(v) == 3 and 0 < int(v[1]) < 1 << 62: tempi.add(int(v[1]))
sh(f"dumpsys SurfaceFlinger --latency-clear '{nome}'")
for i in range(14):
    sh("input swipe 540 1800 540 500 150" if i < 7 else "input swipe 540 700 540 1900 150"); time.sleep(.5); raccogli()
t = sorted(tempi); passi = sorted((b - a) / 1e6 for a, b in zip(t, t[1:]) if b - a < 400e6)  # le pause fra i gesti non contano
if not passi: sys.exit(f"nessun fotogramma letto da {nome!r}")
q = lambda x: passi[int(len(passi) * x)]
print(f"{P}: {len(t)} fotogrammi, intervallo mediano {q(.5):.1f} ms, 90% {q(.9):.1f} ms, 99% {q(.99):.1f} ms, oltre 33 ms {100 * sum(p > 33.5 for p in passi) / len(passi):.1f}%")
