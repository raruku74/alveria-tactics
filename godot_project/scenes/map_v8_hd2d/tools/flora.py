"""Date palms, shrubs, creepers, reeds, crops and grass: cards with small drawings (own atlas, 96 texels per metre). A crown is a cloud of cards whose
normals are those of the whole crown, so it is lit as one body. uv = place in the atlas, mask = how far the wind moves it."""
import numpy as np
from kit import *

S = 1024
# name -> x, y, width, height in texels of the first drawing, drawings side by side, metres across
ART = dict(leaf=(0, 0, 128, 128, 8, 1.25), sprig=(0, 128, 128, 128, 8, .95), frond=(0, 256, 512, 128, 4, 2.0), wheat=(0, 512, 128, 128, 4, .62), greens=(512, 512, 128, 128, 4, .52), ivy=(0, 704, 128, 128, 4, .8), fern=(512, 704, 128, 96, 4, .8), grass=(0, 832, 96, 96, 6, .62), stalk=(576, 832, 64, 128, 4, .55), flower=(832, 832, 64, 64, 3, .4))
RIGHT = np.array([.866, 0, .5]); BACK = np.array([-.5, 0, .866])       # of the picture: the camera looks to the north-east
FROND, YOUNG, DRY, OLIVE, GREEN, LUSH, CROP, STRAW, REED = (rgb(c) / .62 for c in ("#6f8a3e", "#86a04a", "#b08c55", "#7c8248", "#5f7d3c", "#6a9440", "#728d42", "#ab8c4c", "#7f8f48"))
CROWNS = []                                                                       # middle, radii: what can hide a figure
Q = np.random.default_rng(77)


def cell(name, k):
    x, y, w, h, n, m = ART[name]; k = int(k) % n; q = 1024 // w if name == "frond" else 99; x = x + (k % q) * w; y = y + (k // q) * h; e = .6; return (x + e) / S, (y + e) / S, (x + w - e) / S, (y + h - e) / S, m, m * h / w


def cards(K, rows, g="leaf"):
    """rows of: middle, right, up (both half as long as the card), normal, name, k, tint top, tint foot, wind top, wind foot"""
    V, N, U, T, M, F = [], [], [], [], [], []
    for c, r, u, n, name, k, t1, t0, w1, w0 in rows:
        a, b, c1, d, _, _ = cell(name, k); i = len(V)
        if Q.random() < .5: a, c1 = c1, a
        V += [c - r - u, c + r - u, c + r + u, c - r + u]; U += [(a, d), (c1, d), (c1, b), (a, b)]; N += [n] * 4 if np.ndim(n) == 1 else list(n); T += [t0, t0, t1, t1]; M += [w0, w0, w1, w1]; F += [[i, i + 1, i + 2], [i, i + 2, i + 3]]
    if V: K.add("cloth", V, N, U, F, np.clip(np.array(T), .02, 1.98), np.array(M), g, True)


def canopy(K, c, R3, tones, n, size=1.0, wind=.5, flat=.25):
    """A cloud of leaves: ellipsoid of half axes R3."""
    c = np.asarray(c, float); R3 = np.asarray(R3, float); CROWNS.append((c, R3 * .86)); rows = []; g = np.pi * (3 - 5 ** .5)
    for i in range(n):
        y = 1 - 2 * (i + .5) / n; r = np.sqrt(1 - y * y); a = g * i + Q.normal(0, .3); d = np.array([r * np.cos(a), y, r * np.sin(a)]); q = Q.uniform(.60, .98) if i % 4 else Q.uniform(.2, .6); lump = 1 + .22 * (noise3(d * 1.7 + c, 3) - .5) * 2; p = c + d * R3 * q * lump
        if d[1] < -.72: continue
        yaw = Q.normal(0, .45); f = unit(np.array([-.5, .35, .866]) + .55 * d); rt = unit(np.cross(UP, f)); rt = rt * np.cos(yaw) + np.cross(f, rt) * np.sin(yaw); up = np.cross(f, rt); s = size * Q.uniform(.44, .72) * (.8 + .3 * q); t = tones[Q.integers(len(tones))] * Q.uniform(.80, 1.15) * (.60 + .40 * q) * (.82 + .24 * (d[1] * .5 + .5)); nn = unit(d / R3 * R3.mean() + UP * flat)
        rows.append((p, rt * s, up * s, nn, "leaf", Q.integers(8), t * 1.08, t * .86, wind, wind * .7))
    cards(K, rows)


