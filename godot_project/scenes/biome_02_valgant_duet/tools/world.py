"""鉄壁の西門: the whole fortress in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m."""
import numpy as np
from mason import *
from props import *
from board import ROWS, E, W, H, sym, level, slope

SOOT = rgb("#4B4A50"); BLACK = rgb("#65656e"); WARM = rgb("#7a6c60"); SLATE = rgb("#6c737e"); COPE = rgb("#8b8780")
PAVE = rgb("#847d76"); PAVE2 = rgb("#797576"); PAVE3 = rgb("#8c837e"); GROUND = rgb("#7A726A"); ROOF = rgb("#7A3B2E"); FIREBRICK = rgb("#80493a")
AMBER = rgb("#ffae52"); HOT = rgb("#FF7A1E")
WATER = -.80 * E
H1, H2, H3 = E, 2 * E, 3 * E

FIRES = []      # kind, position, energy, reach (static fire channel)
FLAMES = []     # position, width, height
SMOKES = []     # position, scale, strength
SLOTS = {}      # name -> dict(origin, size, note)
POUR = []       # the runner: centre line of the molten iron, from the tap to the moat
PIVOTS = {}
BOXES = []       # tall things a figure can stand behind: x0, y0, z0, x1, y1, z1


def slot(name, origin, note):
    SLOTS[name] = dict(origin=[float(a) for a in origin], note=note); return "slot_" + name


def stone(s=0, y=0):
    """Wall stones: black by family, some burnt brown, some blue as slate."""
    r = R.random(); return WARM * 1.02 if r < .22 else (SLATE if r < .40 else BLACK)


def wtint(k=1.0, wet=None):
    return lambda s, y: np.clip(stone() * k * (1.0 if wet is None else (.62 + .38 * np.clip((y - wet) / .7, 0, 1))), 0, 1)


# --- roofs --------------------------------------------------------------------------------------------------------------
def tiles(M, a, b, c, d, base, row=.21, col=.21, g="world", lift=.022, ragged=.05):
    """Tiled slope: eave a -> b (left to right seen from outside), ridge d -> c."""
    a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d)); L = np.linalg.norm((d + c) / 2 - (a + b) / 2); n = max(2, int(round(L / row))); nr = unit(np.cross(b - a, (d + c) / 2 - (a + b) / 2))
    V, N, U, T, F = [], [], [], [], []
    for k in range(n):
        t0, t1 = k / n - .02, min((k + 1) / n + .10 / n, 1); l0, r0, l1, r1 = a + (d - a) * t0, b + (c - b) * t0, a + (d - a) * t1, b + (c - b) * t1
        w = np.linalg.norm(r0 - l0); m = max(1, int(round(w / col))); s = np.linspace(0, 1, m + 1); s[1:-1] += R.uniform(-.12, .12, m - 1) / m
        for j in range(m):
            if R.random() < ragged * .25: continue
            drop = R.uniform(-.25, .25) * ragged; p0, p1 = l0 + (r0 - l0) * s[j], l0 + (r0 - l0) * s[j + 1]; q0, q1 = l1 + (r1 - l1) * s[j], l1 + (r1 - l1) * s[j + 1]; e = (p0 - q0) * drop
            i = len(V); lf = nr * lift * R.uniform(.8, 1.5); V += [p0 + lf + e, p1 + lf + e, q1, q0, p0 + e - nr * .02, p1 + e - nr * .02]; N += [nr] * 4 + [unit(nr * .2 - UP + unit(p0 - q0) * .6)] * 2
            t = tone(base, .20, .07); t = t * .55 if R.random() < .07 else t
            U += [[0, 0], [col, 0], [col, row], [0, row], [0, 0], [col, 0]]; T += [t * 1.12, t * 1.05, t * .46, t * .46, t * .25, t * .25]; F += [[i, i + 1, i + 2], [i, i + 2, i + 3], [i + 4, i + 5, i + 1], [i + 4, i + 1, i]]
    M.plain(lambda: M.add("roof", V, N, U, F, np.clip(T, 0, 1), .3, g), [a, b, c, d], [[0, 1, 2], [0, 2, 3]], g, "roof")


def spire(M, x, z, y, half, h, base=ROOF, g="world", flare=.16, finial=True, row=.20):
    """Steep square roof with a bell-cast foot, hips and an iron finial."""
    k = half * .80; y1 = y + h * .16
    for lo, hi, y0_, y1_ in ((half + flare, k, y, y1), (k, .035, y1, y + h)):
        q = lambda r, yy: [np.array([x - r, yy, z + r]), np.array([x + r, yy, z + r]), np.array([x + r, yy, z - r]), np.array([x - r, yy, z - r])]
        p, t = q(lo, y0_), q(hi, y1_)
        for i in range(4): tiles(M, p[i], p[(i + 1) % 4], t[(i + 1) % 4], t[i], base, row=row, col=row, g=g)
        for i in range(4): M.beam("iron", p[i] + UP * .01, t[i] + UP * .02, .055, .05, DARK * .85, g=g, mask=.5)
    M.box("wood", (x, y - .035, z), (2 * (half + flare) - .05, .07, 2 * (half + flare) - .05), CHAR * .8, bevel=.015, g=g)
    if finial:
        t = np.array([x, y + h, z]); M.lathe("iron", t - UP * .08, [(0, .07), (.08, .06), (.12, .10), (.18, .06), (.45, .02), (.62, .004)], DARK * 1.2, 8, g=g, mask=.4)


def gable_roof(M, x0, x1, z0, z1, y, h, axis="x", base=ROOF, g="far", over=.35, row=.34):
    """Roof ridge along x or z."""
    if axis == "x":
        zc = (z0 + z1) / 2; e0, e1 = y - over * h / ((z1 - z0) / 2), 0
        A = [np.array(p) for p in ((x0 - over, e0, z1 + over), (x1 + over, e0, z1 + over), (x1 + over, y + h, zc), (x0 - over, y + h, zc), (x1 + over, e0, z0 - over), (x0 - over, e0, z0 - over))]
    else:
        xc = (x0 + x1) / 2; e0 = y - over * h / ((x1 - x0) / 2)
        A = [np.array(p) for p in ((x0 - over, e0, z0 - over), (x0 - over, e0, z1 + over), (xc, y + h, z1 + over), (xc, y + h, z0 - over), (x1 + over, e0, z1 + over), (x1 + over, e0, z0 - over))]
    tiles(M, A[0], A[1], A[2], A[3], base, row=row, col=row, g=g, lift=.03); tiles(M, A[4], A[5], A[3], A[2], base, row=row * 1.4, col=row * 1.6, g=g, lift=.03)
    d = unit(A[2] - A[3]); L = np.linalg.norm(A[2] - A[3]); n = int(L / .45)
    for i in range(n): M.box("roof", A[3] + d * L * (i + .5) / n + UP * .03, (L / n - .02, .12, .22) if axis == "x" else (.22, .12, L / n - .02), tone(base * .85, .15), bevel=.05, g=g)


# --- ground -------------------------------------------------------------------------------------------------------------
def lie(x, z):
    """Height of the open land round the fortress (0 on the board)."""
    x, z = np.asarray(x, float), np.asarray(z, float); p = np.stack([x, 0 * x, z], -1)
    out = np.maximum(np.maximum(-x - .3, x - 20.3), np.maximum(z - 26.2, 0)); k = np.clip(out / 7, 0, 1)
    h = k * (fbm(p * .16, 3, 5) - .42) * 2.4 + .05 * (fbm(p * .9, 2, 9) - .5) * np.clip(out + .5, 0, 1)
    for cx, cz, r, a in ((-11, 8, 5.5, 2.0), (-15, 17, 6, 2.2), (-9, -6, 6, 2.6), (-18, 3, 8, 3.4), (30, 27, 6, 1.6), (6, 35, 6, .7), (27, 38, 7, 1.2), (-10, 30, 6, 1.0)):
        q = np.hypot(x - cx, (z - cz) * 1.1) / r; h = np.maximum(h, a * np.clip(1 - q, 0, 1) ** 1.15 * (.86 + .28 * noise3(p * .8 + cx)))
    return h


def moat(x, z):
    """True where there is water: in front of the gate and round the west side."""
    wob = .16 * np.sin(x * 1.3 + 1) + .12 * np.sin(x * 2.9)
    front = (z > 17.6) & (z < 20.96 + np.where((x < -1) | (x > 21), wob * 2, 0)) & (x > -5.4)
    side = (x > -5.4 + .22 * np.sin(z * 1.1) + .15 * np.sin(z * 2.7)) & (x < .2) & (z < 20.9) & (z > -24)
    return front | side


def land(M):
    """Gravel, cinders and slag from the forecourt to the horizon."""
    def sheet(x0, x1, z0, z1, s, g, skip):
        xs, zs = np.arange(x0, x1 + s / 2, s), np.arange(z0, z1 + s / 2, s); X, Z = np.meshgrid(xs, zs); P = np.stack([X, 0 * X, Z], -1)
        on = (X > -.5) & (X < 20.5) & (Z < 26.5)
        Y = np.where(on, .010 + .035 * (fbm(P * 2.1, 3, 2) - .5), lie(X, Z)) - .055 * np.exp(-((np.abs(X - 2.5) - .30) / .10) ** 2) * (np.abs(X) < 9)
        for rut in (8.72, 11.12): Y -= .06 * np.exp(-((X - rut - .25 * np.sin(Z * .5)) / .13) ** 2) * (Z > 21)
        bank = moat(X, Z); Y = np.where(bank, np.minimum(Y, WATER - .35), Y); P[..., 1] = Y
        n1, n2 = fbm(P * .55, 3, 3), fbm(P * 3.1, 2, 4); t = GROUND[None, None] * (.70 + .52 * n1 + .22 * (n2 - .5))[..., None]
        t = t * np.where((n1 > .56)[..., None], [1.02, .97, .90], [1, 1, 1.02]); wetb = np.exp(-np.clip(Y - WATER, 0, 9) / .22) * (Y < .0); t = t * (1 - .45 * wetb[..., None])
        gras = np.clip((fbm(P * .35, 3, 8) - .50) * 6, 0, 1) * np.where(on, .55, 1); t = t * (1 - gras[..., None] * .55) + rgb("#5f6040") * gras[..., None] * .55 * (.8 + .5 * n2[..., None])
        c = len(xs); f = []
        for i in range(len(zs) - 1):
            for j in range(c - 1):
                cx, cz = xs[j] + s / 2, zs[i] + s / 2
                if skip(cx, cz): continue
                a = i * c + j; f += [[a, a + 1, a + c + 1], [a, a + c + 1, a + c]]
        n = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); used, inv = np.unique(np.array(f), return_inverse=True)
        M.add("gravel", P.reshape(-1, 3)[used], n.reshape(-1, 3)[used], P[..., [0, 2]].reshape(-1, 2)[used], inv.reshape(-1, 3), np.clip(t, 0, 1).reshape(-1, 3)[used], .3, g)
    fort = lambda x, z: (x > -1.2) and z < 18
    near = lambda x, z: -1 < x < 21 and 20.5 < z < 27
    sheet(-1, 21, 20.5, 27, .25, "world", lambda x, z: 8.02 < x < 11.98 and 21.05 < z < 25.95 and False)
    sheet(-34, 48, -26, 50, .5, "far", lambda x, z: fort(x, z) or near(x, z) or (moat(np.array(x), np.array(z)) and moat(np.array(x + .6), np.array(z)) and moat(np.array(x - .6), np.array(z)) and moat(np.array(x), np.array(z + .6)) and moat(np.array(x), np.array(z - .6))))


