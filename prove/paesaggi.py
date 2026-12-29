#!/usr/bin/env python3
"""Foto finte presentabili, per le schermate: paesaggi disegnati a caso, con EXIF. Uso: paesaggi.py CARTELLA [quante] (serve Pillow)"""
import io
import math
import pathlib
import random
import sys
from datetime import datetime, timedelta

from PIL import Image, ImageDraw, ImageFilter

from genera_media import exif

CIELI = [("#1b2a6b", "#f59e6c"), ("#3b82c4", "#e6f1fa"), ("#2c1a4d", "#e76f7a"), ("#0e1b33", "#3c5a8a"),
         ("#6fb1e0", "#fdf3d8"), ("#f2a65a", "#fbe3b0"), ("#8aa4b8", "#e8edf0")]
TERRE = [("#6a7fa0", "#1f3b2c"), ("#8c7aa8", "#2a1f3d"), ("#7fa88c", "#1f5a34"), ("#c98f6b", "#5a2e1c"), ("#7c98b3", "#17324d")]


def rgb(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def misto(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(rgb(a), rgb(b)))


def paesaggio(r, w, h):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    alto, basso = r.choice(CIELI)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=misto(alto, basso, min(1, y / h * 1.5)))
    x, y, raggio = r.uniform(.15, .85) * w, r.uniform(.12, .4) * h, r.uniform(.04, .08) * w
    d.ellipse([x - raggio, y - raggio, x + raggio, y + raggio], fill=(255, 246, 220))
    lontano, vicino = r.choice(TERRE)
    piani = r.randint(3, 5)
    for i in range(piani):
        fasi = [(r.uniform(1, 9), r.uniform(0, 6.3), r.uniform(.2, 1)) for _ in range(6)]
        base, ampiezza = h * (.45 + .45 * i / piani), h * .09
        punti = [(px, base + ampiezza * sum(a * math.sin(f * px / w * 6.3 + s) / (1 + f / 3) for f, s, a in fasi)) for px in range(0, w + 8, 8)]
        d.polygon([(0, h), *punti, (w, h)], fill=misto(lontano, vicino, i / (piani - 1)))
    return im.filter(ImageFilter.GaussianBlur(1))


def main():
    out, quante, r = pathlib.Path(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 60, random.Random(7)
    adesso = datetime(2026, 12, 24, 17, 0)
    for i in range(quante):
        w, h = (1600, 1200) if i % 4 else (1200, 1600)
        quando = adesso - timedelta(hours=9 * i, minutes=r.randint(0, 59))
        cartella = "telefono/DCIM/Camera" if i % 6 else "telefono/Pictures/Montagna"
        b = io.BytesIO()
        paesaggio(r, w, h).save(b, "JPEG", quality=88)
        dati = b.getvalue()
        p = out / cartella / f"IMG_{quando:%Y%m%d_%H%M%S}.jpg"
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(dati[:2] + exif(quando, gps=(46.4102, 11.8440)) + dati[2:])


main()