def tree(K, c, h=4.0, tones=(OLIVE, GREEN), wide=.36, dense=1.0, lean=(0, 0), g="wood", bare=.0):
    """Broad-leaved tree: trunk, some boughs, five to seven clouds."""
    c = np.asarray(c, float); top = c + UP * h * .70 + np.array([lean[0], 0, lean[1]]) * h; r = h * .030 + .03; mid = c + (top - c) * .5 + Q.normal(0, .04, 3) * h * [1, 0, 1]
    K.tube("timber", [c - UP * .25, c + UP * .06, c + (mid - c) * .5, mid, top], [r * 1.9, r * 1.35, r * 1.05, r * .85, r * .35], np.array([.74, .70, .66]), 9, 0, g)
    for k in range(4): a = k * 1.57 + Q.uniform(0, 1); d = np.array([np.cos(a), -.18, np.sin(a)]); K.tube("timber", [c + UP * .14, c + d * r * 2.6 + UP * .05, c + d * r * 5 - UP * .1], [r * .8, r * .5, r * .2], np.array([.72, .69, .66]), 6, 0, g)
    n = 6 if h > 3 else 4; W = h * wide
    for k in range(n):
        a = k * 2.399 + Q.uniform(0, .6); f = (k + .5) / n; p = c + UP * h * (.50 + .34 * f) + np.array([np.cos(a), 0, np.sin(a)]) * W * (.62 - .42 * f) + np.array([lean[0], 0, lean[1]]) * h * .8; b = c + (top - c) * (.45 + .4 * f)
        K.tube("timber", [b, (b + p) / 2 + UP * .04 * h, p], [r * .5, r * .36, r * .15], np.array([.74, .70, .66]), 6, 0, g); q = W * Q.uniform(.52, .68); canopy(K, p, (q, q * .74, q), tones, int(34 * dense * max(1, q / .7) ** 1.3), min(1.0, .55 + q * .45))
    q = W * .62; canopy(K, top + UP * h * .10, (q, q * .8, q), tones, int(38 * dense * max(1, q / .7) ** 1.3), min(1.0, .55 + q * .45))


def frond(K, o, yaw, L, rise, droop, tone, k=0, seg=6, wide=.25, vee=.45, wind=.7, g="leaf", mid=None):
    """One palm leaf: a bent strip, folded along its rib."""
    a0, b0, a1, b1, _, _ = cell("frond", k); d = np.array([np.cos(yaw), 0, np.sin(yaw)]); s = np.array([-d[2], 0, d[0]]); t = np.linspace(0, 1, seg + 1); an = rise - droop * t ** 1.25; st = L / seg; run = np.zeros((seg + 1, 2)); m = (an[1:] + an[:-1]) / 2; run[1:, 0] = np.cumsum(np.cos(m)) * st; run[1:, 1] = np.cumsum(np.sin(m)) * st
    P = np.asarray(o, float) + d * run[:, :1] + UP * run[:, 1:]; q = (np.array([-1.0, 0, 1.0]) if vee else np.array([-1.0, 1.0])); w = L * wide; G = P[:, None] + s * (q[None, :, None] * w * .92) - UP * (np.abs(q)[None, :, None] * w * vee * (.4 + .6 * t[:, None, None])); up = np.cross(s, d); up = up * np.sign(up[1] or 1); mid = np.asarray(o, float) if mid is None else mid
    n = unit(unit(G - mid) * .7 + UP * .75); uv = np.stack(np.broadcast_arrays(a0 + (a1 - a0) * t[:, None], b0 + (b1 - b0) * (q[None] * .5 + .5)), -1); c = np.asarray(tone)[None, None] * (.70 + .42 * t[:, None, None]) * np.ones(G.shape)
    K.grid("cloth", G, uv, np.clip(c, .02, 1.98), wind * np.broadcast_to(t[:, None] ** 1.5, G.shape[:2]), g, n=n, lock=True)