def forecourt(M):
    for z in range(21, 26):                    # the old road to the gate, half swallowed by gravel
        for x in range(8, 12):
            r = R.random(); M.flags(x, z, .035, PAVE * rgb("#fff4e6") * .92, sink=.05, spread=.14, cuts=None if r > .2 else 6)
    for x in np.arange(-5, 26, .62):           # edge of the moat
        if 8.8 < x < 11.2 or 1.7 < x < 3.0: continue
        M.box("stone", (x + .3, -.10 + R.uniform(-.04, .02), 20.86 + R.uniform(-.05, .05)), (.58, .34, .40), tone(COPE * .82, .14), ry(R.uniform(-4, 4)), bevel=.04, jit=.012, chip=.45)
        M.box("stone", (x + .1, -.50, 20.80), (.60, .42, .40), tone(BLACK * .9, .2), bevel=.04, jit=.012)
    for x0, x1 in ((8.62, 8.98), (11.02, 11.38)):      # bridge heads
        for k in range(4): M.box("stone", ((x0 + x1) / 2, -.95 + k * .30, 20.86), (x1 - x0, .28, .52), tone(stone(), .1), bevel=.035, jit=.006, chip=.2)
        M.box("stone", ((x0 + x1) / 2, .22, 20.86), (.44, .14, .58), tone(COPE, .08), bevel=.03)
    M.box("stone", (10, -.17, 20.98), (2.3, .22, .22), tone(COPE * .9, .06), bevel=.03)
    for x, s in ((8.80, -1), (11.20, 1)):
        p = lantern(M, (x, .28, 20.92), 1.15, s); FIRES.append(("lamp", p, 1.2, 3.6))
    # what the last assault left behind
    M.at = None
    crate(M, (16.30, 0, 23.30), .46, 14); crate(M, (16.80, 0, 23.36), .38, -8); crate(M, (16.42, .46, 23.28), .34, 38); barrel(M, (16.86, 0, 23.80), lie=20); shield(M, (16.22, .24, 23.66), ry(8) @ rx(-22), .44)
    crate(M, (3.30, 0, 24.24), .50, -12); barrel(M, (3.74, 0, 24.36)); sack(M, (3.28, 0, 24.74)); sack(M, (3.62, 0, 24.80), .30); barrel(M, (3.34, .5, 24.22), .16, .36)
    for x, z, a in ((13.6, 21.6, 20), (5.4, 21.7, -14)): mantlet(M, (x, 0, z), a)
    for _ in range(26):
        x, z = R.uniform(4.2, 19.6), R.uniform(21.2, 25.8); a = R.uniform(0, 6.28); arrow(M, (x, 0, z))
    for x, z in ((0.5, 23.5), (1.5, 23.45), (0.45, 24.5), (1.5, 24.55), (0.5, 25.5), (1.45, 25.5)):
        bush(M, (x + R.uniform(-.1, .1), 0, z + R.uniform(-.1, .1)), R.uniform(.36, .46)); tuft(M, (x + R.uniform(-.4, .4), 0, z + .3), .34)
    for _ in range(95):
        x, z = R.uniform(-.5, 20.5), R.uniform(21.1, 26.6)
        if 7.8 < x < 12.2 and R.random() < .7: continue
        s = R.uniform(.06, .19); M.rock((x, s * .15, z), (s * 1.4, s, s * 1.2), tone(rgb("#77726e") if R.random() < .7 else rgb("#4c4648"), .2), sub=0, g="detail")
        if R.random() < .42: tuft(M, (x + .1, 0, z), R.uniform(.16, .30), ("#7a7448", "#8a7a4a", "#6b6d42")[R.integers(3)])
    for x, z, a, t in ((14.6, 24.7, 35, 12), (6.3, 23.2, -20, -10), (18.6, 22.2, 70, 8)): shield(M, (x, .07, z), ry(a) @ rx(-82 + t), .46, col=BANNER if x > 8 else rgb("#2f5d46"))
    for x, z in ((12.9, 24.9), (18.3, 25.2), (5.1, 25.3)): rubble(M, (x, 0, z), 6, .5, .17)
    # rails: from the ore road over the trestle and through the wicket to the furnace
    rail(M, [(2.5, z, .03) for z in np.arange(26.8, 21, -.6)] + [(2.5, 21.0, .035), (2.5, 18.0, .035)])


def mantlet(M, c, yaw):
    M.at = (ry(yaw), np.asarray(c, float)); t = tone(OLD, .08)
    for i in range(6): M.beam("wood", (-.55 + i * .22, .02, .02), (-.55 + i * .22 + R.uniform(-.02, .02), 1.02 + R.uniform(-.16, .08), -.26), .20, .05, tone(t, .14), up=(0, .3, 1))
    for y in (.28, .74): M.beam("wood", (-.68, y, .07 - y * .27), (.68, y + .02, .07 - y * .27), .08, .06, t * .8)
    for s in (-.4, .4): M.beam("wood", (s, .78, -.18), (s, .02, -.70), .07, .07, t * .85)
    M.at = None
    for _ in range(4): s, y = R.uniform(-.5, .5), R.uniform(.3, .85); p = ry(yaw) @ np.array([s, y, .06 - y * .27]) + c; spear_arrow(M, p, ry(yaw) @ unit(np.array([R.uniform(-.2, .2), .45, 1])))


def spear_arrow(M, p, d):
    p = np.asarray(p, float); M.beam("wood", p - d * .04, p + d * .42, .022, .022, OLD * 1.2, g="detail", caps=False); u = unit(np.cross(d, UP))
    M.beam("cloth", p + d * .33, p + d * .45, .075, .008, rgb("#b9b2a2"), up=np.cross(u, d), g="detail", caps=False); M.beam("cloth", p + d * .33, p + d * .45, .075, .008, rgb("#8c2430"), up=u, g="detail", caps=False)


def arrow(M, c): a = R.uniform(-.7, .7); spear_arrow(M, np.asarray(c, float), unit(np.array([a * .5, 1.0, .55 + R.uniform(-.3, .3)])))


def rail(M, pts, gauge=.44, g="world", sleepers=True, lift=0.0):
    P = np.array([[x, y + lift, z] for x, z, y in pts], float); d = unit(np.gradient(P, axis=0)); s = np.cross(d, UP); s = unit(s)
    for k in (-1, 1):
        Q = P + s * k * gauge / 2
        for a, b in zip(Q[:-1], Q[1:]): M.beam("iron", a, b, .05, .05, IRON * 1.15, g=g, mask=.55, step=.6, caps=False)
    if sleepers:
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        for t in np.arange(.15, L[-1], .42):
            p = np.array([np.interp(t, L, P[:, i]) for i in range(3)]); q = np.array([np.interp(t, L, s[:, i]) for i in range(3)]); M.beam("wood", p - q * .36 - UP * .035, p + q * .36 - UP * .035, .14, .05, tone(CHAR * 1.35, .14), g=g)


def trestle(M):
    """The ore bridge (tiles p): planks, rails and a timber frame down to the water."""
    for z in np.arange(18.02, 21.02, .2): M.beam("wood", (2.03, -.045, z + .1), (2.97, -.045 + R.uniform(-.008, .008), z + .1 + R.uniform(-.01, .01)), .185, .06, tone(OLD * .95, .16))
    for x in (2.14, 2.86):
        M.beam("wood", (x, -.15, 17.95), (x, -.15, 21.1), .12, .16, tone(CHAR * 1.3, .06)); M.beam("wood", (x + (.12 if x > 2.5 else -.12), .055, 18.05), (x + (.12 if x > 2.5 else -.12), .055, 20.98), .07, .08, tone(CHAR * 1.5, .06))
    for z in (18.75, 20.15):
        for s in (-1, 1): M.beam("wood", (2.5 + s * .34, -.2, z), (2.5 + s * .52, -1.5, z), .14, .14, tone(CHAR * 1.35, .08))
        M.beam("wood", (2.02, -.24, z), (2.98, -.24, z), .13, .13, tone(CHAR * 1.3, .08)); M.beam("wood", (2.12, -.30, z + .06), (2.94, -1.0, z + .06), .07, .08, tone(CHAR * 1.4, .08))
    for a, b in ((18.75, 20.15), (20.15, 18.75)): M.beam("wood", (2.06, -.28, a), (2.02, -.98, b), .07, .08, tone(CHAR * 1.4, .08))


# --- walls and wards -------------------------------------------------------------------------------------------------------
def floors(M):
    hall = {(9, 1), (10, 1), (9, 2), (10, 2), (9, 3), (10, 3), (9, 4), (10, 4)}
    for z in range(1, 17):
        for x in range(W):
            s = sym(x, z)
            if s in "#TKEHGsuvrLlDp~" or s == " " or s == "m": continue
            y = level(x, z)
            if y == H1:
                near = np.clip(1 - np.hypot(x + .5 - 13.5, z + .5 - 13.8) / 6, 0, 1); b = PAVE * (1 - .20 * near) * np.array([1.0, .975, .95])
                if s in "nw" or (x, z) in ((10, 13), (12, 14), (10, 14), (14, 14)) and R.random() < .8: iron_floor(M, x, z, y); continue
                M.flags(x, z, y, b, mask=.25 * near)
            elif y == H2: M.flags(x, z, y, PAVE2 if (x + z) % 7 else PAVE2 * [1.06, .96, .90], spread=.11)
            else: M.flags(x, z, y, (PAVE3 * (1.03 if (x + z) % 2 else .93)) if 4 <= x <= 15 else PAVE3 * .98, cuts=(0 if (x + z) % 2 or (x, z) in hall else None) if 4 <= x <= 15 else None, spread=.07)
    for x in range(15, 19):                  # plinth of the furnace
        for z in (13, 14): M.box("stone", (x + .5, H1 - .06, z + .5), (.985, .14, .985), tone(WARM * .8, .08), bevel=.03, drop="D")
    F = 9.5, 8.5                             # the guard post in the middle ward
    M.lathe("stone", (F[0], H2, F[1]), [(-.05, .47), (.05, .47), (.07, .44)], tone(COPE * 1.02, .03), 16, cap=(False, True)); M.lathe("iron", (F[0], H2 + .068, F[1]), [(0, .40), (.012, .39), (.012, .33), (0, .32)], DARK * 1.4, 16, cap=(False, False)); 
    for a in range(0, 360, 90): d = ry(a + 45) @ np.array([.46, 0, 0]); M.lathe("iron", (F[0] + d[0], H2, F[1] + d[2]), [(0, .06), (.05, .045), (.34, .04), (.38, .07), (.44, .05), (.48, .01)], DARK * 1.3, 7, mask=.3)


def iron_floor(M, x, z, y):
    for a in (0, .5):
        M.box("iron", (x + a + .25, y - .04, z + .5), (.475, .09, .955), tone(IRON * .95, .10), bevel=.018, drop="D", mask=R.uniform(.25, .7))
        for u in (.07, .43):
            for v in (.08, .5, .92): M.lathe("iron", (x + a + u, y + .002, z + v), [(0, .026), (.014, .018), (.018, .004)], IRON * 1.2, 6, cap=(False, False), mask=.4, g="detail")


def steps(M, x0, x1, z0, z1, y0, y1, n, base, side=True, g="world"):
    """Stairs rising to the north (from z1 up to z0)."""
    for i in range(n):
        h = (y1 - y0) / n; zc = z1 - (z1 - z0) * (i + .5) / n; m = max(1, int(round((x1 - x0) / .55))); e = np.linspace(x0, x1, m + 1); e[1:-1] += R.uniform(-.10, .10, m - 1)
        for j in range(m):
            M.box("pave", ((e[j] + e[j + 1]) / 2, y0 + h * (i + 1) - h / 2, zc + .012), (e[j + 1] - e[j] - .012, h, (z1 - z0) / n + .035), tone(base * (1 + .05 * (i % 2)), .09), bevel=.030, jit=.004, drop="DB", chip=.25, g=g)


def foot(M, x0, x1, z0, z1, y, base):
    """Paving between the last tile and the face of a wall."""
    n = max(1, int(round((x1 - x0) / .55)))
    for i in range(n): a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n; M.box("pave", ((a + b) / 2, y - .07 + R.uniform(-.008, .004), (z0 + z1) / 2), (b - a - .016, .14, z1 - z0 - .012), tone(base * .86, .12), bevel=.026, drop="D", chip=.2)


def retaining(M, z, y0, y1, gaps, soot=None, arcade=True):
    """The terrace wall that fills a '#' row: face to the south, low parapet on top."""
    fr = south(0, 0, z + .74); edge = [0] + [e for g in gaps for e in g] + [W]; runs = list(zip(edge[::2], edge[1::2]))
    for a, b in runs:
        foot(M, a, b, z + .70, z + 1.0, y0, PAVE)
        M.wall(fr, a, b, y0 - .06, y1 + .02, BLACK, tint=wtint(1.04), course=.24, chip=.12)
        M.coping(fr, a, b, y1 + .0, COPE, w=.40, h=.11, over=.07)
        for k in range(int(np.ceil((b - a) / .5))): M.box("stone", ((a + min(b, a + (k + 1) * .5)) / 2 + k * .25 * (0 if b - a < 1 else 1), y1 + .045, z + .24), (min(.49, b - a), .10, .50), tone(BLACK * 1.15, .10), bevel=.025, drop="D", chip=.1)
        M.merlons(Frame((0, 0, z + .70), (1, 0, 0)), a + .06, b - .06, y1 + .10, BLACK * .94, w=.56, gap=.24, h=.15, t=.22, ruin=.12)
        M.wall(fr, a, b, y0 - .06, y0 + .14, WARM, course=.2, long=(.4, .7), depth=.3, back=False) if False else None
        for s in np.arange(np.ceil(a), b + .01, 1.0):
            if s - a < .25 or b - s < .25: continue
            if int(s) % 2 == 0: M.buttress(fr, s, y0 - .02, y1 - .10, BLACK * 1.06, w=.26, out=.22, steps=2)
    return runs


