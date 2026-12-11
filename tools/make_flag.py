#!/usr/bin/env python3
"""Bandeira pirata velha pregada na parede do térreo do farol.

Gera duas imagens que world/lighthouse_interior.gd põe na parede curva:
  world/textures/bandeira_pirata.png         cor e transparência (o pano, os
                                             rasgos e a sombra dele na parede)
  world/textures/bandeira_pirata_relevo.png  mapa de normais (trama, vincos,
                                             tinta grossa, pregos)
e uma prévia em tools/bandeira/previa.png (a bandeira sobre uma parede creme).

Tudo desenhado aqui, sem imagem de fora: lona que já foi preta e o sol deixou
cinza, com trama, vincos de quando ficou dobrada em três, manchas de água do mar
com a linha de sal, mofo, sujeira, ferrugem escorrendo dos pregos, um remendo
costurado e as bainhas. A caveira e os ossos cruzados são de tinta grossa cor de
osso, rachada e descascando (mais onde o pano dobrava). A ponta do lado do vento
ficou em tiras, e há furos de bala chamuscados, um corte de sabre, um canto
queimado, um rombo podre, furinhos de traça, um ilhós arrancado e fios soltos.

Precisa de numpy, pillow e scipy. Uso: python3 tools/make_flag.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "world" / "textures"
PREVIEW = ROOT / "tools" / "bandeira" / "previa.png"

CW, CH = 1.40, 0.95            # pano, em metros
MARGIN = 0.06                  # folga em volta para a sombra e os fios soltos
PANEL_W, PANEL_H = CW + 2 * MARGIN, CH + 2 * MARGIN
W = 2048
S = W / PANEL_W                # pixels por metro
H = int(round(PANEL_H * S))
SEED = 1721

NAILS = [(0.03, 0.017), (0.52, 0.017), (1.0, 0.017), (0.021, 0.55)]
SKULL_C = (0.58, 0.385)        # centro da caveira
K = 0.152                      # raio do crânio
BONES = [((0.28, 0.54), (0.88, 0.8)), ((0.28, 0.8), (0.88, 0.54))]

rng = np.random.default_rng(SEED)
TAB = rng.random((512, 512)).astype(np.float32)
f32 = np.float32
THREAD = np.array([0.66, 0.62, 0.53], f32)   # linha das costuras


# ------------------------------------------------------------------ ruído

def vnoise(x, y):
    xi = np.floor(x)
    yi = np.floor(y)
    fx = (x - xi).astype(f32)
    fy = (y - yi).astype(f32)
    xi = xi.astype(np.int64) & 511
    yi = yi.astype(np.int64) & 511
    x1 = (xi + 1) & 511
    y1 = (yi + 1) & 511
    u = fx * fx * (3 - 2 * fx)
    v = fy * fy * (3 - 2 * fy)
    top = TAB[yi, xi] + (TAB[yi, x1] - TAB[yi, xi]) * u
    bot = TAB[y1, xi] + (TAB[y1, x1] - TAB[y1, xi]) * u
    return top + (bot - top) * v


def fbm(x, y, octaves=5):
    s = 0.0
    amp = 0.5
    norm = 0.0
    for _ in range(octaves):
        s = s + amp * vnoise(x, y)
        norm += amp
        x = x * 2.03 + 17.1
        y = y * 2.03 + 9.7
        amp *= 0.5
    return s / norm


def hash_i(i, j, salt):
    return TAB[(j * 7 + salt * 31) & 511, (i * 13 + salt * 17) & 511]


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, dtype=f32)
    if t.ndim == 2:
        t = t[..., None]
    return a + (np.asarray(b, dtype=f32) - a) * t


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def seg_t(px, py, a, b):
    abx, aby = b[0] - a[0], b[1] - a[1]
    t = np.clip(((px - a[0]) * abx + (py - a[1]) * aby) / (abx * abx + aby * aby), 0.0, 1.0)
    return np.hypot(px - a[0] - abx * t, py - a[1] - aby * t), t


def ellipse(u, v, c, r, ang=0.0):
    du, dv = u - c[0], v - c[1]
    ca, sa = np.cos(ang), np.sin(ang)
    x = ca * du + sa * dv
    y = -sa * du + ca * dv
    return (np.hypot(x / r[0], y / r[1]) - 1.0) * min(r)


def circle(u, v, c, r):
    return np.hypot(u - c[0], v - c[1]) - r


def rbox(u, v, c, h, r):
    dx = np.abs(u - c[0]) - h[0] + r
    dy = np.abs(v - c[1]) - h[1] + r
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r


def window(cx, cy, r):
    """Fatia da imagem em volta de (cx, cy), raio r em metros."""
    x0 = max(int((cx - r + MARGIN) * S) - 2, 0)
    x1 = min(int((cx + r + MARGIN) * S) + 3, W)
    y0 = max(int((cy - r + MARGIN) * S) - 2, 0)
    y1 = min(int((cy + r + MARGIN) * S) + 3, H)
    return np.s_[y0:y1, x0:x1]


def voronoi(x, y, cell, salt):
    gx = x / cell
    gy = y / cell
    ix = np.floor(gx).astype(np.int64)
    iy = np.floor(gy).astype(np.int64)
    f1 = np.full(x.shape, 9.0, f32)
    f2 = np.full(x.shape, 9.0, f32)
    cid = np.zeros(x.shape, f32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx = ix + ox
            cy = iy + oy
            px = cx + 0.1 + 0.8 * hash_i(cx, cy, salt)
            py = cy + 0.1 + 0.8 * hash_i(cx, cy, salt + 1)
            d = np.hypot(gx - px, gy - py).astype(f32)
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            cid = np.where(closer, hash_i(cx, cy, salt + 2), cid)
            f1 = np.where(closer, d, f1)
    return f1, f2, cid


# ------------------------------------------------------------------ grade

py_, px_ = np.mgrid[0:H, 0:W].astype(f32)
X = (px_ + 0.5) / S - MARGIN
Y = (py_ + 0.5) / S - MARGIN
xs = X[0]


def top_edge(x):
    """A bainha de cima cede entre os pregos; a ponta solta cai um pouco."""
    t = np.zeros_like(x)
    nx = [n[0] for n in NAILS[:3]]
    for a, b in zip(nx[:-1], nx[1:]):
        m = (x >= a) & (x < b)
        f = (x[m] - a) / (b - a)
        t[m] = 0.015 * (b - a) / 0.47 * np.sin(np.pi * f) ** 1.6
    m = x >= nx[-1]
    t[m] = 0.05 * ((x[m] - nx[-1]) / (CW - nx[-1])) ** 1.8
    return t + 0.0015 * fbm(x * 40.0, np.full_like(x, 3.0))


TOP = top_edge(xs)[None, :]
BOTTOM = (CH - 0.012 - 0.022 * fbm(xs * 7.0, np.full_like(xs, 5.5)) - 0.025 * fbm(xs * 19.0, np.full_like(xs, 2.0)) ** 3)[None, :]

# ------------------------------------------------------------------ o pano (onde tem pano)

cloth = (X >= 0.0) & (Y >= TOP) & (Y <= BOTTOM)

# barra de baixo com mordidas rasgadas
for cx, r in [(0.33, 0.032), (0.79, 0.024), (0.12, 0.018)]:
    w = window(cx, CH, r * 1.6)
    d = np.hypot(X[w] - cx, Y[w] - CH) - r * (0.75 + 0.5 * fbm(X[w] * 90, Y[w] * 90))
    cloth[w] &= d > 0

# ponta do lado do vento em tiras: o corpo inteiro vai até body_end, daí para a
# frente cada tira foi arrancada num comprimento, afinando na ponta
N_STRIPS = 7
strip_cut = rng.uniform(0.0, 0.34, N_STRIPS + 2).astype(f32)
strip_cut[2] = 0.36
strip_cut[4] = 0.02
strip_taper = rng.uniform(0.04, 0.13, N_STRIPS + 2).astype(f32)
body_end = CW - 0.33 + 0.05 * fbm(Y * 6.0, X * 0.5 + 2.2)
band = Y / CH * N_STRIPS + 0.55 * (fbm(X * 4.0, Y * 0.6 + 9.0) - 0.5)
k = np.clip(np.floor(band).astype(np.int64), 0, N_STRIPS + 1)
fv = band - np.floor(band)
edge_off = np.abs(fv - 0.5) * 2.0
x_lim = (CW - strip_cut[k] - strip_taper[k] * edge_off ** 1.5 - 0.014 * fbm(Y * 140.0, X * 3.0 + 1.0)
         - 0.03 * (fbm(Y * 28.0, X * 2.0 + 5.0) - 0.5))
cloth &= X < x_lim
slit_w = 0.003 + 0.05 * np.clip((X - body_end) / (CW - body_end), 0, 1) ** 1.4
cloth &= ~((X > body_end) & (np.minimum(fv, 1 - fv) * CH / N_STRIPS < slit_w))

# canto de baixo, do lado do mastro, queimado
burn_d = np.hypot(X - 0.0, Y - CH) - (0.085 + 0.05 * fbm(X * 22.0, Y * 22.0))
cloth &= burn_d > 0

# corte de sabre, de cima para baixo na diagonal
SLASH = [(0.9, 0.2), (0.95, 0.31), (0.99, 0.4), (1.05, 0.5)]
slash_d = np.full(X.shape, 9.0, f32)
slash_t = np.zeros(X.shape, f32)
w = window(0.97, 0.35, 0.2)
for i in range(len(SLASH) - 1):
    d, t = seg_t(X[w], Y[w], SLASH[i], SLASH[i + 1])
    better = d < slash_d[w]
    slash_d[w] = np.where(better, d, slash_d[w])
    slash_t[w] = np.where(better, (i + t) / (len(SLASH) - 1), slash_t[w])
slash_w = 0.008 * np.clip(np.sin(np.pi * slash_t), 0, 1) ** 0.6 * (0.6 + 0.8 * vnoise(X * 260, Y * 260))
cloth &= ~(slash_d < slash_w)

# furos de bala (um na testa da caveira)
BULLETS = [(0.555, 0.31, 0.0095), (0.3, 0.2, 0.009), (0.86, 0.15, 0.011), (1.03, 0.62, 0.008),
           (0.2, 0.6, 0.007), (0.69, 0.86, 0.008), (0.43, 0.75, 0.0065)]
bullet_d = np.full(X.shape, 9.0, f32)
for i, (cx, cy, r) in enumerate(BULLETS):
    w = window(cx, cy, r * 6)
    ang = np.arctan2(Y[w] - cy, X[w] - cx)
    jag = 0.65 + 0.7 * vnoise(np.cos(ang) * 2.5 + i * 7.0, np.sin(ang) * 2.5 + i * 3.0)
    d = np.hypot(X[w] - cx, Y[w] - cy) - r * jag
    bullet_d[w] = np.minimum(bullet_d[w], d)
cloth &= bullet_d > 0

# rombo podre, com a beirada rendada de furinhos em volta
ROT = (1.06, 0.73, 0.038)
w = window(ROT[0], ROT[1], ROT[2] * 2.5)
rot_d = np.full(X.shape, 9.0, f32)
rot_d[w] = np.hypot((X[w] - ROT[0]) / 1.3, Y[w] - ROT[1]) - ROT[2] * (0.55 + 0.9 * fbm(X[w] * 60, Y[w] * 60))
cloth &= rot_d > 0

# furinhos de traça, mais onde o pano está podre (embaixo e do lado do vento)
rot_zone = fbm(X * 3.0 + 40.0, Y * 3.0) + 0.35 * Y / CH + 0.25 * X / CW
moth = np.zeros(X.shape, bool)
for _ in range(240):
    cx, cy = rng.uniform(0.02, CW - 0.05), rng.uniform(0.04, CH - 0.02)
    j, i = int((cy + MARGIN) * S), int((cx + MARGIN) * S)
    if rot_zone[j, i] < 0.78 + 0.25 * rng.random():
        continue
    r = rng.uniform(0.0008, 0.0028)
    w = window(cx, cy, r * 2)
    moth[w] |= np.hypot(X[w] - cx, (Y[w] - cy) * 1.3) < r * (0.7 + 0.6 * vnoise(X[w] * 900, Y[w] * 900))
cloth &= ~moth

# ilhoses de latão no lado do mastro; o de baixo foi arrancado e rasgou o pano
GROMMETS = [(0.021, 0.3), (0.021, 0.55)]
for cx, cy in GROMMETS:
    w = window(cx, cy, 0.01)
    cloth[w] &= np.hypot(X[w] - cx, Y[w] - cy) > 0.0045
w = window(0.012, 0.8, 0.04)
torn = np.hypot((X[w] - 0.0) * 1.1, Y[w] - 0.8) - 0.017 * (0.7 + 0.6 * fbm(X[w] * 120, Y[w] * 120))
cloth[w] &= torn > 0

# fios soltos na beira rasgada: a trama continua um pouquinho para fora
P = 0.0022                                  # passo da trama
inside_f = cloth.astype(f32)
d_out = ndimage.distance_transform_edt(~cloth) / S
blur = ndimage.gaussian_filter(inside_f, 3.0)
gy, gx = np.gradient(blur)
col_i = np.floor(X / P).astype(np.int64)
row_i = np.floor(Y / P).astype(np.int64)
fx = X / P - col_i
fy = Y / P - row_i
fr_len_c = np.where(rng.random(4096) < 0.45, rng.uniform(0.0, 0.01, 4096), 0.0).astype(f32)
fr_len_r = np.where(rng.random(4096) < 0.45, rng.uniform(0.0, 0.01, 4096), 0.0).astype(f32)
vertical = np.abs(gy) > np.abs(gx)
fringe = np.where(vertical, (fx < 0.42) & (d_out < fr_len_c[col_i & 4095]),
                  (fy < 0.42) & (d_out < fr_len_r[row_i & 4095]))
hemmed = (Y < TOP + 0.03) | (X < 0.03)
fringe &= ~cloth & ~hemmed & (d_out > 0)

# fios compridos pendurados (desenhados em dobro e reduzidos, para ficar liso)
loose = Image.new("L", (W * 2, H * 2), 0)
draw = ImageDraw.Draw(loose)
for _ in range(16):
    x0 = rng.uniform(0.06, CW - 0.25)
    col = int((x0 + MARGIN) * S)
    rows = np.nonzero(cloth[:, col])[0]
    if rows.size == 0:
        continue
    y0 = rows.max() / S - MARGIN
    length = rng.uniform(0.012, 0.05)
    bend = rng.uniform(-0.6, 0.6)
    pts = []
    for s in np.linspace(0, 1, 14):
        xx = x0 + bend * 0.02 * s * s + 0.002 * np.sin(s * 9 + x0 * 40)
        yy = y0 - 0.002 + length * s
        pts.append(((xx + MARGIN) * S * 2, (yy + MARGIN) * S * 2))
    draw.line(pts, fill=255, width=3)
loose = np.asarray(loose.resize((W, H), Image.Resampling.BOX), dtype=f32) / 255.0

# ------------------------------------------------------------------ cor do pano

col = np.zeros((H, W, 3), f32)
fade = fbm(X * 2.2, Y * 2.2 + 3.1) * 1.15 - 0.2 + 0.2 * X / CW + 0.2 * (1 - Y / CH)
fade = np.clip(fade, 0, 1)
col[:] = mix(np.array([0.17, 0.175, 0.19], f32), np.array([0.52, 0.51, 0.5], f32), fade ** 1.15)
tone = fbm(X * 3.0 + 20.0, Y * 3.0) - 0.5
col *= (1 + 0.12 * tone)[..., None] * np.array([0.98, 0.99, 1.0], f32)

# vincos: ficou dobrada em três na largura e ao meio na altura; cada pedaço
# desbotou de um jeito e o vinco gastou e clareou
CREASES_X = [0.47, 0.935]
CREASE_Y = 0.475
cx_d = []
for i, c in enumerate(CREASES_X):
    cx_d.append(X - (c + 0.012 * (Y - 0.5) + 0.004 * np.sin(Y * 9 + i)))
cy_d = Y - (CREASE_Y + 0.008 * (X - 0.6) + 0.003 * np.sin(X * 7))
panel = (cx_d[0] > 0).astype(np.int64) + (cx_d[1] > 0) + 3 * (cy_d > 0)
panel_tone = np.array([0.03, -0.04, 0.06, -0.02, 0.05, -0.05], f32)
col *= (1 + panel_tone[panel])[..., None]
height = np.zeros((H, W), f32)
crease_wear = np.zeros((H, W), f32)
for d in cx_d + [cy_d]:
    ridge = np.exp(-(d / 0.0016) ** 2)
    valley = np.exp(-((d - 0.005) / 0.004) ** 2)
    col *= (1 + 0.16 * ridge - 0.1 * valley)[..., None]
    height += 0.0006 * ridge - 0.0007 * valley
    crease_wear = np.maximum(crease_wear, np.exp(-(d / 0.012) ** 2))

# trama de lona: fios claros e escuros, o de cima em cada cruzamento
over = ((col_i + row_i) & 1) == 0
th_x = np.sin(np.pi * fx) ** 0.7
th_y = np.sin(np.pi * fy) ** 0.7
var_c = TAB[(col_i * 7) & 511, (col_i * 3 + 5) & 511] - 0.5
var_r = TAB[(row_i * 11 + 3) & 511, (row_i * 5) & 511] - 0.5
slub = (TAB[(row_i * 13 + 9) & 511, (row_i * 17 + 1) & 511] > 0.965).astype(f32)
top_thread = np.where(over, th_x, th_y)
weave = (0.86 + 0.14 * top_thread) * (1 + 0.08 * np.where(over, var_c, var_r)) * (1 + 0.04 * slub)
col *= weave[..., None]
height += 0.00018 * top_thread + 0.00008 * slub

# remendo de outra lona, mais azulada, costurado torto (antes das manchas, que pegam nele também)
PC, PH_, PA = (0.24, 0.735), (0.085, 0.058), 0.09
lx = np.cos(PA) * (X - PC[0]) + np.sin(PA) * (Y - PC[1])
ly = -np.sin(PA) * (X - PC[0]) + np.cos(PA) * (Y - PC[1])
pd = np.maximum(np.abs(lx) - PH_[0], np.abs(ly) - PH_[1]) + 0.002 * (vnoise(X * 200, Y * 200) - 0.5)
patch = pd < 0
pw = (0.85 + 0.15 * np.sin(np.pi * np.mod(lx / 0.0019, 1.0)) ** 0.7) * (0.9 + 0.1 * np.sin(np.pi * np.mod(ly / 0.0019, 1.0)))
patch_col = np.array([0.3, 0.3, 0.31], f32) * (0.85 + 0.3 * fbm(X * 9.0, Y * 9.0))[..., None] * pw[..., None]
col = np.where(patch[..., None], patch_col, col)
col *= (1 - 0.3 * np.exp(-((pd + 0.0025) / 0.0015) ** 2) * patch)[..., None]
height += 0.0005 * patch
along = np.where(np.abs(ly) - PH_[1] > np.abs(lx) - PH_[0], lx, ly)
pstitch = (np.abs(pd + 0.006) < 0.0009) & (np.mod(along, 0.009) < 0.005)
col = mix(col, THREAD * 0.95, pstitch * 0.9)

# manchas de água do mar: área mais clara com a linha de sal na borda, em ondas
s = fbm(X * 2.6 + 7.0, Y * 2.6 + 2.0)
col = mix(col, col * 1.2 + 0.02, ss(0.585, 0.615, s) * 0.5)
for lv in (0.6, 0.64, 0.675):
    tide = np.exp(-((s - lv) / 0.004) ** 2) * (0.55 + 0.45 * vnoise(X * 500, Y * 500))
    col = mix(col, np.array([0.58, 0.55, 0.5], f32), tide * 0.32)
# mofo: pintas esverdeadas aos montes
mold_zone = ss(0.55, 0.7, fbm(X * 3.0 + 11.0, Y * 3.0 + 3.0)) * (0.4 + 0.6 * Y / CH)
dots = ss(0.72, 0.8, vnoise(X * 700, Y * 700))
col = mix(col, np.array([0.27, 0.3, 0.24], f32), mold_zone * (0.25 + 0.55 * dots))
# escorridos da chuva e da maresia, de cima para baixo
rain = fbm(X * 40.0, Y * 1.4 + 30.0, 4) - 0.5
rain_amt = 0.05 + 0.08 * ss(0.2, 0.9, Y / CH)
col *= (1 + rain * 2 * rain_amt)[..., None]
# sujeira mais forte embaixo e sal esbranquiçado na barra
col *= (1 - 0.2 * ss(0.45, 1.0, Y / CH) * fbm(X * 5.0, Y * 5.0 + 9.0))[..., None]
salt = ss(0.06, 0.0, BOTTOM - Y) * ss(0.55, 0.85, fbm(X * 160, Y * 160, 3))
col = mix(col, np.array([0.66, 0.64, 0.58], f32), salt * 0.35)

# bainhas: em cima e do lado do mastro, pano dobrado com costura
hem_top = Y < TOP + 0.034
hem_left = X < 0.036
col = np.where((hem_top | hem_left)[..., None], col * 0.86, col)
height += 0.0004 * (hem_top | hem_left)
seam = np.exp(-((Y - TOP - 0.034) / 0.0012) ** 2) + np.exp(-((X - 0.036) / 0.0012) ** 2) * (Y > TOP + 0.034)
col *= (1 - 0.35 * np.clip(seam, 0, 1))[..., None]
stitch = (np.abs(Y - TOP - 0.027) < 0.0008) & (np.mod(X, 0.0075) < 0.0045) & (X > 0.04)
stitch |= (np.abs(X - 0.029) < 0.0008) & (np.mod(Y, 0.0075) < 0.0045) & (Y > TOP + 0.04)
col = mix(col, THREAD * (0.75 + 0.35 * vnoise(X * 300, Y * 300))[..., None], stitch * 0.85)

# pano repuxado pelos pregos e ferrugem escorrida para baixo
for i, (nx, ny) in enumerate(NAILS):
    w = window(nx, ny + 0.08, 0.2)
    dx, dy = X[w] - nx, Y[w] - ny
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    wr = np.sin(9 * ang + 4 * vnoise(np.cos(ang) * 2 + i, np.sin(ang) * 2)) * np.exp(-r / 0.022) * ss(0.007, 0.012, r)
    col[w] *= (1 + 0.1 * wr)[..., None]
    height[w] += 0.0005 * wr
    length = [0.12, 0.17, 0.09, 0.07][i]
    t = np.clip(dy / length, 0, 1)
    streak = np.exp(-((dx - 0.003 * np.sin(dy * 60 + i)) / (0.0025 + 0.005 * (1 - t))) ** 2) * (dy > 0) * (1 - t) ** 1.4
    streak *= 0.55 + 0.45 * vnoise(X[w] * 120, Y[w] * 600)
    halo = np.exp(-(r / 0.012) ** 2)
    col[w] = mix(col[w], np.array([0.42, 0.24, 0.12], f32), np.clip(streak * 0.8 + halo * 0.55, 0, 0.85))

# chamuscados em volta dos furos, do corte e do canto queimado
scorch = np.clip(1 - ss(0.0, 0.012, bullet_d), 0, 1) * 0.85
col = mix(col, np.array([0.11, 0.08, 0.05], f32), scorch)
col = mix(col, np.array([0.09, 0.06, 0.04], f32), (1 - ss(0.0, 0.03, burn_d)) * 0.9)
col = mix(col, np.array([0.03, 0.025, 0.02], f32), 1 - ss(0.0, 0.006, burn_d))
col = mix(col, col * 0.55, (1 - ss(0.0, 0.006, slash_d - slash_w)) * 0.8)
col = mix(col, col * 0.6, (1 - ss(0.0, 0.01, rot_d)) * 0.7)
# ilhoses: aro de latão esverdeado
for cx, cy in GROMMETS:
    w = window(cx, cy, 0.012)
    r = np.hypot(X[w] - cx, Y[w] - cy)
    ring = ss(0.0095, 0.008, r) * ss(0.0042, 0.0055, r)
    brass = mix(np.array([0.6, 0.47, 0.25], f32), np.array([0.33, 0.48, 0.4], f32), vnoise(X[w] * 400, Y[w] * 400))
    lit = 0.75 + 0.35 * np.clip(-(X[w] - cx + Y[w] - cy) / 0.008, -1, 1)
    col[w] = mix(col[w], brass * lit[..., None], ring)
    height[w] += 0.0012 * ring

# ------------------------------------------------------------------ caveira e ossos cruzados

u = (X - SKULL_C[0]) / K
v = (Y - SKULL_C[1]) / K
skull = ellipse(u, v, (0.0, -0.05), (1.0, 1.04))
skull = smin(skull, np.minimum(circle(u, v, (-0.6, 0.62), 0.34), circle(u, v, (0.6, 0.62), 0.34)), 0.2)
skull = smin(skull, rbox(u, v, (0.0, 1.02), (0.56, 0.32), 0.22), 0.25)
skull = smax(skull, -np.minimum(circle(u, v, (-1.08, 0.74), 0.3), circle(u, v, (1.08, 0.74), 0.3)), 0.12)
skull = smax(skull, -np.minimum(circle(u, v, (-0.8, 1.2), 0.24), circle(u, v, (0.8, 1.2), 0.24)), 0.08)
skull *= K

# olhos bravos (cortados por cima, de dentro para fora), nariz e dentes
eyes = np.minimum(ellipse(u, v, (-0.41, 0.32), (0.3, 0.26)), ellipse(u, v, (0.41, 0.32), (0.3, 0.26)))
brow = (0.1 + 0.36 * (0.62 - np.abs(u))) - v
eyes = smax(eyes, brow, 0.05)
nose = smin(ellipse(u, v, (-0.075, 0.72), (0.075, 0.16), 0.35), ellipse(u, v, (0.075, 0.72), (0.075, 0.16), -0.35), 0.03)
nose = smax(nose, -(v - 0.6), 0.02)
mouth_v = v - 0.07 * u * u
# dentes: a fresta entre as fileiras é curva, e cada dente arredonda na ponta
# (a fresta entre dois dentes alarga perto da boca e some perto da gengiva)
mv = np.abs(mouth_v - 1.115)
row_gap = np.maximum(mv - 0.026, np.abs(u) - 0.5)
tip = np.clip(1 - mv / 0.19, 0, 1)
teeth_gap = np.abs(np.mod(u / 0.155 + 0.5, 1.0) - 0.5) * 0.155 - (0.006 + 0.03 * tip ** 3)
teeth_gap = np.maximum(teeth_gap, np.maximum(mv - 0.19, np.abs(u) - 0.47))
crack = np.full(u.shape, 9.0, f32)
for a, b in [((0.22, -1.08), (0.3, -0.8)), ((0.3, -0.8), (0.2, -0.56)), ((0.2, -0.56), (0.35, -0.33)),
             ((0.35, -0.33), (0.28, -0.12)), ((0.3, -0.8), (0.52, -0.7)), ((0.2, -0.56), (0.05, -0.47))]:
    crack = np.minimum(crack, seg_t(u, v, a, b)[0])
crack += 0.008 * (vnoise(u * 60, v * 60) - 0.5)
holes = np.minimum(np.minimum(eyes, nose), np.minimum(row_gap, teeth_gap))
holes = np.minimum(holes, crack - 0.009) * K
skull_paint = np.maximum(skull, -holes)

bone_d = []
for a, b in BONES:
    d, t = seg_t(X, Y, a, b)
    d = d - (0.018 + 0.008 * (2 * np.abs(t - 0.5)) ** 3)
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = np.hypot(dx, dy)
    dx, dy = dx / ln, dy / ln
    for e, sgn in ((a, -1.0), (b, 1.0)):
        ex, ey = e[0] + sgn * dx * 0.012, e[1] + sgn * dy * 0.012
        for side in (-1.0, 1.0):
            d = smin(d, np.hypot(X - ex - side * -dy * 0.022, Y - ey - side * dx * 0.022) - 0.026, 0.012)
    bone_d.append(d)
b1, b2 = bone_d
b2 = np.maximum(b2, -(b1 - 0.003))                 # o de cima passa por cima do de baixo
bones = np.maximum(np.minimum(b1, b2), -(skull - 0.004))   # a caveira na frente dos ossos
paint_d = np.minimum(skull_paint, bones)

# olhos, nariz e boca: fundo escuro, mais preto no meio
socket = (skull < 0) & (holes < 0)
col = mix(col, np.array([0.05, 0.05, 0.055], f32), socket * (0.55 + 0.35 * ss(0.0, 0.01, -holes)))

# tinta: cobre o pano, mas deixa a trama aparecer, com a beirada falhada
aa = 0.7 / S
cover = ss(aa, -aa, paint_d)
dry = ss(-0.005, 0.0, paint_d)                   # perto da beirada a pincelada falha
cover *= 1 - dry * ss(0.45, 0.62, vnoise(X * 260, Y * 90))
pw_ = window(SKULL_C[0], 0.5, 0.42)
# craquelado: células de Voronoi; algumas inteiras caíram (mais nos vincos,
# perto dos furos e onde o pano gastou), com a beirada da tinta fazendo sombra
f1, f2, cid = voronoi(X[pw_], Y[pw_], 0.0075, 5)
crk = np.zeros((H, W), f32)
flake = np.zeros((H, W), f32)
rim = np.zeros((H, W), f32)
crk[pw_] = (1 - ss(0.015, 0.06, f2 - f1)) * (0.5 + 0.5 * ss(0.4, 0.7, fbm(X[pw_] * 8, Y[pw_] * 8 + 2)))
g1, g2, gid = voronoi(X[pw_], Y[pw_], 0.012, 9)
wear = (0.7 * crease_wear[pw_] + 0.75 * ss(0.62, 0.8, fbm(X[pw_] * 5, Y[pw_] * 5 + 4))
        + 0.5 * (1 - ss(0.0, 0.03, bullet_d[pw_])) - 0.08)
flake[pw_] = (gid < wear).astype(f32)
rim[pw_] = flake[pw_] * (1 - ss(0.0, 0.1, g2 - g1))
bone_col = np.array([0.85, 0.82, 0.74], f32) * (0.84 + 0.2 * fbm(X * 9.0, Y * 9.0))[..., None]
strokes = vnoise(X * 40 + Y * 25, Y * 400 - X * 250) - 0.5
bone_col *= (1 + 0.07 * strokes)[..., None]
bone_col = mix(bone_col, np.array([0.6, 0.55, 0.45], f32), ss(-0.012, 0.0, paint_d) * 0.55)   # beirada encardida
bone_col = mix(bone_col, np.array([0.55, 0.5, 0.42], f32), ss(0.4, 1.0, Y / CH) * 0.35)        # sujeira de baixo
bone_col *= (0.9 + 0.1 * top_thread)[..., None]
bone_col *= (1 + rain * 2 * (rain_amt + 0.05))[..., None]          # a chuva escorreu na tinta também
bone_col = mix(bone_col, np.array([0.42, 0.38, 0.32], f32), ss(0.72, 0.86, vnoise(X * 500, Y * 500)) * 0.25)
bone_col *= (1 - 0.3 * crk)[..., None]
thin = 0.82 + 0.18 * ss(0.3, 0.6, fbm(X * 7.0 + 3.0, Y * 7.0))   # tinta mais rala em uns lugares
paint = cover * (1 - flake) * thin
col = mix(col, col * 1.22 + 0.04, cover * flake * 0.8)        # onde caiu, ficou a marca clara
col = mix(col, col * 0.55, cover * rim * 0.7)                  # sombra da beirada da tinta
col = mix(col, bone_col, paint)
height += 0.0003 * paint - 0.0002 * crk * cover

# ------------------------------------------------------------------ pregos

for i, (nx, ny) in enumerate(NAILS):
    w = window(nx, ny, 0.02)
    dx, dy = X[w] - nx, Y[w] - ny
    r = np.hypot(dx, dy)
    R = 0.0082
    # sombra do prego no pano, para baixo e para a direita
    sh = np.exp(-((np.hypot(dx - 0.0022, dy - 0.0032) - R) / 0.002).clip(0) ** 2)
    col[w] *= (1 - 0.45 * sh * (r > R * 0.9))[..., None]
    head = r < R
    nz = np.sqrt(np.clip(1 - (r / R) ** 2, 0, 1))
    shade = np.clip(0.45 + 0.6 * (-dx / R * 0.5 - dy / R * 0.6 + nz * 0.55), 0.15, 1.2)
    iron = mix(np.array([0.2, 0.19, 0.18], f32), np.array([0.46, 0.26, 0.12], f32), ss(0.4, 0.7, vnoise(X[w] * 900, Y[w] * 900)))
    hl = np.exp(-((dx + 0.0025) ** 2 + (dy + 0.0028) ** 2) / 0.0000035) * 0.35
    nail_col = iron * shade[..., None] + hl[..., None]
    edge = ss(R, R - 0.6 / S, r)
    col[w] = mix(col[w], nail_col, edge)
    height[w] += 0.004 * nz * edge
    cloth[w] |= head

# ------------------------------------------------------------------ juntar: pano, fios e sombra

thread_col = col * 1.15 + 0.03
cov = np.clip(cloth.astype(f32) + fringe * 0.9 + loose * 0.95, 0, 1)
col = np.where(cloth[..., None], col, mix(np.clip(thread_col, 0, 1), np.array([0.5, 0.48, 0.44], f32), loose * 0.5))
col *= (1 - 0.25 * (1 - ss(0.0, 0.004, ndimage.distance_transform_edt(cloth) / S)) * cloth)[..., None]

shift = (int(0.007 * S), int(0.005 * S))
shadow = ndimage.shift(cov, shift, order=1, mode="constant")
shadow = ndimage.gaussian_filter(shadow, 0.005 * S) * 0.55
alpha = cov + (1 - cov) * shadow
rgb = np.where((cov > 0)[..., None], col * (cov / np.maximum(alpha, 1e-4))[..., None], 0.0)
rgb = np.clip(rgb, 0, 1)

OUT.mkdir(parents=True, exist_ok=True)
img = np.dstack([rgb, alpha[..., None]])
Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "bandeira_pirata.png", optimize=True)

# relevo: mapa de normais (convenção do Godot: verde para cima)
height = ndimage.gaussian_filter(height, 0.6)
hy, hx = np.gradient(height)
n = np.dstack([-hx * S, hy * S, np.ones_like(height)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray((n * 127.5 + 127.5).clip(0, 255).astype(np.uint8), "RGB").save(OUT / "bandeira_pirata_relevo.png", optimize=True)

# prévia sobre uma parede creme
PREVIEW.parent.mkdir(parents=True, exist_ok=True)
wall = np.array([0.84, 0.8, 0.72], f32) * (0.92 + 0.08 * fbm(X * 30, Y * 30))[..., None]
prev = wall * (1 - alpha[..., None]) + rgb * alpha[..., None]
Image.fromarray((prev * 255).astype(np.uint8), "RGB").save(PREVIEW)
print("ok", W, "x", H)