def palm(K, c, h=4.0, lean=(0, 0), n=17, L=None, tone=1.0, dates=True, g="wood", dry=6):
    """Date palm: scarred trunk, feathered crown, a skirt of dry leaves."""
    c = np.asarray(c, float); L = L or (.95 + h * .20); top = c + UP * h + np.array([lean[0], 0, lean[1]]) * h; m = max(8, int(h / .15)); t = np.linspace(0, 1, m * 2); P = c[None] + UP * (h * t[:, None] - .12) + np.array([lean[0], 0, lean[1]]) * h * t[:, None] ** 1.8; r = (.052 + .012 * h) * (1.25 - .45 * t + .5 * np.exp(-t * 14)) * np.where(np.arange(m * 2) % 2, 1.20, .94)
    K.tube("mudwall", P, r, np.array([.74, .66, .56]) * tone * (.86 + .22 * (np.arange(m * 2) % 2))[:, None].repeat(8, 1).reshape(-1)[:, None] * np.ones(3), 7, 0, g); top = P[-1]; K.lathe("timber", top - UP * .16, [(0, r[-1]), (.10, r[-1] * 2.0), (.24, r[-1] * 1.5), (.32, .02)], np.array([.84, .78, .56]), 8, g=g); CROWNS.append((top + UP * L * .08, np.array([L * .72, L * .46, L * .72])))
    for k in range(n): f = (k + .5) / n; frond(K, top + UP * .05, k * 2.399 + Q.uniform(-.2, .2), L * Q.uniform(.86, 1.08), np.radians(78 - 78 * f), np.radians(88 + 34 * f), (FROND, YOUNG, FROND, GREEN)[Q.integers(4)] * tone * Q.uniform(.84, 1.14) * (1.10 - .32 * f), Q.integers(4), mid=top - UP * L * .15)
    for k in range(dry): frond(K, top - UP * .06, k * 2.399 + 1, L * Q.uniform(.55, .75), np.radians(-28), np.radians(66), DRY * tone * Q.uniform(.7, 1.0), Q.integers(4), 4, .20, .3, .35, mid=top)
    for k in range(4 if dates else 0):
        a = k * 1.7 + .4; d = np.array([np.cos(a), 0, np.sin(a)]); p = top + d * .30 - UP * .10; K.tube("cloth", [top, top + d * .22 + UP * .06, p], .012, rgb("#d08a34") / .8, 5, 0, g)
        for _ in range(12): K.rock(p + Q.normal(0, .045, 3) * [1, 1.6, 1] - UP * .08, (.05, .07, .05), rgb("#a8582a") / .8 * Q.uniform(.8, 1.3), "cloth", 0, .1, g)


def far_palm(K, c, h, tone=1.0, g="farleaf"):
    c = np.asarray(c, float); top = c + UP * h + np.array([Q.normal(0, .06), 0, Q.normal(0, .06)]) * h; K.tube("timber", [c - UP * .2, (c + top) / 2, top], [.12, .10, .09], np.array([.86, .78, .66]) * tone, 4, 0, "land"); L = .9 + h * .21
    for k in range(9): f = (k + .5) / 9; frond(K, top, k * 2.399, L * Q.uniform(.9, 1.1), np.radians(70 - 66 * f), np.radians(96 + 26 * f), (FROND, GREEN)[k % 2] * tone * Q.uniform(.85, 1.12), k % 4, 3, .27, 0, .3, g, mid=top - UP * L * .2)