def curtain(M):
    """The outer wall on row 17: battered foot in the moat, parapet no higher than a man, so the yard stays visible."""
    z = 17.96; fr = south(0, 0, z); top = H1 + .52
    def keep(s, y, hs, hh): return not (2.02 - hs < s < 2.98 + hs and .0 < y < H1 + .75) and not (8.95 < s < 11.05 and y > -.20)
    for a, b in ((-1, 9.0), (11.0, 24.0)):
        M.wall(fr, a, b, -1.25, top, BLACK, tint=wtint(1.04, WATER), keep=keep, course=.27, long=(.38, .74), depth=.34, batter=.075, chip=.16, mask=lambda s, y: float(np.clip(.95 - (y - WATER) * 1.1, 0, .9)))
        for y0 in (.02,): M.wall(fr, a, b, y0, y0 + .12, COPE * .72, keep=keep, course=.12, long=(.5, .8), depth=.40, d=0) if False else None
    M.wall(fr, 8.9, 11.1, -1.25, -.20, BLACK, tint=wtint(.95, WATER), course=.26, batter=.075, mask=.6)
    for a, b in ((-.2, 2.0), (3.0, 6.0), (7.0, 8.05), (11.95, 13.0), (14.0, 19.0), (20.0, 23.6)):
        for i in range(max(1, int((b - a) / .6))):       # wall walk
            n = max(1, int((b - a) / .6)); M.box("pave", (a + (b - a) * (i + .5) / n, H1 + .20, 17.42), ((b - a) / n - .014, .30, .80), tone(PAVE2 * .82, .10), bevel=.025, chip=.1)
        M.coping(fr, a, b, H1 + .50, COPE, w=.36, h=.10, over=.06); M.merlons(fr, a + .02, b - .02, H1 + .60, BLACK * .90, w=.52, gap=.26, h=.30, t=.24, d=.02, ruin=.14)
        M.wall(Frame((0, 0, 17.02), (-1, 0, 0)), -b, -a, H1 - .05, H1 + .33, BLACK, course=.2, back=False)
        for i in range(int((b - a) / .3)): M.box("stone", fr(a + .15 + i * .3, H1 + .40, .07), (.15, .16, .20), tone(BLACK * 1.1, .12), fr.m, bevel=.03, drop="B")
    for s in (-.05, 3.35, 5.0, 14.98, 16.6, 18.2, 21.0, 22.6): M.buttress(Frame((0, 0, z + .16), (1, 0, 0)), s, -1.2, H1 + .22, BLACK * 1.08, w=.36, out=.34, steps=3, mask=.35)
    for s in (4.2, 15.8, 17.4, 21.8): loop(M, fr, s, .42, .09)
    for s in (1.0, 14.4, 18.6): spout(M, fr, s, -.18)
    for s, w, L in ((7.52, .62, 1.75), (12.48, .62, 1.75)): banner(M, fr, s, H1 + .50, w, L, d=.20)
    for s in (4.2, 16.6): banner(M, fr, s, H1 + .46, .50, 1.25, d=.22, crested=False)
    # the wicket for the ore carts
    f2 = south(0, 0, 18.02); t = CHAR * 1.3
    for s in (2.02, 2.98): M.beam("wood", f2(s, -.1, -.02), f2(s, H1 + .62, -.02), .16, .20, tone(t, .05)); M.beam("wood", (s, .5, 17.1), (s, H1 + .55, 17.1), .13, .14, tone(t, .05))
    M.beam("wood", f2(1.80, H1 + .62, 0), f2(3.20, H1 + .62, 0), .24, .17, tone(t, .05)); M.beam("wood", (1.88, H1 + .60, 17.1), (3.12, H1 + .60, 17.1), .15, .14, tone(t, .05))
    for x in np.arange(1.9, 3.15, .2): M.beam("wood", (x, H1 + .73, 18.14), (x, H1 + .69, 16.98), .19, .04, tone(OLD * .85, .14))
    for i in range(6):                                          # the ramp behind it (tile r)
        z1 = 18 - i / 6; M.beam("wood", (2.06, (i + .5) / 6 * H1 - .02, z1 - .083), (2.94, (i + .5) / 6 * H1 - .02, z1 - .083), .16, .05, tone(OLD * .95, .12), up=(0, 1, 1))
    for s in (2.0, 3.0): M.wall(west(s, 0, 0) if s == 3.0 else east(s, 0, 0), 17.0 if s == 3.0 else -18.0, 18.0 if s == 3.0 else -17.0, -.1, H1 + .25, BLACK, course=.25)
    rail(M, [(2.5, 18.0, .04), (2.5, 17.0, H1 + .035)], sleepers=False); rail(M, [(2.5, 17.0, H1 + .012), (2.5, 13.6, H1 + .012), (2.62, 13.0, H1 + .012), (3.0, 12.62, H1 + .012), (3.6, 12.5, H1 + .012), (14.9, 12.5, H1 + .012)], sleepers=False)


def loop(M, fr, s, y, d=0.0, g="world"):
    M.box("glow", fr(s, y, d + .02), (.07, .46, .02), rgb("#241a16"), fr.m, bevel=.004, mask=0, g=g); M.box("glow", fr(s, y + .06, d + .02), (.20, .07, .02), rgb("#241a16"), fr.m, bevel=.004, mask=0, g=g)
    for e in (-1, 1): M.box("stone", fr(s + e * .13, y, d + .02), (.10, .60, .09), tone(COPE * .9, .08), fr.m, bevel=.02, drop="B", g=g)
    M.box("stone", fr(s, y + .33, d + .03), (.40, .10, .12), tone(COPE * .9, .08), fr.m, bevel=.02, drop="B", g=g)


def spout(M, fr, s, y):
    M.box("stone", fr(s, y, .16), (.24, .18, .34), tone(COPE * .75, .08), fr.m, bevel=.04, drop="B"); M.box("glow", fr(s, y + .02, .335), (.11, .07, .01), rgb("#14181a"), fr.m, bevel=.002, mask=0)


def tower(M, x, z, y0, y1, half=.47, roof=None, g="world", batter=0.0, light=True, face="SW", corners=True, banners=()):
    """Square tower on one tile. Only the faces the camera can see get stones; the others get a dark core."""
    BOXES.append([x - half, y0, z - half, x + half, y1 + (roof * .55 if roof else .3), z + half])
    M.box("stone", (x, (y0 + y1) / 2, z), (half * 2 - .12, y1 - y0, half * 2 - .12), BLACK * .5, bevel=.02, g=g, drop="D")
    for f, c in ((south(x, 0, z + half), "S"), (west(x - half, 0, z), "W"), (east(x + half, 0, z), "E"), (north(x, 0, z - half), "N")):
        if c not in face:
            M.wall(f, -half, half, max(y0, y1 - 1.0), y1, BLACK, tint=wtint(1.0), course=.27, long=(.3, .5), depth=.2, g=g, back=False); continue
        M.wall(f, -half, half, y0, y1, BLACK, tint=wtint(1.06, WATER if y0 < 0 else None), course=.26, long=(.26, .46), depth=.24, batter=batter, g=g, chip=.12, mask=(lambda s, y: float(np.clip(.95 - (y - WATER) * 1.1, 0, .9))) if y0 < 0 else 0.0)
    n = int((y1 - y0) / .30)
    for sx in (-1, 1):                                          # quoins
        for sz in (-1, 1):
            if sx > 0 and sz < 0: continue
            for i in range(n):
                q = .20 if (i + (sx > 0)) % 2 else .13; M.box("stone", (x + sx * (half - q / 2 + .025), y0 + (y1 - y0) * (i + .5) / n, z + sz * (half - (.33 - q) / 2 + .025)), (q, (y1 - y0) / n - .014, .33 - q), tone(COPE * .74, .10), bevel=.022, jit=.004, g=g, chip=.12)
    for k, (yy, o) in enumerate(((y1 - .02, .06), (y1 + .08, .11))): M.box("stone", (x, yy + .04, z), (half * 2 + o * 2, .09, half * 2 + o * 2), tone(COPE * (.8 + .16 * k), .05), bevel=.025, g=g)
    if roof: spire(M, x, z, y1 + .16, half + .04, roof, g=g)
    else:
        for f in (south(x, 0, z + half + .10), west(x - half - .10, 0, z), east(x + half + .10, 0, z), north(x, 0, z - half - .10)):
            for i in range(3): e = (half + .10) * 2 / 3; M.box("stone", f(-half - .10 + e * (i + .5), y1 + .25, -.085), (e - .012, .17, .17), tone(BLACK * 1.05, .10), f.m, bevel=.025, drop="D", g=g)
            M.merlons(f, -half - .10, half + .10, y1 + .33, BLACK * .90, w=.42, gap=.26, h=.20, t=.18, g=g)
        M.box("pave", (x, y1 + .12, z), (half * 2 - .05, .10, half * 2 - .05), PAVE2 * .7, bevel=.02, g=g)


def towers(M):
    tower(M, .5, 17.5, -1.2, 3.3 * E, roof=1.75, batter=.02); tower(M, 19.5, 17.5, -1.2, 3.3 * E, roof=1.75, batter=.02)
    for x in (6.5, 13.5):                                       # beside the gate: low, open, each with a fire basket
        tower(M, x, 17.5, -1.2, 2.02 * E, batter=.02)
        g = slot("brazier_gate_" + ("west" if x < 10 else "east"), (x, 2.02 * E + .17, 17.5), "鉄籠の篝火（直径0.6×高さ1.0m・炎は別に出る）"); fire(M, (x, 2.02 * E + .17, 17.5), .95, g, 2.6, 5.6)
        fr = south(0, 0, 18.0); window_slit(M, fr, x, .55)
    for x in (.5, 6.5, 13.5, 19.5): tower(M, x, 5.5, H2 - .1, H3 + (1.25 if x in (6.5, 13.5) else 1.0) * E, roof=1.55 if x in (6.5, 13.5) else 1.4, half=.46)
    for x in (6.5, 13.5): banner(M, south(0, 0, 5.98), x, H3 + 1.05, .56, 1.75, d=.10); window_slit(M, west(x - .48, 0, 0), 5.5, H3 + .55)
    for x, s in ((.5, 1), (19.5, -1)): watch(M, x, 6.5)


def window_slit(M, fr, s, y, lit=.75):
    M.plate("glow", fr, [(s - .055, y - .2), (s + .055, y - .2), (s + .055, y + .14), (s, y + .24), (s - .055, y + .14)], .0, AMBER, d0=.035, mask=lit)
    for e in (-1, 1): M.box("stone", fr(s + e * .10, y, .03), (.09, .46, .09), tone(COPE * .9, .06), fr.m, bevel=.02, drop="B")
    for e in (-1, 1): M.box("stone", fr(s + e * .055, y + .25, .03), (.18, .08, .10), tone(COPE * .9, .06), fr.m @ rz(-e * 48), bevel=.02, drop="B")


def watch(M, x, z):
    """Lookout on tile H: a stone foot and a timber hutch."""
    BOXES.append([x - .47, H2, z - .47, x + .47, H2 + 1.9, z + .47])
    M.box("stone", (x, H2 + .2, z), (.92, .4, .92), BLACK * .6, bevel=.02)
    for f in (south(x, 0, z + .47), west(x - .47, 0, z)): M.wall(f, -.47, .47, H2, H2 + .55, BLACK, tint=wtint(1.1), course=.27, depth=.2)
    M.box("wood", (x, H2 + .60, z), (1.0, .09, 1.0), CHAR * 1.3, bevel=.02)
    for sx in (-1, 1):
        for sz in (-1, 1): M.beam("wood", (x + sx * .42, H2 + .6, z + sz * .42), (x + sx * .42, H2 + 1.45, z + sz * .42), .10, .10, tone(CHAR * 1.35, .08))
    for f in (south(x, 0, z + .42), west(x - .42, 0, z)):
        for i in range(4): M.beam("wood", f(-.42, H2 + .70 + i * .11, .0), f(.42, H2 + .70 + i * .11, .0), .03, .10, tone(OLD * .75, .14), up=UP)
    M.box("glow", (x, H2 + 1.12, z), (.10, .14, .10), AMBER, bevel=.02, mask=.9); FIRES.append(("lamp", np.array([x, H2 + 1.12, z]), .8, 3.0))
    spire(M, x, z, H2 + 1.45, .50, .95, flare=.12)


def fire(M, c, h, g, energy, reach):
    p = brazier_mesh(M, c, h, g); FIRES.append(("fire", p + UP * .14, energy, reach)); FLAMES.append((p, .42 * h, .62 * h))


