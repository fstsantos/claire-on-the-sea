#!/usr/bin/env python3
"""Gera a fonte "Clarigrafia" (.ttf) a partir da amostra tools/fonte_amostra.png.

Cada letra, algarismo e sinal da amostra vira um glifo: as manchas de tinta são
separadas, juntadas por caractere, ampliadas 8x (com suavização) e vetorizadas com
potrace. O que a amostra não tem e o jogo usa é montado com peças da própria
amostra: o "pingo" inclinado do i vira o acento agudo (espelhado, o grave; os dois
juntos, o circunflexo), a vírgula e o ponto do ";" viram , . : ; ' " · e a cedilha,
o rabo do Q vira o hífen e o travessão, e o W são dois V. Só o til, os parênteses,
a barra e o % são desenhados por código, com uma pena chata.

Fora do Godot; precisa de pillow, numpy, fonttools e potracer:
    python3 -m venv /tmp/fontenv
    /tmp/fontenv/bin/pip install pillow numpy fonttools potracer
    /tmp/fontenv/bin/python tools/make_font.py
"""
import math
import unicodedata
from collections import deque
from pathlib import Path

import numpy as np
import potrace
from fontTools.agl import UV2AGL
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "fonte_amostra.png"
OUT = ROOT / "ui" / "fonts" / "Clarigrafia.ttf"  # usada pelos textos do jogo (ui/text_style.gd)
FAMILY = "Clarigrafia"
PS_NAME = "Clarigrafia-Regular"

F = 8             # ampliação antes de vetorizar
U = 16            # unidades da fonte por pixel da amostra (1000 por eme)
CAP_SCALE = 1.3   # na amostra as maiúsculas têm a altura do x; na fonte ficam maiores
SB = 35           # espaço de cada lado do corpo da letra (unidades)
GAP = 2.5         # vão entre a letra e o acento (pixels da amostra)
INK_T = 0.35      # o que conta como tinta ao separar as manchas

# Manchas de tinta (numeradas por label(), varrendo linha a linha) de cada caractere.
# Fileiras: 1-3 maiúsculas, 4-6 minúsculas e sinais, 7 algarismos.
SAMPLE = {
    "A": (1, [7, 12]), "B": (1, [3]), "C": (1, [1]), "D": (1, [8]), "E": (1, [9]),
    "F": (1, [4]), "G": (1, [5, 10, 11]), "H": (1, [6]), "I": (1, [2]),
    "J": (2, [19, 22]), "K": (2, [14]), "L": (2, [15]), "M": (2, [13]), "N": (2, [16]),
    "O": (2, [17]), "P": (2, [18]),
    "Q": (3, [26, 33]), "R": (3, [29]), "S": (3, [25]), "T": (3, [30]), "U": (3, [28]),
    "V": (3, [20, 23]), "X": (3, [27, 31]), "Y": (3, [21]), "Z": (3, [24]),
    "a": (4, [40]), "b": (4, [35]), "c": (4, [41]), "d": (4, [34]), "e": (4, [42]),
    "f": (4, [32, 48]), "g": (4, [39]), "h": (4, [36]), "i": (4, [38, 44]),
    "j": (4, [37, 43, 47]),
    "k": (5, [45, 46]), "l": (5, [49]), "m": (5, [57]), "n": (5, [51]), "o": (5, [52]),
    "p": (5, [53]), "q": (5, [54, 58]), "r": (5, [55]), "s": (5, [56]), "t": (5, [50]),
    "u": (6, [68]), "v": (6, [61]), "w": (6, [59]), "x": (6, [69]), "y": (6, [70]),
    "z": (6, [67]),
    "?": (6, [64, 72]), "!": (6, [66]), "&": (6, [60, 63, 65, 73, 74]),
    "0": (7, [85]), "1": (7, [80]), "2": (7, [81]), "3": (7, [82, 87, 88, 89]),
    "4": (7, [78]), "5": (7, [83, 90]), "6": (7, [76, 77, 86]), "7": (7, [79]),
    "8": (7, [75]), "9": (7, [84]),
}
# Peças avulsas para montar o que falta.
PARTS = {
    "virgula": [62], "ponto": [71], "traco": [33], "agudo": [38],
    "i_sem_pingo": [44], "V_sem_gancho": [23],
}
N_MANCHAS = 90
# Fios de cabelo que a resolução da amostra apagou e que fazem falta para ler a letra:
# o 6 sem o fio entre a haste e o bojo parece um "ó" (pontos em pixels da amostra).
BRIDGES = {"6": [(190.0, 398.3), (188.9, 400.5), (187.4, 402.8)]}
# Glifos de referência para achar a linha de base e o topo de cada fileira.
REF = {1: "ABCDEFHI", 2: "LMOP", 3: "STUXZ", 4: "ace", 5: "orst", 6: "uxz", 7: "0124"}