def crop(K, x, z, kind, tone=1.0):
    """One tile of a field: three rows."""
    for r in range(4):
        for i in range(5 if kind != "wheat" else 6):
            name, s, tn = dict(wheat=("wheat", .74, STRAW), young=("wheat", .58, CROP), greens=("greens", .62, LUSH), melon=("greens", .5, GREEN))[kind]; m, q = ART[name][5], ART[name][5]; z1 = s * Q.uniform(.82, 1.14); n = 5 if kind != "wheat" else 6; p = np.array([x + .10 + .80 * (i + .5 + Q.uniform(-.25, .25)) / n, .0, z + .125 + .25 * r + Q.normal(0, .015)]); rt = ry(Q.uniform(-24, 24)) @ RIGHT; t = tn * tone * Q.uniform(.84, 1.14)
            cards(K, [(p + UP * q * z1 * .48, rt * m * z1 * .5, UP * q * z1 * .5, unit(UP + BACK * .35), name, Q.integers(4), t * 1.06, t * .60, .42, 0)], "sprig")


def bush(K, c, s=.7, tones=(OLIVE, GREEN), n=9, g="leaf", name="sprig"):
    c = np.asarray(c, float); rows = []
    for i in range(n):
        a = Q.uniform(0, 6.28); q = np.sqrt(Q.random()) * s * .40; y = s * Q.uniform(.20, .48) * (1 - q / s * .8); d = np.array([np.cos(a), 0, np.sin(a)]); f = unit(BACK + d * .7); r = np.cross(UP, f); z = s * Q.uniform(.30, .46); t = tones[Q.integers(len(tones))] * Q.uniform(.75, 1.15); rows.append((c + d * q + UP * y, r * z, UP * z * .95, unit(d * .6 + UP * .9 + BACK * .2), name, Q.integers(8), t * 1.1, t * .62, .28, .03))
    cards(K, rows, g)


def plant(K, c, name, s=None, tone=1.0, n=1, g="sprig", spread=.12, k=None):
    c = np.asarray(c, float); rows = []
    for i in range(n):
        _, _, w, h, m, q = 0, 0, 0, 0, ART[name][5], ART[name][5] * ART[name][3] / ART[name][2]; z = (s or 1.0) * Q.uniform(.75, 1.2); r = ry(Q.uniform(-40, 40)) @ RIGHT; o = np.array([Q.normal(0, spread), 0, Q.normal(0, spread)]) if n > 1 else 0; t = np.ones(3) * tone * Q.uniform(.8, 1.15); rows.append((c + o + UP * (q * z * .5 - .02), r * m * z * .5, UP * q * z * .5, unit(UP + BACK * .35), name, Q.integers(9) if k is None else k[Q.integers(len(k))], t * 1.1, t * .62, .5, .0))
    cards(K, rows, g)


def ivy(K, fr, s0, s1, y0, y1, n=20, tones=(GREEN, OLIVE, LUSH), d=.05, hang=True):
    """Creeper on a wall, thick at the top when it hangs, at the foot when it climbs."""
    rows = []
    for i in range(n): f = Q.random() ** 1.7; y = y1 - (y1 - y0) * f if hang else y0 + (y1 - y0) * f; s = (s0 + s1) / 2 + (s1 - s0) * (Q.random() - .5) * (1 - .45 * f); z = Q.uniform(.20, .36); a = Q.normal(0, .35); r = fr.r * np.cos(a) + UP * np.sin(a); u = np.cross(fr.out, r); t = tones[Q.integers(len(tones))] * Q.uniform(.7, 1.1); rows.append((fr(s, y, d + Q.uniform(0, .07)), r * z, u * z, unit(fr.out + UP * .25 + fr.r * Q.normal(0, .25)), "ivy", Q.integers(4), t, t * .8, .06, .03))
    cards(K, rows)