def west_side(M):
    """The four levels in profile: battered walls down to the water on the west face."""
    fr = west(-.16, 0, 0); lv = [(-9.0, .45, H3 + 1.7), (.45, 5.0, H3), (5.0, 11.4, H2), (11.4, 17.0, H1)]
    for a, b, y in lv:
        M.wall(fr, a, b, -1.3, y + .02, BLACK, tint=wtint(1.05, WATER), course=.29, long=(.40, .80), depth=.34, batter=.10, chip=.14, mask=lambda s, yy: float(np.clip(.95 - (yy - WATER) * .8, 0, .9)))
        if y <= H3: M.coping(fr, a, b, y, COPE, w=.34, h=.10, over=.06); M.merlons(fr, a + .04, b - .04, y + .10, BLACK * .90, w=.52, gap=.28, h=.19, t=.20, d=.0, ruin=.2)
        else: M.coping(fr, a, b, y, COPE, w=.5, h=.12, over=.08); M.merlons(fr, a, b, y + .12, BLACK * .92, w=.44, gap=.34, h=.36, t=.28, ruin=.1)
        for s in np.arange(a + 1.1, b - .3, 2.3): M.buttress(Frame((-.16 - .10 * (y + .2), 0, 0), (0, 0, 1)), s, -1.3, y - .35, BLACK * 1.1, w=.46, out=.55 + .06 * y, steps=3, mask=.3)
        for s in np.arange(a + 2.2, b - .3, 2.3):
            if y > H1: loop(M, Frame((-.16 - .10 * .9, 0, 0), (0, 0, 1)), s, y - .95, .04)
    for z, y in ((5.0, H2), (11.4, H1)):             # stepped ends
        top = y + E; M.wall(south(0, 0, z), -.42, .02, y, top + .02, BLACK, tint=wtint(), course=.25, long=(.2, .42))
    for z, y in ((3.3, H3 - .1), (8.7, H2 - .1)): banner(M, Frame((-.16 - .06, 0, 0), (0, 0, 1)), z, y, .66, 1.9, d=.16)
    for z in (2.0, 7.6, 13.2): spout(M, Frame((-.20 - .10 * 1.6, 0, 0), (0, 0, 1)), z, .0)


def ladder(M, x, z0, z1, y0, y1):
    t = DARK * 1.55
    for s in (-.19, .19): M.beam("iron", (x + s, y0, z1), (x + s, y1 + .30, z0 - .06), .05, .06, t, mask=.5, step=.4)
    for i in range(6): k = (i + .6) / 6.0; M.beam("iron", (x - .19, y0 + (y1 - y0) * k, z1 + (z0 - z1) * k), (x + .19, y0 + (y1 - y0) * k, z1 + (z0 - z1) * k), .04, .04, t * 1.15, mask=.4, caps=False)


def wards(M):
    floors(M)
    retaining(M, 11, H1, H2, [(4, 6), (14, 16), (18, 19)]); retaining(M, 5, H2, H3, [(0, 2), (6, 7), (8.98, 11.02), (13, 14), (19, 20)])
    for x0, x1, z, y0 in ((4, 6, 11, H1), (14, 16, 11, H1)):
        steps(M, x0 + .13, x1 - .13, z, z + 1, y0, y0 + E, 5, PAVE)
        for s in (x0 + .06, x1 - .06):
            for i in range(4): M.box("stone", (s, y0 + .16 + i * .235, z + .87 - i * .24), (.17, .40, .30), tone(COPE * .86, .09), bevel=.03, chip=.2)
    steps(M, 9.02, 10.98, 5, 6, H2, H3, 6, PAVE3 * 1.02)
    for s in (8.80, 11.20):
        for i in range(4): M.box("stone", (s, H2 + .17 + i * .24, 5.88 - i * .24), (.32, .44, .30), tone(COPE * .92, .08), bevel=.035, chip=.2)
        M.box("stone", (s, H2 + .33, 5.98), (.44, .66, .36), tone(BLACK * 1.2, .06), bevel=.04); M.box("stone", (s, H2 + .70, 5.98), (.52, .10, .44), tone(COPE, .05), bevel=.03)
        g = slot("brazier_stair_" + ("west" if s < 10 else "east"), (s, H2 + .75, 5.98), "鉄籠の篝火（直径0.6×高さ1.0m・炎は別に出る）"); fire(M, (s, H2 + .75, 5.98), .88, g, 2.4, 5.2)
    for x, z, y in ((18.5, 11, H1), (1.5, 5, H2)):          # iron ladders in their recesses
        M.wall(south(0, 0, z + .26), x - .5, x + .5, y - .05, y + E + .02, BLACK, tint=wtint(.98), course=.25)
        M.coping(south(0, 0, z + .26), x - .5, x + .5, y + E - .0, COPE, w=.3, h=.05, over=.03)
        for e, f in ((x - .5, east(x - .5, 0, 0)), (x + .5, west(x + .5, 0, 0))): s = (-(z + .74), -(z + .26)) if e < x else (z + .26, z + .74); M.wall(f, s[0], s[1], y - .05, y + E + .1, BLACK, tint=wtint(), course=.25, long=(.2, .4))
        for a in (0, .5): M.flags(x - .5, z, y, PAVE * .9, cuts=[(0, .27, .5, 1), (.5, .27, 1, 1)]) if a == 0 else None
        ladder(M, x, z + .24, z + .86, y, y + E)
    M.wall(south(0, 0, 5.74), 0, 0, H2, H3, BLACK) if False else None


def gatehouse(M):
    BOXES.append([9.0, 0, 17.4, 11.0, 2.6 * E, 18.0])
    fr = south(0, 0, 17.98); top = 2.45 * E
    g = slot("gate_door", (10.0, 0, 17.62), "城門（鉄格子と門扉・幅1.9×奥行0.3×高さ1.8m・南が正面）")
    # arch and the wall above it
    o = M.arch(fr, 10.0, -.02, 1.92, 1.78, COPE * .92, band=.24, depth=.42, d=.10, pointed=True)
    half = lambda y: 1.0 if y < .9 else np.interp(y, [.9, 1.3, 1.62, 1.86], [1.0, .84, .52, 0])
    M.wall(fr, 9.0, 11.0, .9, top, BLACK, tint=wtint(1.06), keep=lambda s, y, hs, hh: abs(s - 10) > half(y - hh) + .06 or y - hh > 1.86, course=.24, depth=.40, back=False)
    M.wall(Frame((0, 0, 17.44), (-1, 0, 0)), -11.0, -9.0, 1.0, top, BLACK, course=.25, back=False, keep=lambda s, y, hs, hh: y > 1.75)
    for a, b in ((9.0, 9.3), (10.7, 11.0)): M.box("stone", ((a + b) / 2, .0, 17.7), (.3, .3, .5), BLACK * .6, bevel=.02)
    M.box("stone", (10, top - .22, 17.70), (2.0, .44, .46), BLACK * .55, bevel=.02, drop="F")
    M.coping(fr, 8.98, 11.02, top, COPE, w=.60, h=.10, over=.07, step=.5); M.merlons(fr, 9.02, 10.98, top + .10, BLACK * .94, w=.26, gap=.17, h=.24, t=.24, d=.04)
    for i in range(7): M.box("stone", fr(9.12 + i * .293, top - .10, .08), (.13, .18, .20), tone(COPE * .8, .08), fr.m, bevel=.03, drop="B")
    gc = slot("gate_crest", (10.0, 1.54 * E, 18.10), "城門紋章（金床と三つの火・幅0.7×高さ0.9×厚み0.1m・南が正面）"); crest(M, Frame((0, 0, 18.10), (1, 0, 0)), 10.0, 2.02, .72, g=gc)
    tower(M, 8.5, 17.52, -1.2, 2.36 * E, half=.43, batter=.02, face="SWE"); notch(M)
    for x in (8.5, 11.5):
        y = 2.30; s = 1 if x < 10 else -1
        if x > 10: M.beam("iron", (11.14, H1 + .3, 17.94), (11.14, 2.52, 17.94), .10, .10, DARK * 1.25, mask=.5); M.beam("iron", (11.14, 2.46, 17.98), (11.70, H1 + .5, 17.60), .07, .06, DARK * 1.25, mask=.5); M.beam("iron", (11.0, 2.46, 17.94), (11.30, 2.46, 17.94), .10, .09, DARK * 1.35, mask=.4)
        M.box("iron", (x + s * .30, y, 18.02), (.24, .26, .16), DARK * 1.1, bevel=.03, mask=.5); M.lathe("iron", (x + s * .42, y, 18.10), [(-.05, .11), (-.03, .08), (.03, .08), (.05, .11)], DARK * 1.4, 10, rot=rz(90), mask=.3)
    PIVOTS["chain_top"] = [[8.92, 2.30, 18.12], [11.08, 2.30, 18.12]]
    # leaves behind a half-raised portcullis
    t = CHAR * 1.45
    for s in (-1, 1):
        for i in range(5):
            x = 10 + s * (.09 + i * .185); hgt = np.interp(abs(x - 10), [0, .5, .8, .96], [1.78, 1.60, 1.30, 1.0]); M.beam("wood", (x, .0, 17.56), (x, hgt, 17.56), .178, .08, tone(t, .12), up=(0, 0, 1), g=g)
        for y in (.24, .80, 1.24): M.beam("iron", (10 + s * .04, y, 17.62), (10 + s * (.94 if y < 1.2 else .74), y, 17.62), .09, .03, DARK * 1.25, up=UP @ rx(90), g=g, mask=.5); [M.lathe("iron", (10 + s * (.12 + .2 * k), y, 17.635), [(0, .035), (.025, .02), (.03, .004)], IRON * 1.4, 6, rot=rx(90), g=g, cap=(False, False), mask=.2) for k in range(5 if y < 1.2 else 4)]
        M.tube("gold", [(10 + s * .12, .72, 17.66), (10 + s * .16, .64, 17.70), (10 + s * .12, .56, 17.66), (10 + s * .08, .64, 17.68), (10 + s * .12, .72, 17.66)], .018, BRASS * 1.2, 5, g=g)
    for i in range(8): x = 9.13 + i * .249; h0 = 1.05; h1 = np.interp(abs(x - 10), [0, .5, .8, .96], [1.86, 1.66, 1.36, 1.1]); M.beam("iron", (x, h0, 17.76), (x, h1, 17.76), .055, .055, DARK * 1.3, g=g, mask=.6); M.tube("iron", [(x, h0 + .02, 17.76), (x, h0 - .13, 17.76)], [.035, .003], DARK * 1.5, 4, .4, g)
    for y in (1.12, 1.36, 1.60): w = np.interp(y, [1.0, 1.3, 1.62, 1.86], [.96, .82, .5, .05]); M.beam("iron", (10 - w, y, 17.79), (10 + w, y, 17.79), .05, .05, DARK * 1.3, g=g, mask=.6)
    # the passage and its stairs
    steps(M, 9.03, 10.97, 16, 17, 0, H1, 5, PAVE * .96)
    for x in range(9, 11): M.flags(x, 17, .0, PAVE * .85, cuts=[(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, 1, 1)])
    for x0 in (8, 11):
        if x0 == 8:
            M.wall(west(8.06, 0, 0), 16.02, 17.0, H1 - .02, H1 + .36, BLACK, tint=wtint(1.1), course=.19); M.box("stone", (8.5, H1 + .16, 16.5), (.84, .36, .92), BLACK * .8, bevel=.02)
            for i in range(2): M.box("stone", (8.26 + i * .49, H1 + .40, 16.5), (.47, .10, .98), tone(COPE, .07), bevel=.03)
            M.wall(west(9.0, 0, 0), 16.0, 17.0, -.05, H1 + .34, BLACK, tint=wtint(), course=.25)
        else:
            basin(M)
            M.wall(west(11.02, 0, 0), 16.0, 17.0, -.05, H1 + .28, BLACK, tint=wtint(), course=.25)
    barrel(M, (8.40, H1 + .44, 16.62), .15, .34); crate(M, (8.72, H1 + .44, 16.40), .24, 12)


def drawbridge(M):
    """Hinge at z = 18.04; modelled lying down, rotated by the stage."""
    PIVOTS["bridge"] = [10.0, -.06, 18.04]; g = "bridge"
    for z in np.arange(18.05, 21.0, .245):
        c = tone(OLD * .98, .17, .05); M.beam("wood", (9.06, -.055, z + .12), (10.94, -.055 + R.uniform(-.006, .006), z + .12), .232, .11, c, g=g, step=.5)
        for x in (9.30, 10.70): M.lathe("iron", (x, .004, z + .12), [(0, .028), (.012, .018), (.016, .003)], IRON * 1.3, 5, cap=(False, False), g=g)
    for x in (9.30, 10.70): M.beam("iron", (x, .004, 18.06), (x, .004, 20.98), .10, .014, DARK * 1.35, g=g, mask=.55)
    for x in (9.05, 10.95): M.beam("wood", (x, .0, 18.05), (x, .0, 21.0), .11, .20, tone(CHAR * 1.55, .05), g=g); M.lathe("iron", (x, .10, 20.72), [(-.02, .07), (.05, .05), (.09, .02)], DARK * 1.5, 8, g=g)
    for x in (9.35, 10.0, 10.65): M.beam("wood", (x, -.18, 18.10), (x, -.18, 20.9), .14, .14, tone(CHAR * 1.3, .05), g=g)
    for z in (18.3, 19.5, 20.7): M.beam("iron", (9.02, -.13, z), (10.98, -.13, z), .09, .04, DARK * 1.2, g=g, mask=.5)
    PIVOTS["chain_low"] = [[9.05, .10, 20.72], [10.95, .10, 20.72]]
    M.at = None


