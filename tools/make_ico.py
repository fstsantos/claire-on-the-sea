#!/usr/bin/env python3
"""Empacota build/icon_<n>.png (gerados por tools/make_icon.gd) em icon.ico.

Uso, na raiz do projeto:  python3 tools/make_ico.py
"""
import struct
from pathlib import Path

SIZES = [256, 128, 64, 48, 32, 16]
root = Path(__file__).resolve().parent.parent
pngs = [(s, (root / "build" / f"icon_{s}.png").read_bytes()) for s in SIZES]
out = struct.pack("<HHH", 0, 1, len(pngs))
offset = 6 + 16 * len(pngs)
for s, data in pngs:
    out += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(data), offset)
    offset += len(data)
out += b"".join(d for _, d in pngs)
(root / "icon.ico").write_bytes(out)
print("icon.ico:", len(out), "bytes")