# --- the drawings --------------------------------------------------------------------------------------------------------------------------------
def sheet():
    """Levels of the atlas as RGBA bytes; smaller copies keep as many leaves as the first."""
    r = np.random.default_rng(5); A = np.zeros((S, S, 4)); Y, X = np.mgrid[0:S, 0:S].astype(float)

    def oval(cv, x, y, a, L, w, v, rib=True, jag=.0):
        m = int(L) + 2; H, W = cv.shape[:2]; y0, y1, x0, x1 = max(0, int(y) - m), min(H, int(y) + m + 1), max(0, int(x) - m), min(W, int(x) + m + 1)
        if y0 >= y1 or x0 >= x1: return
        dx, dy = X[y0:y1, x0:x1] - x, Y[y0:y1, x0:x1] - y; u, q = (dx * np.cos(a) + dy * np.sin(a)) / L, (-dx * np.sin(a) + dy * np.cos(a)) / L; s = np.abs(q) < w * np.sqrt(np.clip(1 - u * u, 0, 1)) * (1 - .45 * u) * (1 + jag * np.cos(u * 14)); c = np.clip(v * (1 + .22 * (q < 0) - (.30 * (np.abs(q) < .07) if rib else 0)), 0, 1); cv[y0:y1, x0:x1, :3][s] = np.repeat(c[s][:, None], 3, 1) * np.array([1, .98, .90]); cv[y0:y1, x0:x1, 3][s] = 1

    def stroke(cv, P, w0, w1, v0, v1, col=(1, 1, 1)):
        P = np.asarray(P, float); H, W = cv.shape[:2]
        for (x0, y0), (x1, y1), t in zip(P, P[1:], np.linspace(0, 1, len(P) - 1)):
            n = int(np.hypot(x1 - x0, y1 - y0) * 1.6) + 1
            for i in range(n + 1):
                x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n; w = max(.5, (w0 + (w1 - w0) * t) / 2); a, b, c, d = int(round(x - w)), int(round(x + w)), int(round(y - w)), int(round(y + w)); a, b, c, d = max(a, 0), max(b, 0), max(c, 0), max(d, 0); cv[c:min(d, H), a:min(b, W), :3] = np.clip((v0 + (v1 - v0) * t) * np.asarray(col), 0, 1); cv[c:min(d, H), a:min(b, W), 3] = 1

    def put(name, k, cv): x, y, w, h, n, m = ART[name]; A[y:y + h, x + k * w:x + (k + 1) * w] = cv
    for k in range(8):
        cv = np.zeros((128, 128, 4))                                                            # a clump of leaves, the lit ones on top
        for _ in range(4): a = r.uniform(0, 6.28); stroke(cv, [(64, 70), (64 + 26 * np.cos(a), 70 + 26 * np.sin(a)), (64 + 46 * np.cos(a + .2), 68 + 46 * np.sin(a + .2))], 3, 1, .20, .28, (1, .85, .7))
        n = 190
        for i in range(n):
            f = i / n; q = 52 * r.random() ** .55; a = r.uniform(0, 6.28); x, y = 64 + q * np.cos(a) * 1.0, 66 + q * np.sin(a) * .92; lit = np.clip(.78 - (y - 64) / 150 - (x - 64) / 420, .3, 1); oval(cv, x, y, a + r.normal(0, .8), r.uniform(6.0, 9.6), r.uniform(.42, .58), lit * (.34 + .50 * f) * r.uniform(.8, 1.2), True, .16)
        put("leaf", k, cv); cv = np.zeros((128, 128, 4))                                       # sprig: twigs that rise from one foot
        for i in range(15):
            a = np.radians(r.normal(-90, 34)); L = r.uniform(50, 108); x0 = 64 + r.normal(0, 9); P = [(x0 + np.cos(a) * L * t + 8 * np.sin(a) * t * t, 126 + np.sin(a) * L * t + 14 * t * t * abs(np.cos(a))) for t in np.linspace(0, 1, 8)]; v = .42 + .5 * i / 15; stroke(cv, P, 2.4, 1, v * .5, v * .7, (1, .86, .7))
            for t in np.linspace(.22, 1, 12):
                j = int(t * 7); x, y = P[j][0] * .5 + P[min(7, j + 1)][0] * .5, P[j][1] * .5 + P[min(7, j + 1)][1] * .5
                for s in (-1, 1): oval(cv, x + s * 5 * np.sin(a), y + r.uniform(-3, 3) - s * 4 * np.cos(a), a + s * r.uniform(.5, 1.1), r.uniform(5, 8.5), .46, v * r.uniform(.7, 1.25) * (.7 + .4 * t))
        put("sprig", k, cv)
    for k in range(4):
        cv = np.zeros((128, 512, 4)); m = 46                                                    # palm leaf from the foot (left) to the tip
        for i in range(m):
            t = .10 + .90 * i / m; x = 8 + 486 * t; l = 62 * np.sin(np.pi * (.16 + .80 * t)) ** .7 + 3
            for sg in (-1, 1): a = sg * (np.radians(62 - 34 * t) + r.normal(0, .07)); v = r.uniform(.62, 1.0) * (.92 if sg < 0 else .78); e = l * r.uniform(.86, 1.05); X1, Y1 = x + np.cos(a) * e, 64 + np.sin(a) * e; stroke(cv, [(x, 64), ((x + X1) / 2, (64 + Y1) / 2 + sg * 1.0), (X1, Y1)], 5.4, 1.4, v * .74, v, (1, 1, .86))
        stroke(cv, [(0, 64), (250, 64), (506, 64)], 6, 1.6, .70, .92, (1.0, .92, .62)); y, x = 256 + (k // 2) * 128, (k % 2) * 512; A[y:y + 128, x:x + 512] = cv
        cv = np.zeros((128, 128, 4))                                                            # corn in the ear
        for i in range(34):
            x = 64 + r.normal(0, 25); b = r.normal(0, 9); H_ = r.uniform(78, 116); v = .44 + .5 * i / 34; P = [(x + b * t * t, 127 - H_ * t) for t in np.linspace(0, 1, 9)]; stroke(cv, P, 2.4, 1.4, v * .55, v * .95, (.92, .92, .62)); [oval(cv, P[-1][0] + (q % 2 - .5) * 3.4, P[-1][1] + q * 2.6, 1.3, 3.8, .5, v * 1.08, False) for q in range(7)]
        put("wheat", k, cv); cv = np.zeros((128, 128, 4))                                       # leafy rows
        for i in range(30): a = np.radians(r.normal(-90, 46)); L = r.uniform(30, 74); x0 = 64 + r.normal(0, 16); v = .42 + .52 * i / 30; stroke(cv, [(x0, 126), (x0 + np.cos(a) * L, 126 + np.sin(a) * L)], 2.4, 1.6, v * .6, v * .8, (.9, 1, .7)); oval(cv, x0 + np.cos(a) * L, 126 + np.sin(a) * L, a, r.uniform(13, 21), r.uniform(.42, .6), v * r.uniform(.85, 1.15), True, .06)
        put("greens", k, cv); cv = np.zeros((128, 128, 4))                                         # creeper
        for i in range(120): q = 54 * r.random() ** .6; a = r.uniform(0, 6.28); x, y = 64 + q * np.cos(a), 62 + q * np.sin(a); L = r.uniform(6, 10); v = (.38 + .5 * i / 120) * r.uniform(.8, 1.15); b = r.uniform(.9, 2.2); [oval(cv, x + np.cos(b + o) * L * .35, y + np.sin(b + o) * L * .35, b + o, L * z, .5, v, True) for o, z in ((-1.0, .72), (1.0, .72), (0, .95))]
        put("ivy", k, cv); cv = np.zeros((96, 128, 4))                                          # fern: arching fronds, brown at the tips
        for i in range(11):
            a = np.radians(np.interp(i, [0, 10], [-168, -12]) + r.normal(0, 8)); L = r.uniform(42, 60); v = r.uniform(.6, .95); P = [(64 + np.cos(a) * L * t, 92 + np.sin(a) * L * 1.35 * t + 46 * t * t * abs(np.cos(a)) ** .5) for t in np.linspace(0, 1, 13)]; stroke(cv, P, 2, 1, v * .5, v * .6, (.9, .8, .5))
            for j in range(2, 13): t = j / 12; l = 13 * np.sin(np.pi * (t * .86 + .14)) + 2; col = np.array([.95, .92, .50]) * (1 - t * .5) + np.array([1.0, .70, .36]) * t * .5; [stroke(cv, [P[j], (P[j][0] + np.cos(a + s * 1.15) * l, P[j][1] + np.sin(a + s * 1.15) * l * .8 + 2)], 3, 1.4, v * .62, v * 1.0, col) for s in (-1, 1)]
        cv[..., :3] = np.clip(cv[..., :3] * 1.35, 0, 1); put("fern", k, cv); cv = np.zeros((128, 64, 4))                                         # reeds
        for i in range(17):
            x = 32 + r.normal(0, 8); b = r.normal(0, 14); H_ = r.uniform(56, 118); v = .45 + .5 * i / 17; P = [(x + b * t * t, 127 - H_ * t) for t in np.linspace(0, 1, 9)]; stroke(cv, P, 4, 1, v * .55, v, (.86, 1.0, .56)); [stroke(cv, [(P[5][0], P[5][1] - q), (P[5][0], P[5][1] + 14 - q)], 4.5, 4.5, v * .5, v * .6, (1, .62, .36)) for q in (0, )] if i % 4 == 1 else None
        put("stalk", k, cv)
    for k in range(6):
        cv = np.zeros((96, 96, 4)); col = [(.62, .78, .34), (.55, .70, .30), (.70, .82, .38), (.98, .84, .52), (.92, .78, .48), (.60, .74, .32)][k]
        for i in range(52): x = 48 + r.normal(0, 14); b = r.normal(0, 17); H_ = r.uniform(22, 82) * (1 - abs(x - 48) / 90); v = .40 + .55 * i / 52; stroke(cv, [(x + b * t * t, 95 - H_ * t) for t in np.linspace(0, 1, 8)], 2.6, 1, v * .5, v * 1.05, col)
        put("grass", k, cv)
    for k in range(3):
        cv = np.zeros((64, 64, 4)); col = [(.96, .94, .90), (.86, .40, .58), (.98, .80, .30)][k]
        for i in range(16): x, H_ = 32 + r.normal(0, 11), r.uniform(18, 50); stroke(cv, [(x, 63), (x + r.normal(0, 4), 63 - H_)], 1.5, 1, .35, .5, (.7, .8, .4)); [oval(cv, x + 3.4 * np.cos(b), 62 - H_ + 3.4 * np.sin(b), b, 3.0, .5, 1.0, False) for b in np.arange(5) * 1.257]; cv[int(61 - H_):int(64 - H_), int(x - 1):int(x + 2), :3] = (.9, .7, .25)
        c = cv[..., 3] > 0; cv[c, :3] = np.where((cv[c, :3].min(1, keepdims=True) > .85), cv[c, :3] * col, cv[c, :3]); put("flower", k, cv)
    want = (A[..., 3] > .5).mean(); prem = np.concatenate([A[..., :3] * A[..., 3:], A[..., 3:]], -1); fill, al, n, levels = A[..., :3].copy(), A[..., 3].copy(), S, []
    for _ in range(6): s = sum(np.roll(fill * al[..., None], q, (0, 1)) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))); w = sum(np.roll(al, q, (0, 1)) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))); m = (al == 0) & (w > 0); fill[m] = (s / np.maximum(w, 1e-6)[..., None])[m]; al = np.where(m, 1.0, al)
    while True:
        alpha = prem[..., 3]
        if n == S: c = fill
        else:
            c = prem[..., :3] / np.maximum(alpha, 1e-4)[..., None]; lo, hi = .02, .95
            for _ in range(14): mid = (lo + hi) / 2; lo, hi = (mid, hi) if (alpha > mid).mean() > want else (lo, mid)
            alpha = np.clip(alpha * .5 / max(lo, .02), 0, 1)
        levels.append((np.clip(np.concatenate([c, alpha[..., None]], -1), 0, 1) * 255 + .5).astype("u1"))
        if n == 1: break
        prem = (prem[0::2, 0::2] + prem[1::2, 0::2] + prem[0::2, 1::2] + prem[1::2, 1::2]) / 4; n //= 2
    return levels


if __name__ == "__main__":
    import sys
    from PIL import Image
    im = sheet()[0]; a = im[..., 3:] / 255.0; Image.fromarray((im[..., :3] * a + np.array([90, 120, 160]) * (1 - a)).astype("u1")).save(sys.argv[1])