def notch(M):
    """Tile (11,17): the wall is cut open here; the slag runs through the notch and falls into the moat."""
    fr = south(0, 0, 17.98); lipz = H1 - .10
    M.wall(fr, 11.0, 12.0, -1.25, lipz, BLACK, tint=wtint(1.04, WATER), course=.27, long=(.3, .55), depth=.40, batter=.075, mask=lambda s, y: float(np.clip(.95 - (y - WATER) * 1.1, 0, .9)))
    for a, b in ((11.02, 11.26), (11.74, 11.98)):
        M.wall(fr, a, b, lipz, H1 + .42, BLACK, tint=wtint(1.08), course=.24, long=(.3, .5), depth=.40); M.box("stone", ((a + b) / 2, H1 + .47, 17.56), (b - a + .05, .10, .98), tone(COPE, .05), bevel=.03, chip=.2)
        for y in (0, 1): M.box("stone", ((a + b) / 2, H1 + .06 + y * .24, 17.36), (b - a, .23, .60), tone(stone(), .1), bevel=.03)
    for x in (11.24, 11.76): M.box("iron", (x, H1 + .06, 17.60), (.05, .30, 1.06), DARK * 1.3, bevel=.015, mask=.7)
    M.box("coal", (11.5, H1 - .20, 17.5), (.52, .06, 1.1), rgb("#3a2f2c"), bevel=.01)
    M.box("iron", (11.5, H1 - .17, 18.16), (.54, .07, .34), DARK * 1.3, rx(14), bevel=.02, mask=.7)
    for x in (11.25, 11.75): M.box("iron", (x, H1 - .06, 18.14), (.05, .20, .34), DARK * 1.35, rx(14), bevel=.015, mask=.7); M.tube("iron", [(x, H1 + .02, 18.26), (x, H1 + .16, 18.22), (x, H1 + .30, 18.04)], [.045, .035, .008], DARK * 1.5, 6, .3)
    PIVOTS["lip"] = [11.5, H1 - .11, 18.30]
    for z in (17.18, 17.52, 17.86): M.beam("iron", (11.20, H1 + .20, z), (11.80, H1 + .20, z), .05, .04, DARK * 1.35, mask=.7, caps=False)


# --- the furnace and the runner ------------------------------------------------------------------------------------------------
TAP = (15.05, 13.5)


def runner(M):
    """Trough of the molten iron through the m tiles, the basin in the wall and the lip above the moat."""
    line = [(15.35, 13.5), (11.86, 13.5), (11.64, 13.56), (11.54, 13.70), (11.5, 13.95), (11.5, 16.12)]; y = H1; w = .30
    for x in range(11, 15):                        # tiles m of row 13: kerbs north and south of the trough
        a0, a1 = (x, x + 1) if x > 11 else (11.98, 12.0)
        if x > 11:
            for zc in (13.10, 13.90): iron_strip(M, (x + .5, y - .045, zc), (.955, .10, .20 - .02)); M.box("stone", (x + .5, y - .10, 13.5 + (.33 if zc > 13.5 else -.33)), (.97, .22, .10), tone(COPE * .74, .08), bevel=.03, chip=.2)
    iron_strip(M, (11.5, y - .045, 13.10), (.955, .10, .18)); iron_strip(M, (11.10, y - .045, 13.58), (.18, .10, .78)); M.box("stone", (11.62, y - .10, 13.17), (.75, .22, .10), tone(COPE * .74, .08), bevel=.03); M.box("stone", (11.17, y - .10, 13.66), (.10, .22, .62), tone(COPE * .74, .08), bevel=.03)
    M.box("stone", (11.90, y - .10, 13.90), (.16, .22, .20), tone(COPE * .7, .08), bevel=.04); M.box("stone", (11.24, y - .10, 13.24), (.18, .22, .18), tone(COPE * .7, .08), ry(45), bevel=.04)
    for z in (14, 15):
        for xc in (11.10, 11.90): iron_strip(M, (xc, y - .045, z + .5), (.18, .10, .955)); M.box("stone", (11.5 + (.33 if xc > 11.5 else -.33), y - .10, z + .5), (.10, .22, .97), tone(COPE * .74, .08), bevel=.03, chip=.2)
    M.box("coal", (13.4, y - .23, 13.5), (3.9, .06, .62), rgb("#3a2f2c"), bevel=.01); M.box("coal", (11.5, y - .23, 14.8), (.62, .06, 2.9), rgb("#3a2f2c"), bevel=.01)
    for x in np.arange(12.1, 15.0, .25): M.beam("iron", (x, y - .025, 13.21), (x, y - .025, 13.79), .045, .045, DARK * 1.35, mask=.8, caps=False)
    for z in np.arange(14.05, 16.0, .25): M.beam("iron", (11.21, y - .025, z), (11.79, y - .025, z), .045, .045, DARK * 1.35, mask=.8, caps=False)
    for k in (15, 45, 75): a = np.radians(k); M.beam("iron", (11.83 - .32 * np.cos(a), y - .025, 13.83 - .32 * np.sin(a)), (11.83 - .80 * np.cos(a), y - .025, 13.83 - .80 * np.sin(a)), .045, .045, DARK * 1.35, mask=.8, caps=False)
    POUR.extend([[x, y, z] for x, z in line])
    # handwheel of the tap (tile n) and its pipe
    n = np.array([12.42, y, 15.30]); M.lathe("iron", n, [(0, .17), (.05, .16), (.08, .08), (.52, .06), (.56, .10), (.64, .09)], DARK * 1.3, 10, mask=.4); M.box("iron", n + UP * .02, (.42, .05, .42), IRON, bevel=.015, mask=.6)
    a = np.linspace(0, 2 * np.pi, 15); M.tube("iron", np.stack([n[0] + .22 * np.cos(a), n[1] + .70 + .16 * np.sin(a), n[2] + .06 + .15 * np.sin(a)], 1), .026, BANNER * 1.1, 6, .1)
    for k in range(3): b = k * np.pi / 3; v = np.array([.22 * np.cos(b), .16 * np.sin(b), .15 * np.sin(b)]); M.beam("iron", n + [0, .70, .06] - v, n + [0, .70, .06] + v, .025, .025, BANNER * .9, caps=False)
    M.tube("iron", [n + [0, .10, -.02], n + [-.30, .10, -.02], n + [-.42, .06, -.02], n + [-.50, -.05, -.02]], .05, DARK * 1.4, 7, .6)


def iron_strip(M, c, s):
    M.box("iron", c, s, tone(IRON * .92, .08), bevel=.018, drop="D", mask=R.uniform(.4, .8)); L = max(s[0], s[2]); ax = 0 if s[0] > s[2] else 2
    for k in np.linspace(-.42, .42, 4): p = np.array(c, float); p[ax] += k * L; p[1] += s[1] / 2; M.lathe("iron", p, [(0, .024), (.012, .016), (.015, .003)], IRON * 1.25, 5, cap=(False, False), g="detail", mask=.3)


def basin(M):
    """Tile (11,16): the casting basin. Its pool is part of the runner mesh; from here the slag leaves through the wall."""
    y = H1; c = (11.52, 16.50)
    for f, s0, s1 in ((west(11.04, 0, 0), 16.02, 17.0), (east(11.98, 0, 0), -17.0, -16.02)): M.wall(f, s0, s1, y - .05, y + .20, BLACK, tint=wtint(1.1), course=.25, back=False)
    for sx in (-1, 1): M.box("stone", (c[0] + sx * .40, y + .12, c[1] + .02), (.17, .30, .94), tone(COPE * .86, .06), bevel=.035, chip=.3)
    for sx in (-1, 1): M.box("stone", (c[0] + sx * .34, y + .12, 16.08), (.12, .30, .16), tone(COPE * .8, .06), bevel=.03)
    M.box("coal", (c[0], y - .20, c[1]), (.7, .05, .9), rgb("#3a2f2c"), bevel=.01)
    for sx in (-1, 1): M.beam("iron", (c[0] + sx * .40, y + .28, 16.10), (c[0] + sx * .40, y + .28, 16.96), .06, .03, DARK * 1.4, mask=.5)


