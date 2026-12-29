"""Autumn trees, shrubs, ivy, ferns and grass: cards with small drawings (own atlas, 96 texels per metre). A crown is a cloud of cards whose
normals are those of the whole crown, so it is lit as one body. uv = place in the atlas, mask = how far the wind moves it."""
import numpy as np
from kit import *

S = 1024
# name -> x, y, width, height in texels of the first drawing, drawings side by side, metres across
ART = dict(leaf=(0, 0, 128, 128, 8, 1.25), sprig=(0, 128, 128, 128, 8, .95), fir=(0, 256, 256, 448, 4, 2.6), ivy=(0, 704, 128, 128, 4, .8), fern=(512, 704, 128, 96, 4, .8), grass=(0, 832, 96, 96, 6, .62), stalk=(576, 832, 64, 128, 4, .5), flower=(832, 832, 64, 64, 3, .4))
RIGHT = np.array([.866, 0, .5]); BACK = np.array([-.5, 0, .866])       # of the picture: the camera looks to the north-east
GOLD, ORANGE, RUST, RED, OLIVE, GREEN, PINE = (rgb(c) / .62 for c in ("#b8995a", "#b07f4c", "#97644a", "#94534a", "#838051", "#66714a", "#4c5c4a"))
CROWNS = []                                                                       # middle, radii: what can hide a figure
Q = np.random.default_rng(77)


def cell(name, k):
    x, y, w, h, n, m = ART[name]; x = x + (int(k) % n) * w; e = .6; return (x + e) / S, (y + e) / S, (x + w - e) / S, (y + h - e) / S, m, m * h / w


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


def tree(K, c, h=4.0, tones=(GOLD, ORANGE), wide=.36, dense=1.0, lean=(0, 0), g="wood", bare=.0):
    """Broad-leaved tree: trunk, some boughs, five to seven clouds."""
    c = np.asarray(c, float); top = c + UP * h * .70 + np.array([lean[0], 0, lean[1]]) * h; r = h * .030 + .03; mid = c + (top - c) * .5 + Q.normal(0, .04, 3) * h * [1, 0, 1]
    K.tube("timber", [c - UP * .25, c + UP * .06, c + (mid - c) * .5, mid, top], [r * 1.9, r * 1.35, r * 1.05, r * .85, r * .35], np.array([.74, .70, .66]), 9, 0, g)
    for k in range(4): a = k * 1.57 + Q.uniform(0, 1); d = np.array([np.cos(a), -.18, np.sin(a)]); K.tube("timber", [c + UP * .14, c + d * r * 2.6 + UP * .05, c + d * r * 5 - UP * .1], [r * .8, r * .5, r * .2], np.array([.72, .69, .66]), 6, 0, g)
    n = 6 if h > 3 else 4; W = h * wide
    for k in range(n):
        a = k * 2.399 + Q.uniform(0, .6); f = (k + .5) / n; p = c + UP * h * (.50 + .34 * f) + np.array([np.cos(a), 0, np.sin(a)]) * W * (.62 - .42 * f) + np.array([lean[0], 0, lean[1]]) * h * .8; b = c + (top - c) * (.45 + .4 * f)
        K.tube("timber", [b, (b + p) / 2 + UP * .04 * h, p], [r * .5, r * .36, r * .15], np.array([.74, .70, .66]), 6, 0, g); q = W * Q.uniform(.52, .68); canopy(K, p, (q, q * .74, q), tones, int(34 * dense * max(1, q / .7) ** 1.3), min(1.0, .55 + q * .45))
    q = W * .62; canopy(K, top + UP * h * .10, (q, q * .8, q), tones, int(38 * dense * max(1, q / .7) ** 1.3), min(1.0, .55 + q * .45))