# ---------------------------------------------------------------- tinta e manchas
def load_ink(path):
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im).astype(np.float32) / 255.0
    return (1.0 - a[..., :3].mean(axis=2)) * a[..., 3]


def label(ink):
    mask = ink > INK_T
    H, W = mask.shape
    lab = np.zeros((H, W), np.int32)
    n = 0
    for y in range(H):
        for x in range(W):
            if mask[y, x] and not lab[y, x]:
                n += 1
                q = deque([(y, x)])
                lab[y, x] = n
                while q:
                    cy, cx = q.popleft()
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            yy, xx = cy + dy, cx + dx
                            if 0 <= yy < H and 0 <= xx < W and mask[yy, xx] and not lab[yy, xx]:
                                lab[yy, xx] = n
                                q.append((yy, xx))
    # a borda clara (antisserrilhado) fica com a mancha vizinha
    faint = ink > 0.03
    for _ in range(3):
        pad = np.pad(lab, 1)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nb = pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W]
                take = faint & (lab == 0) & (nb > 0)
                lab[take] = nb[take]
    return lab, n


# ---------------------------------------------------------------- vetorização
def bez(p0, c1, c2, p1, t):
    u = 1 - t
    return (u**3 * p0[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t**3 * p1[0],
            u**3 * p0[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t**3 * p1[1])


def polygon(cont):
    pts = []
    for s in cont:
        if len(s) == 2:
            pts.append(s[0])
        else:
            pts.extend(bez(*s, i / 6) for i in range(6))
    return pts


def area(pts):
    return sum(pts[i - 1][0] * pts[i][1] - pts[i][0] * pts[i - 1][1] for i in range(len(pts))) / 2


def inside(pt, pts):
    x, y = pt
    c = False
    for i in range(len(pts)):
        (x0, y0), (x1, y1) = pts[i - 1], pts[i]
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            c = not c
    return c


def reverse(cont):
    return [tuple(reversed(s)) for s in reversed(cont)]


def orient(contours):
    """Em pixels (y para baixo): contorno externo com área positiva, furo negativa.
    Depois da virada do eixo y isso dá o sentido horário que o TrueType pede."""
    polys = [polygon(c) for c in contours]
    out = []
    for i, c in enumerate(contours):
        depth = sum(1 for j, q in enumerate(polys) if j != i and inside(polys[i][0], q))
        if (area(polys[i]) > 0) != (depth % 2 == 0):
            c = reverse(c)
        out.append(c)
    return out


class Src:
    """Contornos em pixels da amostra (y para baixo) e a caixa da tinta."""

    def __init__(self, contours, bbox):
        self.contours = orient(contours)
        self.bbox = bbox  # x0, y0, x1, y1


def trace_mask(bm, ox, oy, scale):
    """bm: tinta True, em resolução `scale` vezes a da amostra; (ox, oy): canto, em pixels."""
    path = potrace.Bitmap(~bm).trace(turdsize=int(1.5 * scale * scale), alphamax=1.0,
                                     opticurve=True, opttolerance=0.2)

    def P(p):
        return (p.x / scale + ox, p.y / scale + oy)

    contours = []
    for curve in path:
        cur = P(curve.start_point)
        segs = []
        for s in curve.segments:
            if s.is_corner:
                c, e = P(s.c), P(s.end_point)
                segs += [(cur, c), (c, e)]
            else:
                c1, c2, e = P(s.c1), P(s.c2), P(s.end_point)
                segs.append((cur, c1, c2, e))
            cur = e
        contours.append(segs)
    ys, xs = np.nonzero(bm)
    bbox = (xs.min() / scale + ox, ys.min() / scale + oy,
            (xs.max() + 1) / scale + ox, (ys.max() + 1) / scale + oy)
    return Src(contours, bbox)


def trace_ids(ink, lab, ids, pad=2):
    sel = np.isin(lab, ids)
    ys, xs = np.nonzero(sel)
    y0, y1 = max(ys.min() - pad, 0), ys.max() + 1 + pad
    x0, x1 = max(xs.min() - pad, 0), xs.max() + 1 + pad
    sub = np.where(sel[y0:y1, x0:x1], ink[y0:y1, x0:x1], 0.0).astype(np.float32)
    h, w = sub.shape
    big = np.asarray(Image.fromarray(sub, "F").resize((w * F, h * F), Image.BICUBIC))
    return trace_mask(big > 0.5, x0, y0, F)


def pen_stroke(points, nib=3.6, thick=0.9, angle=35.0):
    """Traço de pena chata pelos pontos (pixels, y para baixo), vetorizado."""
    xs = [p[0] for p in points]
    ys = [p[1] for p in points]
    m = nib + 2
    ox, oy = min(xs) - m, min(ys) - m
    w, h = max(xs) - ox + m, max(ys) - oy + m
    im = Image.new("L", (int(w * F) + 1, int(h * F) + 1), 0)
    d = ImageDraw.Draw(im)
    a = math.radians(angle)
    ux, uy = math.cos(a) * nib / 2, -math.sin(a) * nib / 2
    vx, vy = math.sin(a) * thick / 2, math.cos(a) * thick / 2
    dense = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = max(int(math.hypot(x1 - x0, y1 - y0) / 0.08), 1)
        dense += [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n)]
    dense.append(points[-1])
    for x, y in dense:
        quad = [(x + sx * ux + tx * vx, y + sx * uy + tx * vy)
                for sx, tx in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        d.polygon([((qx - ox) * F, (qy - oy) * F) for qx, qy in quad], fill=255)
    return trace_mask(np.asarray(im) > 127, ox, oy, F)


# ---------------------------------------------------------------- montagem
def affine(sx, sy, ax, ay, tx, ty):
    """Leva o ponto (ax, ay) da amostra a (tx, ty) da fonte, com escala sx, sy
    (em unidades por pixel; sx negativo espelha). y da amostra desce, o da fonte sobe."""
    return (sx, 0.0, 0.0, -sy, tx - sx * ax, ty + sy * ay)


def xf(p, A):
    a, b, c, d, e, f = A
    return (a * p[0] + b * p[1] + e, c * p[0] + d * p[1] + f)


def draw(placements):
    pen = TTGlyphPen(None)
    cp = Cu2QuPen(pen, max_err=1.0, reverse_direction=False)
    for src, A in placements:
        flip = A[0] * A[3] - A[1] * A[2] > 0
        for cont in src.contours:
            if flip:
                cont = reverse(cont)
            start = cont[0][0]
            cp.moveTo(xf(start, A))
            for k, s in enumerate(cont):
                if len(s) == 2:
                    if k == len(cont) - 1 and s[1] == start:
                        continue
                    cp.lineTo(xf(s[1], A))
                else:
                    cp.curveTo(xf(s[1], A), xf(s[2], A), xf(s[3], A))
            cp.closePath()
    return pen.glyph()


def main():
    ink = load_ink(SRC)
    lab, n = label(ink)
    used = sorted(i for _, ids in SAMPLE.values() for i in ids) + sorted(i for ids in PARTS.values() for i in ids)
    assert n == N_MANCHAS, f"a amostra deu {n} manchas, esperava {N_MANCHAS}"
    missing = set(range(1, n + 1)) - set(used)
    assert not missing, f"manchas sem dono: {sorted(missing)}"

    def ink_of(ids):
        return np.where(np.isin(lab, ids), ink, 0.0)

    # linha de base e topo (altura do x ou das maiúsculas) de cada fileira
    rows = {}
    for r, chars in REF.items():
        bots, tops = [], []
        for ch in chars:
            ys = np.nonzero((ink_of(SAMPLE[ch][1]) > 0.5).any(axis=1))[0]
            tops.append(ys.min())
            bots.append(ys.max())
        rows[r] = (float(np.median(bots)) + 0.8, float(np.median(tops)) + 0.2)
    xh = np.mean([rows[r][0] - rows[r][1] for r in (4, 5, 6)])
    cap = np.mean([rows[r][0] - rows[r][1] for r in (1, 2, 3)])

    glyphs = {}   # caractere -> (posicionamentos, avanço)
    info = {}     # caractere -> centro do topo e da base (unidades)

    def body_cols(ids, y0, y1):
        cols = ink_of(ids)[int(y0):int(math.ceil(y1))].sum(axis=0)
        xs = np.nonzero(cols > 0.4)[0]
        return float(xs.min()), float(xs.max() + 1)

    def top_center(ids, top, band=5):
        cols = ink_of(ids)[int(top):int(top) + band].sum(axis=0)
        xs = np.nonzero(cols > 0.3)[0]
        return (xs.min() + xs.max() + 1) / 2

    for ch, (r, ids) in SAMPLE.items():
        B, T = rows[r]
        s = U * (CAP_SCALE if r <= 3 else 1.0)
        if ch.isalpha() or ch.isdigit():
            x0, x1 = body_cols(ids, T, B - 2)
        else:
            x0, x1 = body_cols(ids, 0, ink.shape[0])
        A = affine(s, s, x0, B, SB, 0)
        glyphs[ch] = ([(trace_ids(ink, lab, ids), A)], round((x1 - x0) * s + 2 * SB))
        if ch in BRIDGES:
            glyphs[ch][0].append((pen_stroke(BRIDGES[ch], nib=1.7, thick=0.9), A))
        tc = top_center(ids, T)
        bc = (x0 + x1) / 2
        ys = np.nonzero((ink_of(ids)[:int(B)] > 0.5).any(axis=1))[0]
        info[ch] = dict(top=(xf((tc, T), A)), bottom=xf((bc, B), A), A=A, ids=ids, s=s,
                        T=T, B=B, x0=x0, ink_top=xf((0, ys.min()), A)[1])
        print(f"{ch}  {len(glyphs[ch][0][0][0].contours):2d} contornos  avanço {glyphs[ch][1]}")

    parts = {k: trace_ids(ink, lab, ids) for k, ids in PARTS.items()}
    bb = {k: p.bbox for k, p in parts.items()}

    def anchor(k, fx, fy):
        x0, y0, x1, y1 = bb[k]
        return x0 + (x1 - x0) * fx, y0 + (y1 - y0) * fy

    # ---- pontuação a partir da vírgula e do ponto da amostra
    xh_u = xh * U
    pw = (bb["ponto"][2] - bb["ponto"][0]) * U
    vw = (bb["virgula"][2] - bb["virgula"][0]) * U
    vh = bb["virgula"][3] - bb["virgula"][1]

    def dot_at(x, y_bottom, k=1.0):
        return (parts["ponto"], affine(k * U, k * U, *anchor("ponto", 0, 1), x, y_bottom))

    def comma_at(x, y_top):
        return (parts["virgula"], affine(U, U, *anchor("virgula", 0, 0), x, y_top))

    head = 0.4 * vh * U  # parte da vírgula acima da linha de base
    glyphs["."] = ([dot_at(SB, 0)], round(pw + 2 * SB))
    glyphs[","] = ([comma_at(SB, head)], round(vw + 2 * SB))
    # no : e no ; os pontos ficam um pouco menores e o de cima encosta na altura do x
    kd = 0.85
    ph = (bb["ponto"][3] - bb["ponto"][1]) * U * kd
    up = (SB + 0.12 * xh_u, xh_u - ph)
    glyphs[":"] = ([dot_at(SB, 0, kd), dot_at(*up, kd)], round(kd * pw + 0.12 * xh_u + 2 * SB))
    glyphs[";"] = ([comma_at(SB, head), dot_at(*up, kd)], round(max(vw, kd * pw + 0.12 * xh_u) + 2 * SB))
    glyphs["·"] = ([dot_at(SB, 0.4 * xh_u, 0.65)], round(0.65 * pw + 2 * SB))
    asc = cap * CAP_SCALE * U
    glyphs["'"] = ([comma_at(SB, asc)], round(vw + 2 * SB))
    glyphs['"'] = ([comma_at(SB, asc), comma_at(SB + vw * 0.9, asc)], round(vw * 1.9 + 2 * SB))
    tw = (bb["traco"][2] - bb["traco"][0]) * U
    glyphs["-"] = ([(parts["traco"], affine(U, U, *anchor("traco", 0, 0.5), SB, 0.45 * xh_u))], round(tw + 2 * SB))
    glyphs["—"] = ([(parts["traco"], affine(2.4 * U, U, *anchor("traco", 0, 0.5), SB, 0.45 * xh_u))], round(2.4 * tw + 2 * SB))

    # ---- desenhados com a pena
    L = 13.0
    tilde = pen_stroke([(x, -2.0 * math.sin(2 * math.pi * (x / L - 0.08))) for x in np.linspace(0, L, 40)])
    slash = pen_stroke([(0, 9), (12, -31)])
    paren = pen_stroke([(6 + 0.22 * y - 4.6 * math.sin(math.pi * (y + 9) / 42), -y)
                        for y in np.linspace(-9, 33, 50)])
    for k, src in (("til", tilde), ("barra", slash), ("parenteses", paren)):
        parts[k] = src
        bb[k] = src.bbox
    sw = (bb["barra"][2] - bb["barra"][0]) * U
    glyphs["/"] = ([(slash, affine(U, U, *anchor("barra", 0, 0), SB, 31 * U))], round(sw + 2 * SB))
    prw = (bb["parenteses"][2] - bb["parenteses"][0]) * U
    glyphs["("] = ([(paren, affine(U, U, *anchor("parenteses", 0, 0), SB, 33 * U))], round(prw + 2 * SB))
    glyphs[")"] = ([(paren, affine(-U, U, *anchor("parenteses", 1, 0), SB, 33 * U))], round(prw + 2 * SB))
    # %: dois zeros pequenos e a barra
    z = info["0"]
    zsrc = glyphs["0"][0][0][0]
    zb = zsrc.bbox
    k = 0.45
    zw = (zb[2] - zb[0]) * U * k
    pct = [(slash, affine(U, U, *anchor("barra", 0, 0), SB + zw * 0.55, 31 * U)),
           (zsrc, affine(k * U, k * U, zb[0], zb[1], SB, 30 * U)),
           (zsrc, affine(k * U, k * U, zb[0], zb[3], SB + sw + zw * 0.1, 0))]
    glyphs["%"] = (pct, round(sw + zw * 1.2 + 2 * SB))

    # ---- W: dois V, o primeiro sem o gancho de cima
    v = info["V"]
    vsrc = glyphs["V"][0][0][0]
    vb = bb["V_sem_gancho"]
    shift = (vb[2] - vb[0]) * 0.6 * v["s"]
    glyphs["W"] = ([(parts["V_sem_gancho"], v["A"]),
                    (vsrc, (v["A"][0], 0, 0, v["A"][3], v["A"][4] + shift, v["A"][5]))],
                   round(glyphs["V"][1] + shift))

    # ---- acentos
    def above(base, accent, mirror=False, scale=1.0, extra=0.0):
        """Acento pousado no topo da letra (altura do x ou das maiúsculas)."""
        bi = info[base]
        tx, ty = bi["top"]
        sx = -U * scale if mirror else U * scale
        return (parts[accent], affine(sx, U * scale, *anchor(accent, 0.5, 1), tx + extra, ty + GAP * U))

    def circumflex(base):
        bi = info[base]
        tx, ty = bi["top"]
        k = 0.72
        h = (bb["agudo"][3] - bb["agudo"][1]) * U * k
        apex = (tx, ty + GAP * U + h)
        return [(parts["agudo"], affine(U * k, U * k, *anchor("agudo", 1, 0), *apex)),
                (parts["agudo"], affine(-U * k, U * k, *anchor("agudo", 1, 0), apex[0] + 0.5 * U, apex[1]))]

    def tilde_on(base):
        tx, ty = info[base]["top"]
        return (parts["til"], affine(U, U, *anchor("til", 0.5, 1), tx, ty + GAP * U))

    def cedilla(base):
        bx, by = info[base]["bottom"]
        return (parts["virgula"], affine(U, U, *anchor("virgula", 0.5, 0), bx, by + 0.3 * U))

    def compose(ch, base, extra_parts, base_parts=None):
        bp = base_parts if base_parts is not None else glyphs[base][0]
        glyphs[ch] = (bp + extra_parts, glyphs[base][1])

    i_body = [(parts["i_sem_pingo"], info["i"]["A"])]
    for low, up in (("a", "A"), ("e", "E"), ("i", "I"), ("o", "O"), ("u", "U")):
        for mark, fn in (("acute", lambda b: [above(b, "agudo")]),
                         ("grave", lambda b: [above(b, "agudo", mirror=True)]),
                         ("circumflex", circumflex),
                         ("tilde", lambda b: [tilde_on(b)])):
            name_low = {"acute": "́", "grave": "̀", "circumflex": "̂", "tilde": "̃"}[mark]
            for base in (low, up):
                composed = unicodedata.normalize("NFC", base + name_low)
                if len(composed) != 1:
                    continue
                if mark == "tilde" and low not in "ao":
                    continue
                if mark == "grave" and low != "a":
                    continue
                if mark == "circumflex" and low not in "aeo":
                    continue
                if mark == "acute" and low == "i" and base == "i":
                    compose(composed, base, fn(base), i_body)
                else:
                    compose(composed, base, fn(base))
    compose("ç", "c", [cedilla("c")])
    compose("Ç", "C", [cedilla("C")])

    # ---- monta a fonte
    space = round(0.55 * xh_u)
    order = [".notdef", "space", "nbspace"]
    cmap = {0x20: "space", 0xA0: "nbspace"}
    glyf = {}
    nd = TTGlyphPen(None)
    for box in ((50, 0, 450, 700), (100, 50, 400, 650)):
        x0, y0, x1, y1 = box
        pts = [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]
        if box[0] == 100:
            pts.reverse()
        nd.moveTo(pts[0])
        for p in pts[1:]:
            nd.lineTo(p)
        nd.closePath()
    glyf[".notdef"] = nd.glyph()
    glyf["space"] = TTGlyphPen(None).glyph()
    glyf["nbspace"] = TTGlyphPen(None).glyph()
    adv = {".notdef": 500, "space": space, "nbspace": space}
    for ch in sorted(glyphs, key=ord):
        name = UV2AGL.get(ord(ch), f"uni{ord(ch):04X}")
        order.append(name)
        cmap[ord(ch)] = name
        glyf[name] = draw(glyphs[ch][0])
        adv[name] = glyphs[ch][1]

    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyf)
    gt = fb.font["glyf"]
    metrics, ymin, ymax = {}, 0, 0
    for name in order:
        g = gt[name]
        g.recalcBounds(gt)
        has = g.numberOfContours != 0
        metrics[name] = (adv[name], g.xMin if has else 0)
        if has:
            ymin, ymax = min(ymin, g.yMin), max(ymax, g.yMax)
    fb.setupHorizontalMetrics(metrics)
    ascender = round(info["b"]["ink_top"] + 3 * U)
    descender = -38 * U
    fb.setupHorizontalHeader(ascent=ascender, descent=descender, lineGap=0)
    fb.setupNameTable({
        "familyName": FAMILY,
        "styleName": "Regular",
        "uniqueFontIdentifier": f"{PS_NAME} 1.000",
        "fullName": f"{FAMILY} Regular",
        "psName": PS_NAME,
        "version": "Version 1.000",
        "description": "Fonte caligráfica gerada a partir de uma amostra, para o jogo Claire on the Sea.",
    })
    fb.setupOS2(sTypoAscender=ascender, sTypoDescender=descender, sTypoLineGap=0,
                usWinAscent=max(ymax, ascender), usWinDescent=max(-ymin, -descender),
                sxHeight=round(xh_u), sCapHeight=round(cap * CAP_SCALE * U),
                version=4, usWeightClass=400, fsType=0, fsSelection=0x40 | 0x80, achVendID="CLRE")
    fb.setupPost()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    fb.save(OUT)
    print(f"\n{len(order)} glifos, x {xh_u:.0f}, maiúsculas {cap * CAP_SCALE * U:.0f}, "
          f"linha {ascender}/{descender}, extremos {ymax}/{ymin}")
    print("salvo em", OUT)


if __name__ == "__main__":
    main()