def furnace(M):
    """Tiles E: the blast furnace (replaceable), and next to it the blowing house with its chimney and flywheel."""
    BOXES.extend([[15.1, H1, 13.1, 17.0, H1 + 3.6, 14.9], [17.1, H1, 13.1, 18.95, H1 + 1.9, 14.95], [18.1, H1, 13.2, 18.75, H1 + 4.8, 13.9]])
    x0, x1, z0, z1 = 15.06, 17.04, 13.04, 14.94; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; y0, y1 = H1, H1 + 3.25
    g = slot("furnace_core", (cx, H1, cz), "溶鉱炉コア（幅2.0×奥行1.9×高さ3.8m・湯口は西面の北寄り、床から0〜1.0m）")
    taper = lambda y: np.interp(y, [y0, y0 + 1.25, y1], [0.0, .06, .36])
    def body(fr, half):
        for k in range(13):                              # brick courses, leaning in
            ya, yb = y0 + (y1 - y0) * k / 13, y0 + (y1 - y0) * (k + 1) / 13; ta, tb = taper(ya), taper(yb); n = 9; s = np.linspace(-1, 1, n)
            P = np.stack([fr(s * (half - ta), np.full(n, ya), np.full(n, -ta)), fr(s * (half - tb), np.full(n, yb), np.full(n, -tb))]); soot = np.clip((ya - y0) / 3.2, 0, 1); t = FIREBRICK * (1.30 - .30 * soot) * R.uniform(.93, 1.07)
            U = np.stack([np.stack([s * half + 2, np.full(n, ya)], 1), np.stack([s * half + 2, np.full(n, yb)], 1)]); M.sheet("brick", P, t, mask=.25 + .5 * soot, g=g, uv=U)
    fw, fs = west(x0 + .02, 0, cz), south(cx, 0, z1 - .02); body(fw, (z1 - z0) / 2 - .02); body(fs, (x1 - x0) / 2 - .02)
    body(east(x1 - .02, 0, cz), (z1 - z0) / 2 - .02); body(north(cx, 0, z0 + .02), (x1 - x0) / 2 - .02)
    n = 11
    for sx, sz in ((-1, 1), (1, 1), (-1, -1)):
        for i in range(n):
            y = y0 + (y1 - y0) * (i + .5) / n; t = taper(y); q = .34 if i % 2 else .22; M.box("stone", (cx + sx * ((x1 - x0) / 2 - t - q / 2 + .04), y, cz + sz * ((z1 - z0) / 2 - t - (.56 - q) / 2 + .04)), (q, (y1 - y0) / n - .012, .56 - q), tone(stone() * 1.12, .10), bevel=.03, jit=.006, g=g, chip=.15)
    for y in (1.32, 2.05, 2.78):                                    # iron ties
        t = taper(y0 + y); a, b = (x1 - x0) / 2 - t + .06, (z1 - z0) / 2 - t + .06
        for p, q in (((-a, b), (a, b)), ((-a, -b), (-a, b)), ((a, b), (a, -b))): M.beam("iron", (cx + p[0], y0 + y, cz + p[1]), (cx + q[0], y0 + y, cz + q[1]), .05, .10, DARK * 1.25, g=g, mask=.6)
        for s in (-.55, 0, .55): M.lathe("iron", (cx - a - .02, y0 + y, cz + s * b), [(0, .05), (.03, .035), (.04, .006)], IRON * 1.2, 6, rot=rz(90), g=g, cap=(False, False), mask=.3); M.lathe("iron", (cx + s * a, y0 + y, cz + b + .02), [(0, .05), (.03, .035), (.04, .006)], IRON * 1.2, 6, rot=rx(90), g=g, cap=(False, False), mask=.3)
    t = taper(y1) - .06; a, b = (x1 - x0) / 2 - t, (z1 - z0) / 2 - t      # crown
    M.box("stone", (cx, y1 + .05, cz), (a * 2 + .16, .14, b * 2 + .16), tone(COPE * .7, .04), bevel=.03, g=g); M.lathe("iron", (cx, y1 + .10, cz), [(0, .66), (.10, .70), (.34, .60), (.36, .50), (.10, .46)], DARK * 1.2, 14, g=g, cap=(False, False), mask=.7)
    M.lathe("glow", (cx, y1 + .22, cz), [(0, .47), (.04, .25), (.05, .02)], HOT, 12, g=g, mask=.95, cap=(False, False))
    for k in range(8): an = k * np.pi / 4; M.beam("iron", (cx + .62 * np.cos(an), y1 + .10, cz + .62 * np.sin(an)), (cx + .70 * np.cos(an), y1 + .56, cz + .70 * np.sin(an)), .07, .06, DARK * 1.3, g=g, mask=.6)
    fire_p = np.array([cx, y1 + .55, cz]); FIRES.append(("throat", fire_p, 3.2, 7.5)); FLAMES.append((np.array([cx, y1 + .22, cz]), .85, 1.05)); SMOKES.append((np.array([cx, y1 + .9, cz]), 1.0, .85))
    # the two mouths on the west face
    fm = west(x0 - .02, 0, 0); o = M.arch(fm, 13.5, y0 - .02, .74, .98, COPE * .80, band=.20, depth=.34, d=.12, g=g, pointed=False)
    M.plate("glow", fm, o, 0, HOT, d0=.03, mask=1.0, g=g); M.box("iron", fm(13.5, y0 + 1.04, .16), (1.18, .12, .16), DARK * 1.2, fm.m, bevel=.03, g=g, mask=.6)
    for s in (-1, 1): M.beam("iron", fm(13.5 + s * .50, y0, .12), fm(13.5 + s * .50, y0 + .98, .12), .09, .10, DARK * 1.2, up=fm.out, g=g, mask=.6)
    FIRES.append(("mouth", np.array([x0 - .28, y0 + .42, 13.5]), 3.4, 9.0))
    o2 = M.arch(fm, 14.46, y0 + .20, .40, .56, COPE * .75, band=.13, depth=.28, d=.10, g=g, pointed=False); M.plate("glow", fm, o2, 0, HOT * [1, .8, .6], d0=.03, mask=.55, g=g)
    for k in range(4): M.beam("iron", fm(14.46 - .15 + k * .10, y0 + .20, .10), fm(14.46 - .15 + k * .10, y0 + .72, .10), .035, .035, DARK, g=g, up=fm.out, mask=.6, caps=False)
    # south: stoke hole with an iron door, tools and a coal bin under the ties
    fd = south(0, 0, z1 + .0); o3 = M.arch(fd, 15.78, y0 + .02, .66, .80, COPE * .75, band=.16, depth=.22, d=.07, g=g, pointed=False); M.plate("iron", fd, o3, .03, DARK * 1.05, d0=.0, g=g, mask=.7)
    for y in (.20, .52): M.beam("iron", fd(15.48, y0 + y, .05), fd(16.08, y0 + y, .05), .05, .025, DARK * 1.5, g=g, mask=.4)
    M.box("glow", fd(15.78, y0 + .40, .04), (.030, .60, .02), HOT, fd.m, bevel=.002, mask=.8, g=g); M.box("glow", fd(15.78, y0 + .07, .05), (.50, .05, .02), HOT, fd.m, bevel=.002, mask=.8, g=g)
    FIRES.append(("seam", np.array([15.78, y0 + .30, z1 + .22]), .7, 2.6))
    # blowing house
    a0, a1 = 17.10, 18.94; fh = south(0, 0, z1 - .02); M.wall(fh, a0, a1, y0 - .02, y0 + 1.55, BLACK, tint=wtint(1.12), keep=lambda s, y, hs, hh: abs(s - 18.32) > .34 + hs * .4 or y > y0 + 1.02, course=.25)
    M.wall(east(a1 + .02, 0, 0), -z1, -z0, y0 - .02, y0 + 1.5, BLACK, course=.3, long=(.5, .8)); M.wall(north(0, 0, z0 + .02), -a1, -a0, y0, y0 + 1.5, BLACK, course=.3, long=(.5, .8))
    o = M.arch(fh, 18.32, y0, .62, 1.0, COPE * .82, band=.14, depth=.24, d=.06, pointed=False); M.plate("glow", fh, o, 0, HOT * [1, .85, .7], d0=-.20, mask=.42); FIRES.append(("seam", np.array([18.32, y0 + .5, z1 + .15]), .9, 2.8))
    tiles(M, (a0 - .05, y0 + 1.48, z1 + .18), (a1 + .15, y0 + 1.48, z1 + .18), (a1 + .15, y0 + 2.42, z0 + .1), (a0 - .05, y0 + 2.42, z0 + .1), ROOF, row=.20, col=.21); M.beam("wood", (a0 - .02, y0 + 1.45, z1 + .13), (a1 + .12, y0 + 1.45, z1 + .13), .09, .10, CHAR * 1.2)
    M.wall(west(a0 + .02, 0, 0), z0 + .1, z1, y0 + 1.5, y0 + 2.35, BLACK, course=.25, keep=lambda s, y, hs, hh: y < y0 + 1.48 + (z1 - s) * .5) 
    # chimney
    qx, qz = 18.42, 13.55
    for f in (south(qx, 0, qz + .33), west(qx - .33, 0, qz), east(qx + .33, 0, qz), north(qx, 0, qz - .33)):
        n = 12
        for k in range(n):
            ya, yb = y0 + 1.6 + k * .28, y0 + 1.6 + (k + 1) * .28; s = np.linspace(-.33, .33, 4); P = np.stack([f(s, np.full(4, ya), 0), f(s, np.full(4, yb), 0)]); M.sheet("brick", P, FIREBRICK * (1.22 - .04 * k), mask=.2 + .06 * k, uv=np.stack([np.stack([s + 1, 0 * s + ya], 1), np.stack([s + 1, 0 * s + yb], 1)]))
    ct = y0 + 1.6 + 12 * .28
    for y, o in ((y0 + 2.75, .05), (ct - .55, .05), (ct - .02, .10), (ct + .09, .05)): M.box("stone", (qx, y, qz), (.66 + 2 * o, .11, .66 + 2 * o), tone(BLACK * 1.2, .05), bevel=.03)
    for y in (y0 + 3.3, y0 + 4.0): M.box("iron", (qx, y, qz), (.70, .06, .70), DARK * 1.2, bevel=.01, mask=.7)
    SMOKES.append((np.array([qx, ct + .2, qz]), .8, 1.0))
    # blast pipe
    P = [(17.35, y0 + 2.0, 14.35), (17.35, y0 + 2.62, 14.35), (17.28, y0 + 2.86, 14.35), (17.05, y0 + 2.98, 14.35), (16.70, y0 + 2.98, 14.35)]; M.tube("iron", P, .13, DARK * 1.45, 10, .6)
    for p in (P[0], P[1], P[3]): M.lathe("iron", np.array(p) - UP * .03, [(0, .17), (.06, .17)], DARK * 1.6, 10, mask=.4) if p[0] == 17.35 else M.lathe("iron", np.array(p), [(-.03, .17), (.03, .17)], DARK * 1.6, 10, rot=rz(90), mask=.4)
    PIVOTS["flywheel"] = [17.62, y0 + .66, z1 + .02]; flywheel(M)


def flywheel(M):
    c = np.array(PIVOTS["flywheel"]) + [0, 0, -.02]; t = DARK * 1.35; a = np.linspace(0, 2 * np.pi, 25)
    M.tube("iron", c + np.stack([.42 * np.cos(a), .42 * np.sin(a), 0 * a], 1), .042, t, 6, .5, "flywheel"); M.lathe("iron", c, [(-.05, .10), (.05, .10), (.07, .05)], t * 1.2, 10, rot=rx(90), g="flywheel")
    for k in range(6): b = k * np.pi / 3; v = np.array([np.cos(b), np.sin(b), 0]); M.beam("iron", c, c + v * .42, .05, .035, t, up=(0, 0, 1), g="flywheel", mask=.5, caps=False)
    for k in range(20): b = k * np.pi / 10; v = np.array([np.cos(b), np.sin(b), 0]); M.box("iron", c + v * .47, (.05, .06, .06), t, rz(np.degrees(b)), bevel=.01, g="flywheel", mask=.4)


def winch(M):
    """Tile w: the windlass of the drawbridge."""
    c = np.array([7.5, H1, 15.24]); t = tone(CHAR * 1.6, .04)
    for s in (-1, 1): M.beam("wood", c + [s * .38, 0, -.17], c + [s * .38, .66, 0], .09, .09, t); M.beam("wood", c + [s * .38, 0, .17], c + [s * .38, .66, 0], .09, .09, t); M.beam("wood", c + [s * .38, .03, -.22], c + [s * .38, .03, .22], .10, .07, t)
    M.beam("wood", c + [-.42, .30, .10], c + [.42, .30, .10], .05, .06, t)
    p = c + [0, .56, 0]; PIVOTS["winch"] = list(map(float, p)); g = "winch"; M.lathe("wood", p, [(-.33, .13), (.33, .13)], tone(OLD, .05), 10, rot=rz(90), g=g); M.lathe("iron", p, [(-.47, .035), (.47, .035)], DARK * 1.5, 7, rot=rz(90), g=g)
    for k in np.arange(-.26, .27, .058): M.lathe("iron", p + [k, 0, 0], [(-.022, .150), (0, .168), (.022, .150)], DARK * 1.5, 10, rot=rz(90), g=g, cap=(False, False), mask=.4)
    for s in (-1, 1):
        for k in range(4): b = k * np.pi / 2 + .3; v = np.array([0, np.cos(b), np.sin(b)]); M.beam("wood", p + [s * .46, 0, 0], p + [s * .46, 0, 0] + v * .30, .035, .035, OLD * 1.1, g=g, caps=True)
    M.chain(c + [.18, .42, .10], (8.30, H1 + .52, 16.9), DARK * 1.6, sag=.10)
    M.at = None


# --- dressing of the wards ------------------------------------------------------------------------------------------------------
def dress(M):
    y = H1
    cart(M, (3.46, y, 13.34), 4); crate(M, (3.78, y, 13.74), .28, 20, g="world"); ingots(M, (5.42, y, 14.30), (4, 3), 8); barrel(M, (5.78, y, 14.58), .16, .40); crate(M, (5.24, y, 14.66), .26, -14)
    chest(M, (1.5, y, 13.34), 0); chest(M, (18.5, H3, 3.32), 0)
    coal_heap(M, (13.55, y, 11.90), .26, .18, n=10); 
    for x, z in ((6.8, 11.88), (16.45, 11.88), (1.2, 11.88), (11.6, 11.88)): barrel(M, (x, y, z), .13, .32)
    for x in (7.6, 12.6): rack_small(M, (x, y, 11.86))
    for x in (2.7, 9.0, 10.9, 17.4): lamp_wall(M, south(0, 0, 11.74), x, y + .68)
    y = H2
    for (x, z), k in (((7, 8), 0), ((12, 8), 1), ((6, 9), 2), ((13, 9), 3)):
        c = np.array([x + .5, y, z + .32])
        if k == 0: crate(M, c + [-.20, 0, 0], .42, 6); crate(M, c + [.22, 0, .04], .34, -12); crate(M, c + [-.16, .42, 0], .28, 30)
        if k == 1: barrel(M, c + [-.22, 0, 0], .18, .46); barrel(M, c + [.16, 0, -.04], .18, .46, open_=True); barrel(M, c + [-.02, 0, .30], .15, .38)
        if k == 2: ingots(M, c + [0, 0, .05], (4, 3), -6)
        if k == 3: rack(M, c, 0); sack(M, c + [.30, 0, .30], .28)
    for x, n in ((3.5, "west"), (16.5, "east")):
        g = slot("ballista_" + n, (x, y, 8.46), "重弩砲台（幅1.9×奥行1.6×高さ1.0m・南向き）"); ballista(M, (x, y, 8.46), g)
    for x in (3.5, 8.6, 11.4, 16.6): lamp_wall(M, south(0, 0, 5.74), x if x not in (8.6, 11.4) else x + (-.35 if x < 10 else .35), y + .66)
    for x in (4.4, 15.7, 17.6): barrel(M, (x, y, 5.88), .13, .32)
    y = H3
    for x in (6.5, 13.5): flagpole(M, x, 2.26, y)
    keep(M)


def rack_small(M, c):
    c = np.asarray(c, float)
    for y in (.30, .62): M.beam("wood", c + [-.34, y, -.06], c + [.34, y, -.06], .05, .06, CHAR * 1.4)
    for i, x in enumerate((-.25, -.08, .10, .26)):
        if i % 2: M.beam("wood", c + [x, .08, 0], c + [x, .70, -.03], .035, .035, OLD); M.box("iron", c + [x, .70, -.03], (.20, .10, .05), IRON * 1.3, bevel=.02, mask=.3)
        else: M.beam("iron", c + [x, .05, 0], c + [x, .74, -.03], .035, .03, IRON * 1.3, mask=.4); M.tube("iron", [c + [x - .05, .10, 0], c + [x, .04, 0], c + [x + .05, .10, 0]], .015, IRON * 1.3, 4)


def lamp_wall(M, fr, s, y):
    M.beam("iron", fr(s, y + .16, 0), fr(s, y + .20, .17), .03, .03, DARK * 1.4); p = fr(s, y + .04, .16); M.box("glow", p, (.075, .11, .075), AMBER, bevel=.01, mask=.95); M.lathe("iron", p + UP * .055, [(0, .075), (.02, .07), (.07, .01)], DARK * 1.2, 7); M.box("iron", p - UP * .07, (.10, .02, .10), DARK * 1.2, bevel=.005); FIRES.append(("lamp", p + fr.out * .06, .55, 2.4))