def fir(K, c, h=6.0, tone=1.0, far=False, g="leaf"):
    """Two or three crossed drawings of a whole fir."""
    c = np.asarray(c, float); w = h * .29; rows = []; k = Q.integers(4); yaws = (8, ) if far else (-28, 12, 58)
    for y in yaws: r = ry(y) @ RIGHT; f = np.cross(r, UP); f = f if f @ BACK > 0 else -f; nn = [unit(f * .5 - r * .7 + UP * .25), unit(f * .5 + r * .7 + UP * .25), unit(f * .4 + r * .3 + UP * .9), unit(f * .4 - r * .3 + UP * .9)]; t = PINE * tone * Q.uniform(.85, 1.12); rows.append((c + UP * h * .485, r * w, UP * h * .515, nn, "fir", k, t * 1.1, t * .72, .30, .0))
    cards(K, rows, g); None if far else CROWNS.append((c + UP * h * .42, np.array([w * .55, h * .36, w * .55])))


def far_tree(K, c, h, tone, g="farleaf"):
    """One card for the woods on the slopes."""
    c = np.asarray(c, float); r = ry(Q.uniform(-16, 16)) @ RIGHT; rows = []
    for k in range(3): p = c + UP * h * (.38 + .22 * k) + RIGHT * Q.normal(0, .12) * h; s = h * (.36 - .05 * k); t = tone * Q.uniform(.75, 1.15) * (.72 + .16 * k); rows.append((p + BACK * .1 * k, r * s, UP * s * .92, unit(BACK * .5 + UP * .8 + RIGHT * Q.normal(0, .5)), "leaf", Q.integers(8), t * 1.12, t * .72, .2, .1))
    cards(K, rows, g)


def bush(K, c, s=.7, tones=(OLIVE, GREEN), n=9, g="leaf", name="sprig"):
    c = np.asarray(c, float); rows = []
    for i in range(n):
        a = Q.uniform(0, 6.28); q = np.sqrt(Q.random()) * s * .40; y = s * Q.uniform(.20, .48) * (1 - q / s * .8); d = np.array([np.cos(a), 0, np.sin(a)]); f = unit(BACK + d * .7); r = np.cross(UP, f); z = s * Q.uniform(.30, .46); t = tones[Q.integers(len(tones))] * Q.uniform(.75, 1.15); rows.append((c + d * q + UP * y, r * z, UP * z * .95, unit(d * .6 + UP * .9 + BACK * .2), name, Q.integers(8), t * 1.1, t * .62, .28, .03))
    cards(K, rows, g)


def plant(K, c, name, s=None, tone=1.0, n=1, g="sprig", spread=.12):
    c = np.asarray(c, float); rows = []
    for i in range(n):
        _, _, w, h, m, q = 0, 0, 0, 0, ART[name][5], ART[name][5] * ART[name][3] / ART[name][2]; z = (s or 1.0) * Q.uniform(.75, 1.2); r = ry(Q.uniform(-40, 40)) @ RIGHT; o = np.array([Q.normal(0, spread), 0, Q.normal(0, spread)]) if n > 1 else 0; t = np.ones(3) * tone * Q.uniform(.8, 1.15); rows.append((c + o + UP * (q * z * .5 - .02), r * m * z * .5, UP * q * z * .5, unit(UP + BACK * .35), name, Q.integers(9), t * 1.1, t * .62, .5, .0))
    cards(K, rows, g)


