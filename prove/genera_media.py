#!/usr/bin/env python3
"""Crea foto e video finti, con EXIF, per le prove sull'emulatore. Uso: genera_media.py CARTELLA [quante]

telefono/ è la memoria interna, sd/ la scheda. Le foto FUORI non devono mai comparire nell'app.
"""
import pathlib
import struct
import subprocess
import sys
from datetime import datetime, timedelta

OUT = pathlib.Path(sys.argv[1])
N = int(sys.argv[2]) if len(sys.argv) > 2 else 3200


def exif(when, orientation=1, gps=None):
    """APP1 minimo, big endian: marca, modello, orientamento, descrizione, date, esposizione, GPS."""
    data = b""
    base = 8

    def ascii_(t):
        return t.encode() + b"\0"

    def ifd(entries, start):
        nonlocal data
        body, extra = b"", b""
        offset = start + 2 + 12 * len(entries) + 4
        for tag, kind, count, value in entries:
            if len(value) <= 4:
                body += struct.pack(">HHI", tag, kind, count) + value.ljust(4, b"\0")
            else:
                body += struct.pack(">HHII", tag, kind, count, offset + len(extra))
                extra += value + (b"\0" if len(value) % 2 else b"")
        return struct.pack(">H", len(entries)) + body + b"\0\0\0\0" + extra

    d = ascii_(when.strftime("%Y:%m:%d %H:%M:%S"))
    short = lambda v: struct.pack(">H", v)
    rat = lambda *v: b"".join(struct.pack(">II", a, b) for a, b in v)
    sub = [(0x829A, 5, 1, rat((1, 125))), (0x829D, 5, 1, rat((18, 10))), (0x8827, 3, 1, short(100)),
           (0x9003, 2, len(d), d), (0x9004, 2, len(d), d), (0x920A, 5, 1, rat((45, 10)))]
    make, model, desc = ascii_("OrtixProva"), ascii_("Finta 1"), ascii_("foto finta")

    def main(sub_off, gps_off):
        e = [(0x010E, 2, len(desc), desc), (0x010F, 2, len(make), make), (0x0110, 2, len(model), model),
             (0x0112, 3, 1, short(orientation)), (0x0132, 2, len(d), d),
             (0x8769, 4, 1, struct.pack(">I", sub_off))]
        if gps:
            e.append((0x8825, 4, 1, struct.pack(">I", gps_off)))
        return e

    size = len(ifd(main(0, 0), base))
    s = ifd(sub, base + size)
    g = b""
    if gps:
        dms = lambda v: rat((int(v), 1), (int(v * 60 % 60), 1), (int(v * 360000 % 6000), 100))
        g = ifd([(1, 2, 2, b"N\0"), (2, 5, 3, dms(gps[0])), (3, 2, 2, b"E\0"), (4, 5, 3, dms(gps[1]))],
                base + size + len(s))
    tiff = b"MM\0*" + struct.pack(">I", base) + ifd(main(base + size, base + size + len(s)), base) + s + g
    app1 = b"Exif\0\0" + tiff
    return b"\xff\xe1" + struct.pack(">H", len(app1) + 2) + app1


def put(path, frame, when, **kw):
    path = OUT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(frame[:2] + exif(when, **kw) + frame[2:])


def ff(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


def main():
    raw = OUT / "grezze"
    raw.mkdir(parents=True, exist_ok=True)
    ff("-f", "lavfi", "-i", "testsrc2=s=1600x1200:r=25", "-vf", "hue=h=n*3", "-frames:v", str(N), "-q:v", "9",
       str(raw / "%05d.jpg"))
    ff("-f", "lavfi", "-i", "mandelbrot=s=4000x3000:r=5", "-frames:v", "12", "-q:v", "3", str(raw / "grande%02d.jpg"))
    start = datetime(2026, 12, 20, 18, 0)
    for i, f in enumerate(sorted(raw.glob("0*.jpg"))):
        when = start - timedelta(hours=7 * i)
        folder = ("telefono/DCIM/Camera", "telefono/DCIM/Camera", "telefono/DCIM/Camera", "telefono/Pictures/Screenshots",
                  "telefono/DCIM/Viaggi/Praga")[i % 5]
        put(f"{folder}/IMG_{when:%Y%m%d_%H%M%S}.jpg", f.read_bytes(), when,
            orientation=6 if i % 50 == 7 else 1, gps=(45.4642, 9.19) if i % 10 == 0 else None)
    big = [f.read_bytes() for f in sorted(raw.glob("grande*.jpg"))]
    now = datetime(2026, 12, 24, 10, 0)
    for i, b in enumerate(big[:8]):
        put(f"telefono/DCIM/Camera/GRANDE_{i}.jpg", b, now - timedelta(minutes=i), gps=(45.4642, 9.19))
    for i in range(3):
        put(f"sd/DCIM/Camera/SD_{i}.jpg", big[8], now - timedelta(days=1, minutes=i))
    put("sd/Pictures/SD_P.jpg", big[9], now)
    # Questi non devono comparire.
    for p in ("telefono/Download/FUORI_1.jpg", "telefono/WhatsApp/Media/FUORI_2.jpg", "telefono/FUORI_3.jpg",
              "telefono/DCIM/.stversions/Camera/FUORI_4~20261201-100000.jpg",
              "telefono/DCIM/Camera/~syncthing~FUORI_5.jpg.tmp.jpg", "telefono/DCIM/Camera/.syncthing.FUORI_6.jpg.tmp",
              "telefono/DCIMfinta/FUORI_7.jpg", "telefono/Documents/DCIM/FUORI_8.jpg",
              "sd/Download/FUORI_9.jpg", "sd/FUORI_10.jpg"):
        put(p, big[10], now)
    for name, size, secs in (("VID_verticale", "720x1280", 8), ("VID_orizzontale", "1920x1080", 12)):
        (OUT / "telefono/DCIM/Camera").mkdir(parents=True, exist_ok=True)
        ff("-f", "lavfi", "-i", f"testsrc2=s={size}:r=30", "-f", "lavfi", "-i", "sine=440", "-t", str(secs),
           "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac",
           "-metadata", "creation_time=2026-12-22T09:00:00Z", str(OUT / f"telefono/DCIM/Camera/{name}.mp4"))
    ff("-f", "lavfi", "-i", "testsrc2=s=640x480:r=30", "-t", "3", "-pix_fmt", "yuv420p",
       str(OUT / "telefono/Download/FUORI_video.mp4"))
    subprocess.run(["rm", "-r", str(raw)], check=True)


if __name__ == "__main__":
    main()