def flagpole(M, x, z, y):
    M.box("stone", (x, y + .10, z), (.44, .20, .40), tone(COPE * .9, .05), bevel=.04); M.box("stone", (x, y + .25, z), (.30, .14, .28), tone(BLACK * 1.3, .05), bevel=.03)
    M.tube("wood", [(x, y + .3, z), (x, y + 1.8, z), (x, y + 3.5, z)], [.05, .045, .035], CHAR * 1.7, 7); M.lathe("gold", (x, y + 3.5, z), [(0, .05), (.05, .07), (.10, .05), (.30, .005)], GOLD, 8)
    M.beam("iron", (x - .36, y + 3.28, z + .05), (x + .36, y + 3.28, z + .05), .045, .045, DARK * 1.4); banner(M, south(0, 0, z), x, y + 3.27, .62, 2.05, d=.07, pole=False)


def keep(M):
    """K and the north wall. South of z = 1 everything is board; behind it the citadel may be as tall as it likes."""
    y = H3; fr = south(0, 0, .96)
    for a, b, h in ((0, 7.0, 1.55), (13.0, 20.0, 1.75)):
        M.wall(fr, a, b, y - .05, y + h, BLACK, tint=wtint(1.05), course=.27, long=(.38, .72), depth=.34, chip=.14); M.coping(fr, a, b, y + h, COPE, w=.5, h=.11, over=.08); M.merlons(fr, a, b, y + h + .11, BLACK * .92, w=.40, gap=.30, h=.36, t=.28, ruin=.1)
        M.box("pave", ((a + b) / 2, y + h - .1, .2), (b - a, .2, 1.3), PAVE2 * .7, bevel=.02, drop="D")
        for s in np.arange(a + 1.0, b, 2.0): M.buttress(fr, s, y, y + h - .15, BLACK * 1.08, w=.32, out=.02, steps=2) if False else None
        for i in range(int((b - a) / .42)): M.box("stone", fr(a + .21 + i * .42, y + h - .10, .06), (.18, .18, .22), tone(BLACK * 1.15, .1), fr.m, bevel=.04, drop="B")
    for s in (2.0, 4.6, 15.6, 18.1): blind_arch(M, fr, s, y, 1.0, 1.18)
    for s in (3.3, 16.85): banner(M, fr, s, y + 1.42, .52, 1.15, d=.12, crested=False)
    # the citadel
    X0, X1, top = 7.0, 13.0, y + 5.0; fk = south(0, 0, .94)
    hole = [(8.05, .62, y + 1.15, 1.95), (11.95, .62, y + 1.15, 1.95), (9.0, .5, y + 3.2, 1.2), (11.0, .5, y + 3.2, 1.2), (10.0, .62, y + 3.2, 1.5)]
    def op(s, yy, hs, hh):
        if abs(s - 10) < .92 + hs * .5 and yy < y + 2.55 - max(0, abs(s - 10) - .45) * 1.1: return False
        return not any(abs(s - c) < w / 2 + hs * .55 and b - hh * .5 < yy < b + h - max(0, abs(s - c) - w * .2) * 1.2 for c, w, b, h in hole)
    M.wall(fk, X0, X1, y - .05, top, BLACK, tint=wtint(1.08), keep=op, course=.27, long=(.36, .70), depth=.36, chip=.10); M.box("stone", (10, y + 2.4, .28), (5.9, 5.2, .5), BLACK * .35, bevel=.01, drop="D")
    for c, w, b, h in hole: M.window(fk, c, b, w, h, COPE * .84, AMBER, .80, band=.13, recess=.20)
    for c in (8.05, 11.95): FIRES.append(("window", np.array([c, y + 1.9, 1.35]), 1.3, 4.2))
    for c in (9.0, 10.0, 11.0): FIRES.append(("window", np.array([c, y + 3.8, 1.35]), .8, 4.5))
    for s in (7.18, 8.82, 11.18, 12.82):                      # piers with pinnacles
        M.buttress(fk, s, y, y + 3.0, BLACK * 1.12, w=.34, out=.05, steps=3); M.lathe("stone", fk(s, y - .02, .02), [(0, .22), (.22, .22), (.30, .13), (4.4, .11), (4.5, .19), (4.62, .19)], tone(COPE * .72, .04), 8, cap=(False, True))
    for yy, w in ((y + 2.95, .10), (top - .08, .14)): M.coping(fk, X0, X1, yy, COPE * .95, w=.42, h=.13, over=w, step=.7)
    M.merlons(fk, X0, X1, top + .05, BLACK * .94, w=.40, gap=.28, h=.40, t=.3, d=.12)
    # portal with the emperor
    M.arch(fk, 10.0, y, 1.72, 2.62, COPE * .98, band=.22, depth=.40, d=.08); M.arch(fk, 10.0, y, 1.36, 2.36, COPE * .72, band=.17, depth=.34, d=-.04)
    M.plate("stone", fk, [(9.2, y), (10.8, y), (10.8, y + 1.7), (10.4, y + 2.3), (10, y + 2.6), (9.6, y + 2.3), (9.2, y + 1.7)], 0, WARM * .6, d0=-.36); 
    g = slot("emperor_statue", (10.0, y, .66), "皇帝の石像（顔は兜・幅0.9×奥行0.6×台座込み高さ2.2m・南向き）"); emperor(M, (10.0, y, .62), g)
    for x in (9.16, 10.84): FIRES.append(("fire", np.array([x, y + .92, 1.02]), 1.5, 3.8)); bowl(M, (x, y, .92))
    for x, h in ((6.62, 6.6), (13.38, 6.6)):                    # twin towers of the citadel
        big_tower(M, x, -.10, y - .1, y + h, .84, 3.3)
    big_tower(M, 10.0, -2.6, y + 3, y + 7.6, 1.5, 4.6)


def bowl(M, c):
    c = np.asarray(c, float); M.lathe("stone", c, [(0, .13), (.08, .13), (.14, .07), (.52, .06), (.58, .10)], tone(COPE * .8, .04), 9); M.lathe("iron", c + UP * .56, [(0, .05), (.06, .14), (.13, .17), (.14, .15), (.09, .10)], DARK * 1.3, 10, mask=.4); M.lathe("glow", c + UP * .64, [(0, .13), (.04, .06), (.05, .01)], HOT, 8, mask=.8); FLAMES.append((c + UP * .64, .24, .40))


def blind_arch(M, fr, s, y, w, h):
    o = M.arch(fr, s, y, w, h, COPE * .72, band=.12, depth=.18, d=.05, pointed=True); M.plate("stone", fr, o, 0, BLACK * .55, d0=.012)


def emperor(M, c, g):
    """Placeholder statue: helmed ruler leaning on a sword (stone, no face)."""
    c = np.asarray(c, float); s = rgb("#8d8983")
    M.box("stone", c + UP * .11, (.86, .22, .60), tone(s * .8, .03), bevel=.04, g=g); M.box("stone", c + UP * .32, (.70, .22, .48), tone(s * .9, .03), bevel=.04, g=g); b = c + UP * .43
    M.lathe("rock", b, [(0, .27), (.25, .22), (.62, .17), (.86, .19), (1.10, .235), (1.24, .20), (1.30, .09)], s, 16, g=g, lobes=9, depth=.14, squash=.72); M.lathe("rock", b + [0, .02, -.05], [(0, .33), (.5, .27), (1.0, .27), (1.22, .20)], s * .82, 14, g=g, lobes=11, depth=.12, squash=.55)
    for e in (-1, 1): M.rock(b + [e * .24, 1.14, 0], (.20, .19, .24), s, sub=2, rough=.08, g=g); M.tube("rock", [b + [e * .26, 1.10, .02], b + [e * .25, .88, .12], b + [e * .06, .80, .24]], [.075, .065, .05], s * .97, 8, 0, g)
    M.lathe("rock", b + UP * 1.28, [(0, .085), (.05, .115), (.20, .125), (.28, .10), (.34, .03)], s * 1.04, 12, g=g); M.plate("rock", Frame(b + [0, 1.34, .10], (1, 0, 0)), [(-.10, .10), (.10, .10), (.02, 0), (.02, -.06), (-.02, -.06), (-.02, 0)], .035, s * .55, g=g)
    for k in range(5): a = (k - 2) * .42; M.beam("gold", b + [.11 * np.sin(a), 1.54, .10 * np.cos(a)], b + [.14 * np.sin(a), 1.70 + (.06 if k == 2 else 0), .11 * np.cos(a)], .045, .03, GOLD, up=(np.sin(a), 0, np.cos(a)), g=g)
    M.beam("iron", b + [0, .84, .26], b + [0, .02, .27], .09, .03, IRON * 1.35, up=(0, 0, 1), g=g); M.beam("gold", b + [-.17, .85, .26], b + [.17, .85, .26], .05, .045, GOLD, g=g); M.beam("gold", b + [0, .86, .26], b + [0, 1.00, .26], .045, .045, GOLD * .9, g=g)


def big_tower(M, x, z, y0, y1, half, roof, g="world"):
    M.box("stone", (x, (y0 + y1) / 2, z), (half * 2 - .2, y1 - y0, half * 2 - .2), BLACK * .35, bevel=.02, drop="D", g=g)
    for f, c in ((south(x, 0, z + half), 0), (west(x - half, 0, z), 1), (east(x + half, 0, z), 2)):
        if c == 2: continue
        lo = y0 if c == 1 or z + half < .9 else y0
        win = (y1 - 1.75, 1.05); M.wall(f, -half, half, lo, y1, BLACK, tint=wtint(1.08), course=.28, long=(.34, .62), depth=.26, g=g, keep=lambda s, y, hs, hh: not (abs(s) < .20 + hs * .5 and win[0] < y < win[0] + win[1]))
        M.window(f, 0, win[0], .36, win[1], COPE * .8, AMBER, .75, g=g, band=.11, recess=.12)
        for s in (-half + .08, half - .08): M.wall(Frame(f.o + f.out * .06, f.r), s - .11, s + .11, lo, y1, COPE * .72, course=.30, long=(.3, .4), depth=.16, back=False, g=g)
    for k, (yy, o) in enumerate(((y1 - .04, .08), (y1 + .08, .16))): M.box("stone", (x, yy + .05, z), (half * 2 + o * 2, .12, half * 2 + o * 2), tone(COPE * (.78 + .14 * k), .04), bevel=.03, g=g)
    spire(M, x, z, y1 + .20, half + .08, roof, g=g, flare=.2, row=.27)