def ivy(K, fr, s0, s1, y0, y1, n=20, tones=(GREEN, OLIVE, RUST), d=.05, hang=True):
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
    for k in range(4):                                                                             # firs, bough by bough from the back
        cv = np.zeros((448, 256, 4)); stroke(cv, [(128, 446), (128, 40)], 9, 2, .26, .3, (1, .8, .66)); items = []; tiers = 23 + k
        for i in range(tiers):
            f = i / (tiers - 1); y0 = 14 + 380 * f ** .94; R_ = (5 + 112 * f ** .82) * r.uniform(.86, 1.08); m = int(6 + 9 * f)
            for j in range(m): a = (j + r.uniform(-.3, .3)) * 2 * np.pi / m + i * 1.1; items.append((i + .8 * np.cos(a), a, y0 + r.uniform(-4, 4), R_ * r.uniform(.78, 1.1), f))
        for key, a, y0, R_, f in sorted(items, key=lambda z: z[0]):
            fr_ = np.cos(a); x1 = np.sin(a) * R_; drop = 10 + 34 * f + fr_ * 12 * f; v = (.44 + .34 * (fr_ > -.3)) * (.92 - .18 * np.sin(a)); m = max(5, int(R_ * .55))
            for t in np.linspace(0, 1, m):
                x, y = 128 + x1 * t, y0 + drop * t ** 1.3 - 8 * t * (1 - t); l = (6 + 15 * f) * np.sin(np.pi * min(t * .8 + .2, 1)) + 3
                for _ in range(3): e = r.uniform(-.9, .9); q = v * r.uniform(.45, 1.1) * (.8 + .3 * t); stroke(cv, [(x, y), (x + e * l * .7 + np.sign(x1) * l * .3, y + l * r.uniform(.4, .95))], 2.4, 1.2, q * .62, q)
        put("fir", k, cv); cv = np.zeros((128, 128, 4))                                         # creeper
        for i in range(120): q = 54 * r.random() ** .6; a = r.uniform(0, 6.28); x, y = 64 + q * np.cos(a), 62 + q * np.sin(a); L = r.uniform(6, 10); v = (.38 + .5 * i / 120) * r.uniform(.8, 1.15); b = r.uniform(.9, 2.2); [oval(cv, x + np.cos(b + o) * L * .35, y + np.sin(b + o) * L * .35, b + o, L * z, .5, v, True) for o, z in ((-1.0, .72), (1.0, .72), (0, .95))]
        put("ivy", k, cv); cv = np.zeros((96, 128, 4))                                          # fern: arching fronds, brown at the tips
        for i in range(11):
            a = np.radians(np.interp(i, [0, 10], [-168, -12]) + r.normal(0, 8)); L = r.uniform(42, 60); v = r.uniform(.6, .95); P = [(64 + np.cos(a) * L * t, 92 + np.sin(a) * L * 1.35 * t + 46 * t * t * abs(np.cos(a)) ** .5) for t in np.linspace(0, 1, 13)]; stroke(cv, P, 2, 1, v * .5, v * .6, (.9, .8, .5))
            for j in range(2, 13): t = j / 12; l = 13 * np.sin(np.pi * (t * .86 + .14)) + 2; col = np.array([.95, .92, .50]) * (1 - t * .5) + np.array([1.0, .70, .36]) * t * .5; [stroke(cv, [P[j], (P[j][0] + np.cos(a + s * 1.15) * l, P[j][1] + np.sin(a + s * 1.15) * l * .8 + 2)], 3, 1.4, v * .62, v * 1.0, col) for s in (-1, 1)]
        cv[..., :3] = np.clip(cv[..., :3] * 1.35, 0, 1); put("fern", k, cv); cv = np.zeros((128, 64, 4))                                         # tall dry stalks with seed heads
        for i in range(17):
            x = 32 + r.normal(0, 8); b = r.normal(0, 14); H_ = r.uniform(56, 118); v = .45 + .5 * i / 17; P = [(x + b * t * t, 127 - H_ * t) for t in np.linspace(0, 1, 9)]; stroke(cv, P, 2, 1, v * .55, v, (.90, .76, .46)); [oval(cv, P[-1][0] + r.uniform(-2, 2), P[-1][1] + q * 2.4, 1.4, 3.6, .5, v, False) for q in range(5)] if i % 2 else None
        put("stalk", k, cv)
    for k in range(6):
        cv = np.zeros((96, 96, 4)); col = [(.86, .78, .40), (.70, .72, .32), (.92, .80, .46), (.78, .74, .36), (.92, .72, .38), (.62, .66, .30)][k]
        for i in range(52): x = 48 + r.normal(0, 14); b = r.normal(0, 17); H_ = r.uniform(22, 82) * (1 - abs(x - 48) / 90); v = .40 + .55 * i / 52; stroke(cv, [(x + b * t * t, 95 - H_ * t) for t in np.linspace(0, 1, 8)], 2.6, 1, v * .5, v * 1.05, col)
        put("grass", k, cv)
    for k in range(3):
        cv = np.zeros((64, 64, 4)); col = [(.95, .92, .86), (.72, .56, .86), (.95, .74, .30)][k]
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