# --- surroundings ---------------------------------------------------------------------------------------------------------------
def outskirts(M):
    g = "far"; M.g = g
    # lower yard and foundry halls to the east
    def slab(x0, x1, z0, z1, y, base, s=1.0):
        for x in np.arange(x0, x1, s):
            for z in np.arange(z0, z1, s): M.box("pave", (x + s / 2, y - .08, z + s / 2), (min(s, x1 - x) - .03, .16, min(s, z1 - z) - .03), tone(base, .13, .05), bevel=.035, drop="D", g=g)
    slab(20, 23, 11.8, 17, H1, PAVE * .82); slab(20, 22, 5.8, 11.4, H2, PAVE2 * .85); slab(20, 26, -1, 5, H3, PAVE3 * .8)
    M.wall(south(0, 0, 11.74), 20, 22.4, H1, H2, BLACK, tint=wtint(), course=.3, long=(.4, .8), g=g); M.coping(south(0, 0, 11.74), 20, 22.4, H2, COPE, g=g); M.wall(south(0, 0, 5.74), 20, 26, H2, H3, BLACK, tint=wtint(), course=.3, long=(.4, .8), g=g); M.coping(south(0, 0, 5.74), 20, 26, H3, COPE, g=g)
    hall(M, 22.4, 30.0, 9.6, 15.8, H1, 2.7, 2.5, "x", g, chim=((24.2, 11.2, 8.6), (27.6, 13.6, 7.4))); hall(M, 21.9, 27.6, 5.4, 9.3, H2, 2.1, 1.7, "x", g, chim=((23.2, 8.4, 6.6),)); hall(M, 24.6, 28.8, -1.6, 4.4, H3, 2.4, 2.4, "z", g, chim=((25.6, .4, 8.6),))
    big_tower(M, 21.6, .8, H3 - .2, H3 + 5.4, 1.15, 3.6, g=g); big_tower(M, 24.6, 17.0, -1.3, 4.3, 1.45, 3.0, g=g)
    M.wall(south(0, 0, 17.96), 26.0, 44, -1.25, 1.6, BLACK, tint=wtint(1.0, WATER), course=.36, long=(.6, 1.1), g=g, batter=.07); M.coping(south(0, 0, 17.96), 26, 44, 1.6, COPE, g=g, step=1.0); M.merlons(south(0, 0, 17.96), 26, 44, 1.7, BLACK * 1.1, w=.6, gap=.5, h=.4, g=g); slab(26, 40, 15, 17.8, 1.5, PAVE * .7, 1.4)
    for i in range(3): hall(M, 31.5 + i * .4, 38 + i, 9 - i * 6.4, 14.4 - i * 6.4, 1.2 + i * 1.2, 2.6, 2.4, "x" if i % 2 else "z", g, chim=((33 + i, 11 - i * 6, 8.2 + i),))
    # behind the keep
    hall(M, 1.0, 6.0, -7.4, -1.4, H3 + 1.0, 1.6, 2.6, "z", g, chim=((2.0, -3.0, 9.6),)); hall(M, 13.8, 20.0, -7.2, -1.2, H3 + 1.0, 1.9, 2.8, "x", g, chim=((18.8, -2.4, 10.2),)); big_tower(M, 4.4, -9.2, H3, H3 + 6.4, 1.3, 3.8, g=g); big_tower(M, 17.0, -10.0, H3, H3 + 7.6, 1.5, 4.2, g=g); big_tower(M, -.4, -8.6, -1, H3 + 3.0, 1.3, 2.8, g=g)
    for _ in range(46):                              # the red mountain
        x, z = R.uniform(18, 46), R.uniform(-30, -9); k = np.clip((x - 14 - z) / 40, .3, 1.3); s = R.uniform(4, 8) * k; M.rock((x, H3 - 1 + s * .15, z), (s, s * R.uniform(.7, 1.25), s), tone(rgb("#5a4a48"), .14), sub=2, rough=.42, g=g)
    for _ in range(26): x, z = R.uniform(-8, 20), R.uniform(-26, -12); s = R.uniform(2.5, 5); M.rock((x, .4, z), (s, s * .8, s), tone(rgb("#544a4a"), .14), sub=2, rough=.40, g=g)
    # west and south: slag heaps, dead trees, the mine road
    for _ in range(150):
        x, z = R.uniform(-26, 34), R.uniform(-14, 42)
        if (x > -6.2 and z < 21.8) or (x > -1 and x < 21 and z < 27): continue
        s = R.uniform(.25, 1.0) * (1.4 if R.random() < .2 else 1); M.rock((x, float(lie(x, z)) + s * .10, z), (s * 1.3, s * .85, s * 1.1), tone(rgb("#6a625e") if R.random() < .7 else rgb("#3f3a3c"), .16), sub=1, g=g)
    for x, z, h in ((-8.4, 13.6, 3.0), (-7.4, 4.2, 2.6), (-12.5, 21.5, 3.4), (-6.6, 24.6, 2.6), (24.5, 23.6, 3.2), (31, 23.8, 3.4), (14.0, 31.5, 2.4), (-2.5, 31, 2.8)): tree(M, (x, float(lie(x, z)) - .1, z), h, g)
    for _ in range(230):
        x, z = R.uniform(-18, 32), R.uniform(-6, 36)
        if (x > -6 and z < 21.6) or (-.5 < x < 20.5 and z < 26.5): continue
        tuft(M, (x, float(lie(x, z)) - .02, z), R.uniform(.30, .62), ("#7a7448", "#8a7a4a", "#6b6d42", "#94804e")[R.integers(4)], g="detail", n=8)
    for x, z, r in ((-7.4, 17.8, .7), (-9.6, 11.2, .6), (22.8, 24.4, .8), (4.2, 28.6, .5), (17.0, 29.0, .6)): bush(M, (x, float(lie(x, z)), z), r, g=g)
    P = [(2.5 - 6.2 * max(0, (t - .25)) ** 1.3 * 1.8, 26.6 + 7 * t) for t in np.linspace(0, 1, 11)]; rail(M, [(x, z, float(lie(x, z)) + .04) for x, z in P], g=g)
    shack(M, (-10.4, 16.6), g); cart(M, (-2.2, float(lie(-2.2, 29.9)) + .02, 29.9), 38, g=g)
    for x in np.arange(-14, -5.6, 1.3): fence(M, x, 23.6 + .4 * np.sin(x), g)
    for x in np.arange(21.5, 33, 1.3): fence(M, x, 22.4 + .3 * np.sin(x * .7), g)
    for x, z, s in ((23.4, 26.6, 1), (27.2, 25.2, 1.1), (20.9, 30.4, .95)): tent(M, x, z, s, g)
    M.g = "world"


def hall(M, x0, x1, z0, z1, y, h, r, axis, g, chim=()):
    M.box("stone", ((x0 + x1) / 2, y + h / 2, (z0 + z1) / 2), (x1 - x0 - .2, h, z1 - z0 - .2), BLACK * .4, bevel=.02, drop="D", g=g); t = tone(WARM * .95, .05) if R.random() < .5 else BLACK
    fs, fw = south(0, 0, z1), west(x0, 0, 0); ns, nw = max(2, int((x1 - x0) / 1.5)), max(2, int((z1 - z0) / 1.5)); ps = [x0 + (x1 - x0) * (i + .5) / ns for i in range(ns)]; pw = [z0 + (z1 - z0) * (i + .5) / nw for i in range(nw)]
    ok = lambda P: (lambda s, yy, hs, hh: not any(abs(s - p) < .26 + hs * .5 and y + h * .28 < yy < y + h * .80 for p in P))
    M.wall(fs, x0, x1, y - .1, y + h, t, course=.36, long=(.5, 1.0), depth=.24, g=g, keep=ok(ps)); M.wall(fw, z0, z1, y - .1, y + h, t, course=.36, long=(.5, 1.0), depth=.24, g=g, keep=ok(pw))
    for f, P in ((fs, ps), (fw, pw)):
        for i, p in enumerate(P): M.window(f, p, y + h * .30, .48, h * .46, COPE * .8, AMBER if R.random() < .75 else rgb("#8a4a2a"), R.choice([.35, .55, .75]), g=g, band=.12, recess=.10)
    e = r * .0
    if axis == "x": M.plate("stone", fw, [(z0, y + h), (z1, y + h), ((z0 + z1) / 2, y + h + r)], .02, t * .8, d0=-.1, g=g)
    else: M.plate("stone", fs, [(x0, y + h), (x1, y + h), ((x0 + x1) / 2, y + h + r)], .02, t * .8, d0=-.1, g=g)
    gable_roof(M, x0, x1, z0, z1, y + h, r, axis, tone(ROOF, .12, .05), g, row=.36)
    for cx, cz, top in chim:
        for f in (south(cx, 0, cz + .42), west(cx - .42, 0, cz)): M.wall(f, -.42, .42, y + h * .6, top, FIREBRICK * .72, course=.24, long=(.24, .46), depth=.2, g=g, hue=.06)
        M.box("stone", (cx, (y + h * .6 + top) / 2, cz), (.74, top - y - h * .6, .74), BLACK * .3, bevel=.01, g=g, drop="D"); [M.box("stone", (cx, top + o, cz), (w, .14, w), tone(BLACK * 1.15, .05), bevel=.03, g=g) for o, w in ((-.6, .98), (0, 1.04), (.13, .92))]; SMOKES.append((np.array([cx, top + .3, cz]), 1.5, .8))


def shack(M, p, g):
    x, z = p; y = float(lie(x, z)) - .1; t = OLD * .75; M.box("wood", (x, y + .7, z), (2.0, 1.4, 1.5), t * .5, bevel=.01, g=g)
    for i in range(9): M.beam("wood", (x - 1.05, y, z - .72 + i * .18), (x - 1.05, y + 1.4, z - .72 + i * .18), .16, .04, tone(t, .15), up=(1, 0, 0), g=g); M.beam("wood", (x - .95 + i * .24, y, z + .78), (x - .95 + i * .24, y + 1.4, z + .78), .21, .04, tone(t, .15), up=(0, 0, 1), g=g)
    M.box("glow", (x + .3, y + .8, z + .81), (.4, .36, .02), AMBER, bevel=.01, g=g, mask=.7); gable_roof(M, x - 1.05, x + 1.05, z - .8, z + .8, y + 1.4, .8, "x", tone(ROOF * .7, .1), g, over=.2, row=.24); FIRES.append(("lamp", np.array([x + .3, y + .8, z + 1.05]), .8, 3.4))


def fence(M, x, z, g):
    y = float(lie(x, z)); M.beam("wood", (x, y - .1, z), (x + R.uniform(-.06, .06), y + .75, z + R.uniform(-.06, .06)), .09, .09, tone(OLD * .8, .15), g=g)
    if R.random() < .8: y2 = float(lie(x + 1.3, z)); M.beam("wood", (x, y + .55, z), (x + 1.3, y2 + .55 + R.uniform(-.12, .05), z), .05, .08, tone(OLD * .8, .15), g=g)


def tent(M, x, z, s, g):
    """The attackers' camp at the edge of the picture: undyed canvas."""
    y = float(lie(x, z)); w, L, h = .9 * s, 1.5 * s, 1.25 * s; c = rgb("#a39a86")
    for e in (-1, 1):
        t = np.linspace(0, 1, 6)[:, None]; u = np.linspace(-1, 1, 7)[None]; X = x + e * w * (1 - t) * (1 + .1 * t * (1 - t)) + 0 * u; Y = y + h * t - .08 * (1 - u * u) * t; Z = z + L / 2 * u + 0 * t
        M.sheet("cloth", np.stack([X, Y, Z], -1), (c * (.86 + .18 * np.cos(np.arange(7) * 2.2))[None, :, None]) * np.ones((6, 1, 1)), 0.0, g, double=True)
    M.plate("cloth", south(0, 0, z + L / 2 - .02), [(x - w, y), (x + w, y), (x, y + h)], 0, c * .62, g=g); M.plate("cloth", south(0, 0, z + L / 2), [(x - .22 * s, y), (x + .22 * s, y), (x, y + h * .78)], 0, rgb("#2a2624"), g=g); M.beam("wood", (x, y + h - .05, z - L / 2 - .1), (x, y + h - .05, z + L / 2 + .15), .06, .06, OLD, g=g)


def soften(M):
    """Fallen stones, weeds and litter where a wall meets the ground: no clean seams."""
    for _ in range(70):
        x = R.uniform(.2, 19.8); z, y = ((11.90, H1) if R.random() < .5 else (5.90, H2)); 
        if any(a - .1 < x < b + .1 for a, b in ((4, 6), (14, 16), (18, 19), (8.5, 11.5), (1, 2))): continue
        rubble(M, (x, y, z), 2, .10, R.uniform(.05, .11)); 
        if R.random() < .4: tuft(M, (x + .1, y, z + .02), R.uniform(.10, .18), ("#6b6d42", "#7a7448")[R.integers(2)], n=6)
    for _ in range(34): x = R.uniform(.3, 19.7); rubble(M, (x, H1, 16.92), 2, .12, R.uniform(.05, .10)) if not 8 < x < 12 and not 1.9 < x < 3.1 else None
    for _ in range(60):
        x, z = R.uniform(.1, 19.9), R.uniform(12.1, 16.9)
        if sym(int(x), int(z)) not in "1" or 9 <= x <= 11 and z > 15: continue
        d = np.hypot(x - 15, z - 13.6); s = R.uniform(.03, .08); M.rock((x, H1 + .01, z), (s * 1.4, s, s), tone(rgb("#3a3638") if R.random() < .75 else rgb("#7c4a3a"), .2), kind="coal", sub=0, g="detail") if R.random() < 1.2 - d / 12 else None
    for _ in range(40):
        z = R.uniform(-1, 17); y = H3 if z < 5 else H2 if z < 11.4 else H1; tuft(M, (-.24 - .10 * (y - WATER) - .02, WATER + .02 + R.uniform(0, .3), z), R.uniform(.18, .34), "#4f5a38", n=7)
    for _ in range(44): x = R.uniform(-1, 24); tuft(M, (x, WATER + .02, 18.24 + R.uniform(0, .12)), R.uniform(.14, .30), "#4f5a38", n=6) if not 8.6 < x < 12.4 and not 1.8 < x < 3.2 else None
    for _ in range(60): x = R.uniform(-5, 26); tuft(M, (x, -.03, 20.95 + R.uniform(0, .2)), R.uniform(.18, .36), ("#6b6d42", "#7a7448", "#5b6340")[R.integers(3)], n=7) if not 8.4 < x < 11.6 and not 1.8 < x < 3.2 else None


def build():
    M = Mason(); land(M); forecourt(M); trestle(M); curtain(M); towers(M); wards(M); gatehouse(M); drawbridge(M); runner(M); furnace(M); winch(M); dress(M); west_side(M); soften(M); outskirts(M)
    return M


if __name__ == "__main__":
    import time; t = time.time(); M = build(); p = M.merged(); s = 0
    for k, v in sorted(p.items()): print("%-34s v %7d  t %7d" % (k, len(v[0]), len(v[5]))); s += len(v[5])
    print("triangles", s, "%.1fs" % (time.time() - t))
