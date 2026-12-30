"""MAP_R4, the irrigation village: 21 x 15 tiles of 1 m between three channels, and the oasis round it.
Everything on the board follows data/maps/map_r4.json. The ground changes with its distance from water: wet dark earth with grass and flowers along the
channels, flagstones between the houses, dry sand where no water comes. The water itself is drawn at run time (field/shaders/water.gdshader)."""
import json, os
import arch, flora, props
from arch import *
from flora import *
from kit import *
from props import model, crate

MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../data/maps/map_r4.json"), encoding="utf-8")); ROWS = MAP["grid_rows"]; W, H = 21, 15
WATER, DEEP = -.10, -.46
BODIES = arch.BODIES; PIVOTS = dict(lever=[6.84, .17, 7.15], gate_n=[0, 0, 0], gate_s=[0, 0, 0])
X0, X1, Z0, Z1 = -14, 35, -14, 29                                                     # the near land; beyond it everything is coarse
CHG = [(5, 4), (6, 4), (9, 10), (10, 10)]                                             # tiles the sluices fill and empty
LANE = "pave"
PLOTS = [(1, 6, -2, 0, 0, "greens"), (12, 17, -2, 0, 0, "wheat"), (22, 27, 2, 4, 0, "wheat"), (22, 26, 5, 7, 0, "greens"), (22, 27, 11, 13, 0, "melon"), (-6, -1, 2, 4, 0, "greens"), (-5, -1, 5, 7, 0, "wheat"), (-6, -1, 8, 10, 0, "melon"), (1, 6, 16, 18, 0, "wheat"), (12, 17, 16, 18, 0, "greens"), (-6, -1, 11, 12, 0, "wheat"),
         (22, 28, -5, -3, .34, "greens"), (23, 30, -8, -6, .68, "wheat"), (25, 32, -11, -9, 1.02, "greens"), (3, 9, -9, -7, .34, "wheat"), (1, 8, -12, -10, .68, "greens"), (12, 18, -8, -6, .34, "melon"), (13, 20, -11, -9, .68, "wheat")]
FAR_HOUSES = [(1.2, 3.2, -4.4, -2.8, 1.7, "plaster", "teal"), (4.4, 5.8, -4.6, -3.2, 1.45, "mudwall", "indigo"), (7.2, 9.0, -3.8, -2.2, 1.8, "plaster", "madder"), (12.4, 14.4, -4.6, -3.0, 1.75, "mudwall", "teal"), (15.8, 17.2, -4.4, -3.0, 1.5, "plaster", "indigo"), (18.4, 20.6, -3.2, -1.6, 1.9, "plaster", "teal"), (23.4, 25.2, -1.4, .2, 1.7, "mudwall", "madder"),
              (22.8, 24.2, 7.9, 9.3, 1.5, "plaster", "teal"), (25.4, 27.4, 7.6, 9.2, 1.7, "mudwall", "indigo"), (28.4, 30.4, 4.9 + .5, 7.2, 1.6, "plaster", "madder"), (23.2, 25.2, 14.0, 15.6, 1.5, "mudwall", "teal"), (-4.6, -2.8, -1.2, .4, 1.5, "plaster", "teal"), (-8.6, -6.9, 5.3, 6.9, 1.4, "mudwall", "madder"), (-8.8, -7.0, 8.0, 9.5, 1.5, "plaster", "indigo"), (-3.8, -2.0, 13.2, 14.6, 1.3, "mudwall", "teal"),
              (3.0, 5.0, 19.4, 21.0, 1.4, "plaster", "teal"), (6.6, 8.0, 18.8, 20.2, 1.3, "mudwall", "indigo"), (13.4, 15.4, 19.4, 21.0, 1.4, "mudwall", "madder"), (30, 32, 12, 13.6, 1.6, "plaster", "teal"), (26.8, 28.6, 14.4, 16, 1.5, "plaster", "indigo")]


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def nz(x, z, f, o=3, s=0): x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return fbm(np.stack([x, 0 * x, z], -1) * f, o, s)
def ease(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def chan(x, z):
    """What runs through a tile: "" land, ~ deep, s ford, d changes, b under a bridge."""
    if 0 <= x < W and 0 <= z < H:
        s = sym(x, z)
        return "d" if (x, z) in CHG else "s" if s == "s" or (x, z) == (10, 7) else "~" if s in "~+b" else ""
    return "~" if X0 <= x < X1 and Z0 <= z < Z1 and (z in (4, 10) or x == 10) else ""


def rect(x, z, a, b, c, d): return np.hypot(np.maximum(np.maximum(a - x, x - b), 0), np.maximum(np.maximum(c - z, z - d), 0))
def to_canal(x, z): x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return np.minimum(np.minimum(rect(x, z, X0, X1, 4, 5), rect(x, z, X0, X1, 10, 11)), rect(x, z, 10, 11, Z0, Z1))


FIELDS = [(x, z) for z in range(H) for x in range(W) if sym(x, z) == "f"]; HOUSES = [(x, z) for z in range(H) for x in range(W) if sym(x, z) == "H"]
def moist(x, z):
    """1 at the water, 0 where the ground is dry."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); d = np.maximum(to_canal(x, z) + (nz(x, z, .9, 3, 5) - .5) * .95, 0); dry = rect(x, z, 5.3, 6.7, 4, 5); d = d + .55 * np.exp(-(dry / .9) ** 2); m = np.exp(-(d / 1.12) ** 1.5)
    f = np.full(x.shape, 9.0)
    for a, b in FIELDS: f = np.minimum(f, rect(x, z, a, a + 1, b, b + 1))
    for a, b, c, e, _, _ in PLOTS: f = np.minimum(f, rect(x, z, a, b, c, e))
    return np.maximum(m, .92 * np.exp(-(np.maximum(f + (nz(x, z, 1.3, 2, 6) - .5) * .5, 0) / .48) ** 2))


def land(x, z):
    """Height of the ground outside the board: level along channels, fields and houses, dunes beyond; it sinks towards the camera and rises behind."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); d = rect(x, z, 0, W, 0, H); k = ease(1.0, 9, d); c = np.where((x > X0 - 3) & (x < X1 + 3) & (z > Z0 - 3) & (z < Z1 + 3), to_canal(x, z), np.minimum(np.minimum(rect(x, z, -99, 199, 3, 12), rect(x, z, 9, 12, -199, 99)) + 1.5, 99)); k = k * ease(.8, 5, c)
    for a, b, e, f, y, _ in PLOTS: k = k * (.12 + .88 * ease(.3, 3.0, rect(x, z, a, b, e, f)))
    for a, b, e, f, *_ in FAR_HOUSES: k = k * (.05 + .95 * ease(.2, 2.6, rect(x, z, a, b, e, f)))
    t = (x - 10.5) * .5 - (z - 7.5) * .866; n = nz(x * .8 + z * .3, z, .085, 3, 21); cr = 1 - np.abs(2 * nz(x + .4 * z, z * .5, .050, 2, 22) - 1); far = ease(20, 60, d); up = ease(-6, 10, t); return k * (up * (1.5 * n + 2.2 * cr ** 2 * (.3 + 2.0 * far) + .028 * np.clip(t, 0, 80)) + (1 - up) * (.8 * n - .55 - .010 * d))


# --- the ground -----------------------------------------------------------------------------------------------------------------------------------
def quads(K, X, Z, Y, sets, g="world", uv=None):
    """One net of points, its fields dealt out to several materials: sets of (which fields, base, tint, mask, (second, share))."""
    P = np.stack([X, Y, Z], -1); n = unit(np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1))); n = n * np.sign(n[..., 1:2] + 1e-9)
    for keep, mat, tint, mask, blend in sets:
        if keep.any():
            K.grid(mat, P, np.stack([X, Z], -1), tint, mask, g, n=n, lock=True, keep=keep, blend=blend); p = K.parts[g].pop(); used = np.unique(p[8]); K.parts[g].append(tuple(a[used] for a in p[:8]) + (np.searchsorted(used, p[8]),))


def board(K):
    st = .2; X, Z = np.meshgrid(np.linspace(0, W, int(W / st + .5) + 1), np.linspace(0, H, int(H / st + .5) + 1)); c = lambda a: (a[1:, 1:] + a[:-1, :-1] + a[1:, :-1] + a[:-1, 1:]) / 4; cx, cz = c(X), c(Z); S = np.array([[sym(int(a), int(b)) for a in cx[0]] for b in cz[:, 0]])
    m = moist(X, Z); mc = c(m); dh = np.full(X.shape, 9.0)
    for a, b in HOUSES: dh = np.minimum(dh, rect(X, Z, a, a + 1, b, b + 1))
    drift = np.clip(ease(.52, .10, m) * (.42 + .95 * nz(X, Z, .55, 3, 7)) + .22 * (nz(X, Z, 2.2, 2, 8) - .5), 0, 1) * (1 - .55 * np.exp(-(dh / .7) ** 2)) * ease(.52, .38, m); loam = np.clip(ease(.46, .80, m) * 1.05 + .5 * (nz(X, Z, 2.4, 2, 9) - .5) * ease(.46, .6, m), 0, 1); tone = (1.04 - .20 * ease(.35, .95, m))[..., None] * np.ones(3) * (1 + .10 * (nz(X, Z, .35, 2, 10)[..., None] - .5)); ch = np.isin(S, list("~+sdb")) ; pad = np.isin(S, ["A", "D"]); fl = S == "f"; lane = ~ch & ~pad & ~fl
    e = np.minimum(np.minimum(X - np.floor(X + 1e-6), np.ceil(X - 1e-6) - X), np.minimum(Z - np.floor(Z + 1e-6), np.ceil(Z - 1e-6) - Z)); inner = np.zeros(X.shape)
    for a, b in FIELDS: s = lambda x, z: (x, z) in FIELDS; q = np.minimum.reduce([np.where(s(a - 1, b), 9, X - a), np.where(s(a + 1, b), 9, a + 1 - X), np.where(s(a, b - 1), 9, Z - b), np.where(s(a, b + 1), 9, b + 1 - Z)]); inn = (X >= a) & (X <= a + 1) & (Z >= b) & (Z <= b + 1); inner = np.where(inn, np.maximum(inner, ease(.0, .24, q)), inner)
    quads(K, X, Z, 0 * X, [(lane & (mc > .5), LANE, tone, .55 * ease(.6, 1, m), ("loam", loam)), (lane & (mc <= .5), LANE, tone * 1.02, 0.0, ("sand", drift)), (fl, "field", np.ones(3) * 1.04, .22, ("loam", 1 - inner))])


def tile_kind():
    q = 8; nx, nz_ = (X1 - X0) * q, (Z1 - Z0) * q; k = np.array([[chan(x, z) or " " for x in range(X0, X1)] for z in range(Z0, Z1)]); return q, np.repeat(np.repeat(k, q, 0), q, 1)


def channels(K):
    """Beds, banks and kerbs. Deep reaches have upright walls and a kerb that says "no way", fords and the dry reaches have banks one can walk down."""
    q, kind = tile_kind(); on = kind != " "; D = np.select([kind == "~", kind == "s", kind == "d"], [DEEP, -.165, -.20], 0.0); sh = np.isin(kind, ["s", "d"]).astype(float); w = on.astype(float); A, B, C_ = D * w, sh * w, w
    blur = lambda a: (np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1) + 2 * a) / 6
    for _ in range(3): A, B, C_ = blur(A) * w, blur(B) * w, blur(C_) * w
    D = np.where(on, A / np.maximum(C_, 1e-6), 0); sh = np.where(on, B / np.maximum(C_, 1e-6), 0); up = lambda a, wt: sum(np.pad(a * wt, ((i, 1 - i), (j, 1 - j))) for i in (0, 1) for j in (0, 1)) / np.maximum(sum(np.pad(wt, ((i, 1 - i), (j, 1 - j))) for i in (0, 1) for j in (0, 1)), 1e-6)
    d, s = up(D, w), up(sh, w); xs, zs = np.linspace(X0, X1, d.shape[1]), np.linspace(Z0, Z1, d.shape[0]); X, Z = np.meshgrid(xs, zs); side = np.full(X.shape, 1.0)
    for z in range(-1, 16):
        for x in range(-1, 22):
            if chan(x, z) not in ("s", "d") or not chan(x, z): continue
            i = slice((z - Z0) * q, (z - Z0 + 1) * q + 1); j = slice((x - X0) * q, (x - X0 + 1) * q + 1); a, b = X[i, j], Z[i, j]; r = np.minimum.reduce([a - x if not chan(x - 1, z) else 1 + 0 * a, x + 1 - a if not chan(x + 1, z) else 1 + 0 * a, b - z if not chan(x, z - 1) else 1 + 0 * a, z + 1 - b if not chan(x, z + 1) else 1 + 0 * a]); side[i, j] = np.minimum(side[i, j], r)
    bank = ease(-.02, .27, side + .06 * (nz(X, Z, 3.1, 2, 31) - .5) * (side > .01)); Y = d * ((1 - s) + s * bank) + .018 * (nz(X, Z, 2.6, 3, 32) - .5) * on_pt(on); Y = np.where((side < .01) & (s > .5), 0.0, Y); far = (X < -1) | (X > 22) | (Z < -1) | (Z > 16); c = lambda a: (a[1:, 1:] + a[:-1, :-1]) / 2; farq = c(far.astype(float)) > .5
    tone = np.where((kind == "s")[..., None], 1.12, .78); tp = np.ones(3) * (.86 + .26 * s)[..., None]
    quads(K, X, Z, Y, [(on & np.isin(kind, ["~", "s"]) & ~farq, "canal", tp, .5, ("bed", np.clip((nz(X, Z, 1.6, 2, 33) - .5) * 2.4, 0, .8))), (on & (kind == "d"), "bed", np.ones(3) * 1.02, 0.0, ("canal", np.clip((nz(X, Z, 1.5, 3, 34) - .56) * 3.2, 0, .55)))])
    X, Z = np.meshgrid(np.arange(X0, X1 + 1.0), np.arange(Z0, Z1 + 1.0)); far = np.array([[bool(chan(x, z)) and (x < -1 or x > 21 or z < -1 or z > 15) for x in range(X0, X1)] for z in range(Z0, Z1)]); quads(K, X, Z, 0 * X + DEEP, [(far, "canal", .75, .5, None)], "land")
    for z in range(Z0, Z1):
        for x in range(X0, X1):
            k = chan(x, z)
            if k != "~": continue
            near = -2 <= x <= 22 and -2 <= z <= 16; b = sym(x, z) == "b"
            for fr, a, dx, dz in ((frE(x), -z - 1, -1, 0), (frW(x + 1), z, 1, 0), (frS(z), x, 0, -1), (frN(z + 1), -x - 1, 0, 1)):      # the wall of a neighbour looks into the channel
                if chan(x + dx, z + dz): continue
                K.panel("canal", fr, a, a + 1, DEEP - .06, -.01, 0, np.array([.90, .92, .86]), "world" if near else "land", .25 if near else 1.0, mask=.35)
                cut = (sym(x, z) == "b"); n = 3 if near else 1; ed = [a + i / n for i in range(n + 1)]
                if cut: continue
                for p, r in zip(ed, ed[1:]): K.box("trim", fr((p + r) / 2, .012 + (R.uniform(-.006, .008) if near else 0), -.058), (r - p - (.012 if near else 0), .085, .135 + (R.uniform(-.01, .02) if near else 0)), vary(np.array([.98, .96, .92]), .07), fr.m, .018 if near else .001, .004 if near else 0, "D", g="world" if near else "land")
    for x, z in [(x, z) for z in range(H) for x in range(W) if sym(x, z) == "s"]:                         # flat stones to step on
        vertical = x == 10
        for i, t in enumerate((.12, .36, .62, .88)): o = np.array([.5 + R.uniform(-.13, .13), t]) if not vertical else np.array([t, .5 + R.uniform(-.13, .13)]); K.rock((x + o[0], -.118, z + o[1]), (R.uniform(.20, .27), .085, R.uniform(.18, .24)), np.array([1.32, 1.18, .98]) * R.uniform(.92, 1.06), "rock", 1, .16, g="world", mask=.25)
        for _ in range(9): K.rock((x + R.uniform(.1, .9), -.155, z + R.uniform(.1, .9)), R.uniform(.05, .10, 3) * [1, .7, 1], np.array([1.2, 1.1, .96]) * R.uniform(.8, 1.1), "canal", 0, .2, g="world", mask=.5)
    for x, z in CHG:
        for _ in range(16): K.rock((x + R.uniform(.08, .92), -.185, z + R.uniform(.16, .84)), R.uniform(.04, .12, 3) * [1.1, .6, 1], np.array([1.15, 1.02, .84]) * R.uniform(.8, 1.12), "rock", 0, .25, g="world")
    for z in range(H):
        for x in range(W):
            if sym(x, z) == "b": bridge(K, x, z, "x" if x == 10 else "z")
    for a, b in (((5, 4), (5, 5)), ((7, 4), (7, 5))): sluice(K, a, b, "gate_n", 0)
    for a, b in (((9, 10), (9, 11)), ((11, 10), (11, 11)), ((10, 10), (11, 10)), ((10, 11), (11, 11))): sluice(K, a, b, "gate_s", 0)


def on_pt(on): return np.maximum.reduce([np.pad(on.astype(float), ((i, 1 - i), (j, 1 - j))) for i in (0, 1) for j in (0, 1)])


def country(K):
    """The near land in half metres, the far land in long dunes."""
    X, Z = np.meshgrid(np.arange(X0, X1 + .01, .5), np.arange(Z0, Z1 + .01, .5)); c = lambda a: (a[1:, 1:] + a[:-1, :-1]) / 2; cx, cz = c(X), c(Z); hole = np.array([[bool(chan(int(np.floor(x)), int(np.floor(z)))) or (0 < x < W and 0 < z < H) for x in cx[0]] for z in cz[:, 0]])
    m = moist(X, Z); mc = c(m); Y = land(X, Z); wet = mc > .20; share = np.clip(1.06 - ease(.22, .72, m) + .5 * (nz(X, Z, 1.6, 2, 41) - .5), 0, 1); tone = np.ones(3) * (1.0 + .10 * (nz(X, Z, .2, 2, 42) - .5))[..., None]
    paved = np.clip(1.25 - rect(X, Z, 0, W, 0, H) / 1.5 + .8 * (nz(X, Z, .9, 2, 44) - .5), 0, 1)
    quads(K, X, Z, Y, [(~hole & wet, "loam", tone * .95, .3 * ease(.6, 1, m), ("sand", share)), (~hole & ~wet & (c(paved) <= .02), "sand", tone * 1.02, 0.0, ("bed", np.clip((nz(X, Z, .45, 3, 43) - .56) * 3, 0, .5))), (~hole & ~wet & (c(paved) > .02), "sand", tone * 1.02, 0.0, ("pave", np.clip(paved * .72, 0, .7)))], "land")
    X, Z = np.meshgrid(np.arange(-85, 125.1, 2.5), np.arange(-115, 80.1, 2.5)); ins = (c(X) > X0 + 2) & (c(X) < X1 - 2) & (c(Z) > Z0 + 2) & (c(Z) < Z1 - 2); green = np.clip(1.3 - np.minimum(np.abs(Z - 7.5) / 7.0, np.abs(X - 10.5) / 5.0), 0, 1) * np.clip(1.4 - rect(X, Z, X0, X1, Z0, Z1) / 60, 0, 1); quads(K, X, Z, land(X, Z) - .05 - .4 * (rect(X, Z, X0 + 3, X1 - 3, Z0 + 3, Z1 - 3) < .1), [(~ins, "sand", np.ones(3) * 1.02, 0.0, ("loam", green * .85))], "land")
    for a, b, d, e, y, kind in PLOTS:
        flat(K, "field", a, b, d, e, y + .012, 1.0, "land", .5, mask=.2)
        for fr, s, L in ((frS(e), a, b - a), (frN(d), -b, b - a), (frW(a), d, e - d), (frE(b), -e, e - d)): K.box("mudwall", fr(s + L / 2, (y + .075 - .3) / 2, .05), (L + .20, y + .075 + .3, .12), np.array([.94, .90, .84]), fr.m, .02, g="land", cut=1.0) if y == 0 else K.box("adobe", fr(s + L / 2, (y + .09 - .4) / 2, .06), (L + .26, y + .09 + .4, .15), 1.0, fr.m, .02, g="land", cut=.6)
        for x in range(a, b):
            for z in range(d, e): K.at = (np.eye(3), np.array([0, y + .01, 0])); crop(K, x, z, kind, 1.0); K.at = None


def mesas(K):
    a, r = np.meshgrid(np.radians(np.linspace(-150, 60, 190)), np.array([84, 90, 96, 101, 105, 109, 113, 117, 122, 130, 142, 158, 180, 210])); X, Z = 10 + r * np.cos(a), 6 + r * np.sin(a); n = nz(X, Z, .022, 3, 51); s = ease(.50, .56, n + .10 * (nz(X, Z, .07, 2, 52) - .5)); s2 = ease(.58, .63, n + .08 * (nz(X, Z, .06, 2, 53) - .5)); h = (3 + 8.5 * s + 7.5 * s2) * ease(82, 104, r) + (r - 84) * .06 - 1.2; K.grid("rock", np.stack([X, h, Z], -1), np.stack([a * 95, h * .8 + r * .1], -1) * .4, 1.0, 0, "far", flip=True, blend=("sand", np.clip(1.1 - h / 6, 0, 1)))


# --- what stands on the board -------------------------------------------------------------------------------------------------------------------------
def places(K):
    """The two places to hold, the lever, the rill between lever, divider and northern channel."""
    for x, z, deep in ((5, 7, True), (15, 7, False)):
        flat(K, "trim", x + .04, x + .96, z + .04, z + .96, .016, 1.02, "world", .23); P = [(x + .04, z + .04), (x + .04, z + .96), (x + .96, z + .96), (x + .96, z + .04)]; K.ledge("trim", P, -.01, [(0, 0), (.022, 0), (.022, .022), (0, .028)], 1.0, 1.0, "world", closed=True)
    c = np.array([5.5, .018, 7.5]); K.lathe("canal", c, [(.0, .40), (.004, .40), (.004, .33)], 1.0, 28, g="world", cap=(False, False)); K.lathe("plaster", c, [(.005, .33), (.006, .25)], np.array([.36, .86, .88]), 28, g="world", cap=(False, False)); K.lathe("trim", c, [(.006, .25), (.007, .10)], .94, 24, g="world", cap=(False, False)); K.lathe("iron", c, [(.0, .10), (.010, .09)], np.array([1.7, 1.35, .8]), 18, g="world", cap=(False, True))
    for k in range(4): a = k * 90 + 45; d = ry(a) @ np.array([1.0, 0, 0]); K.box("trim", c + d * .57 + UP * .05, (.11, .13, .11), 1.0, ry(a), .016, g="world")
    flat(K, "trim", 5.40, 5.60, 5.02, 7.03, .010, .96, "world", .2); flat(K, "canal", 5.455, 5.545, 5.0, 7.05, .013, np.array([.42, .60, .66]), "world", .2, mask=.8); flat(K, "trim", 5.97, 6.72, 7.10, 7.24, .010, .96, "world", .2)
    p = np.array(PIVOTS["lever"]); K.box("trim", p - UP * .10, (.25, .17, .21), 1.0, None, .02, g="world"); [K.box("iron", p + [0, .02, s * .05], (.12, .12, .018), 1.0, None, .004, g="world") for s in (-1, 1)]; d = unit([-.62, .78, 0]); K.beam("timber", p - d * .05, p + d * .50, .036, .036, [1.0, .82, .66], up=(0, 0, 1), g="lever"); K.lathe("iron", p + d * .50, [(0, .028), (.09, .024), (.10, .001)], [1.7, 1.3, .8], 10, rot=rz(38.5), g="lever"); K.tube("iron", [p - [0, 0, .07], p + [0, 0, .07]], .016, 1.2, 8, g="lever")
    for x, h, t in ((15.12, .24, (1.0, .84, .70)), (15.36, .19, (.86, .98, .98)), (15.87, .26, (1.05, .80, .62))): jar(K, (x, .016, 7.115), h, t, "world")
    crate(K, (15.62, .016, 7.13), .19, 4); flat(K, "plaster", 15.18, 15.82, 7.30, 7.86, .019, np.array([.98, .62, .46]), "world", .16); flat(K, "trim", 15.24, 15.76, 7.36, 7.80, .021, 1.03, "world", .13)


def village(K):
    D = lambda s=.5, w=.36, h=.80: ("door", s, w, h); w = lambda s=.5, y=.62, a=.17, b=.26: ("win", s, y, a, b)
    house(K, 7, 9, 2, 3, 1.52, "plaster", S=(D(.24), w(.52), w(.84)), W=(w(),), color="teal", awnS=(.40, .99, 1.16, .34, TEAL)); house(K, 17, 19, 2, 3, 1.46, "mudwall", S=(w(.18), D(.52, .38), w(.84)), W=(w(),), color="indigo", awnS=(.30, .74, 1.14, .32, SEA))
    house(K, 8, 9, 5, 6, 1.30, "mudwall", S=(D(.36), w(.78, .60, .13)), W=(w(),), color="madder"); house(K, 12, 13, 5, 6, 1.36, "plaster", S=(D(.60),), W=(w(),), color="teal", awnW=(.05, .95, 1.10, .30, TEAL))
    house(K, 2, 3, 6, 7, 1.30, "mudwall", S=(D(.5),), W=(w(),), color="indigo"); house(K, 18, 19, 6, 7, 1.18, "plaster", S=(D(.38), w(.78, .58, .13)), W=(w(),), color="teal"); dome(K, (18.5, 1.20, 6.5), .34)
    house(K, 2, 3, 8, 9, 1.38, "plaster", S=(w(.26), D(.68)), W=(w(),), color="teal", awnS=(.42, .99, 1.12, .30, SEA)); house(K, 18, 19, 8, 9, 1.32, "mudwall", S=(D(.30, .32),), W=(w(),), color="madder")
    house(K, 8, 9, 9, 10, 1.36, "plaster", S=(w(.5),), W=(D(.5),), color="indigo", awnW=(.04, .96, 1.12, .28, TEAL)); house(K, 12, 13, 9, 10, 1.26, "mudwall", S=(w(.3), w(.72)), W=(D(.5),), color="teal")
    house(K, 1, 3, 12, 13, 1.46, "mudwall", S=(D(.28), w(.56), w(.84)), W=(w(),), color="teal", awnS=(.42, .98, 1.14, .34, TEAL)); house(K, 16, 18, 12, 13, 1.50, "plaster", S=(w(.16), D(.44), w(.80)), W=(w(),), color="madder", awnS=(.60, .99, 1.14, .32, SEA))
    G = "props"; m = lambda n, x, y, z, yaw=0, w=None, h=None: model(K, n + "_01", (x, y, z), yaw, h=h, w=w, g=G)
    m("textile_stack", 8.5, 1.30, 5.5, 20, .44); m("hand_quern", 2.5, 1.30, 6.5, -20, .40); m("pannier_pair", 12.5, 1.26, 9.5, 15, .52); m("sewing_hamper", 2.5, 1.38, 8.5, 10, .42); m("bread_tray", 12.5, 1.36, 5.5, -15, .50)
    m("cloth_jar", 6.35, 0, 5.3, 0, h=.30); m("waterskins", 4.3, 0, 7.4, 30, h=.26); m("produce_basket", 3.3, 0, 5.18, -20, h=.24); m("grain_sheaf", 16.3, 0, 9.12, 15, h=.34); m("wash_tub", 11.35, 0, 9.3, -20, .36); m("copper_ewer", 14.4, .0, 7.16, 40, h=.26)
    m("barrel_cart", 18.42, 0, 9.20, 90, .66); m("crate_sack_stack", 18.72, 0, 7.17, 0, h=.36)
    # roofs
    m("rocking_cradle", 17.45, 1.46, 2.45, 10, .32); m("cheese_board", 7.45, 1.52, 2.35, 0, .30)
    for x0, x1, z, y, hang in ((7.95, 8.86, 2.55, 1.52, ((.22, .24, .22, LINEN), (.50, .20, .26, TEAL), (.74, .16, .20, MADDER))), (17.98, 18.86, 2.5, 1.46, ((.22, .26, .24, INDIGO), (.60, .30, .20, LINEN))), (1.9, 2.86, 12.45, 1.46, ((.24, .28, .24, SAFFRON), (.56, .18, .20, LINEN), (.80, .16, .24, TEAL))), (16.15, 17.1, 12.5, 1.50, ((.26, .24, .24, MADDER), (.62, .32, .20, LINEN)))):
        for x in (x0, x1): K.beam("timber", (x, y, z), (x, y + .42, z), .026, .026, .85, g="house")
        line(K, (x0, y + .40, z), (x1, y + .40, z), .04, hang)
    for x, y, z, h, t in ((8.2, 1.30, 5.22, .20, (1, .84, .7)), (12.78, 1.36, 5.24, .19, (.84, .96, .98)), (2.24, 1.38, 8.24, .20, (1, .84, .7)), (8.3, 1.36, 9.3, .26, (1.04, .82, .66)), (8.62, 1.36, 9.42, .20, (.84, .96, .98)), (8.34, 1.36, 9.68, .18, (1, .9, .8)), (18.24, 1.32, 8.26, .22, (1, .84, .7)), (18.7, 1.32, 8.6, .17, (1, .9, .8)), (1.35, 1.46, 12.4, .25, (1, .84, .7)), (1.62, 1.46, 12.66, .18, (.84, .96, .98)), (17.6, 1.50, 12.35, .24, (1, .84, .7)), (17.3, 1.46, 2.75, .18, (1, .84, .7))): jar(K, (x, y, z), h, t)
    for x, z, y, a, b, col in ((8.62, 5.66, 1.306, .30, .24, SAFFRON), (18.55, 8.35, 1.326, .34, .26, MADDER), (12.28, 9.24, 1.266, .30, .22, TEAL), (17.62, 12.68, 1.506, .40, .26, INDIGO)): X, Z = np.meshgrid(np.linspace(-a / 2, a / 2, 7), np.linspace(-b / 2, b / 2, 7)); K.grid("cloth", np.stack([X + x, 0 * X + y, Z + z], -1), np.stack([X, Z], -1), np.where((np.abs(X) > a * .3)[..., None], LINEN * .9, col), 0, "house", n=np.broadcast_to(UP, X.shape + (3,)))
    # ladders, jars at doors and at the fords where water is fetched
    model(K, "wooden_ladder_01", (7.0, 0, 5.72), 90, h=1.40, g=G) if False else None
    for x, z, h, t in ((3.10, 6.86, .22, (1, .84, .7)), (7.12, 3.10, .24, (1, .84, .7)), (7.34, 3.07, .17, (.84, .96, .98)), (19.08, 2.9, .24, (1, .84, .7)), (13.08, 5.92, .20, (.84, .96, .98)), (9.08, 9.86, .22, (1, .84, .7)), (3.10, 12.9, .24, (1, .84, .7)), (18.10, 12.88, .22, (.84, .96, .98)), (2.90, 9.90, .22, (1, .84, .7)), (4.10, 9.90, .18, (1, .9, .8)), (13.90, 3.90, .22, (1, .84, .7)), (15.12, 3.88, .17, (.84, .96, .98)), (18.92, 11.12, .22, (1, .84, .7)), (9.90, 6.06, .18, (1, .84, .7)), (11.12, 8.92, .20, (1, .9, .8))): jar(K, (x, 0, z), h, t, "world")
    for fr, a, b, y0, y1, n in ((frS(2.99), 8.72, 9.0, .5, 1.5, 9), (frW(16.0), 12.1, 12.5, .3, 1.5, 12), (frS(9.0), 2.0, 2.24, .4, 1.4, 8)): ivy(K, fr, a, b, y0, y1, n, (GREEN, LUSH, C("#b0486a")), .03)


def outskirts(K):
    """Houses, shades, a well and gear outside the board: the same village goes on."""
    for i, (a, b, c, d, h, skin, col) in enumerate(FAR_HOUSES):
        y = float(land((a + b) / 2, d + .1)); L = b - a; S = (("door", .30, .40, .86), ("win", .68, .66, .19, .28), ("win", .88, .66, .13, .24)) if L > 1.5 else (("door", .36, .38, .84), ("win", .76, .62, .16, .26)); near = rect((a + b) / 2, (c + d) / 2, 0, W, 0, H) < 7; K.coarse = not near; house(K, a, b, c, d, h, skin, S=S, W=(("win", .5, .66, .18, .28),), color=col, awnS=(.50, .98, 1.18, .42, (TEAL, SEA, TEAL, OCHRE)[i % 4]) if i % 3 != 1 else None, y=y, body=False); K.coarse = False
        if i % 4 == 1: dome(K, ((a + b) / 2, y + h + .02, (c + d) / 2), min(b - a, d - c) * .34)
        for _ in range(3): jar(K, (R.uniform(a + .2, b - .2), y + h, R.uniform(c + .2, d - .2)), R.uniform(.18, .28), (1, .84, .7) if R.random() < .6 else (.84, .96, .98))
        if i % 3 == 0: p, q = np.array([a + .15, y + h, (c + d) / 2]), np.array([b - .15, y + h, (c + d) / 2]); [K.beam("timber", v, v + UP * .42, .026, .026, .85, g="house") for v in (p, q)]; line(K, p + UP * .40, q + UP * .40, .05, [(.35, .28, .24, (LINEN, SAFFRON, MADDER)[i % 3]), (.75, .30, .26, (TEAL, INDIGO, LINEN)[i % 3])])
        jar(K, (a - .14, y, d - .2), .26, (1, .84, .7)); jar(K, (a - .16, y, d - .5), .20, (.84, .96, .98))
    wind_tower(K, 20.9, -4.6, .9, 3.4); wind_tower(K, 9.0 - .9, -5.6, .9, 3.0); well(K, (21.9, 0, 8.4)); well(K, (-1.4, 0, .2)); well(K, (7.6, 0, 16.6))
    for x0, x1, z0, z1, h, col in ((-3.0, -1.5, 14.9, 16.1, 1.15, TEAL), (18.4, 19.9, 16.2, 17.3, 1.1, SEA), (20.0, 21.6, -7.4, -6.2, 1.3, TEAL), (21.6, 22.6, 13.6, 14.7, 1.2, SEA), (6.6, 8.2, -1.7, -.7, 1.2, TEAL)): y = float(land((x0 + x1) / 2, (z0 + z1) / 2)); K.at = (np.eye(3), np.array([0, y, 0])); canopy_cloth(K, x0, x1, z0, z1, h, col); K.at = None
    m = lambda n, x, z, yaw=0, w=None, h=None: model(K, n + "_01", (x, float(land(x, z)) - .01, z), yaw, h=h, w=w)
    m("barrel_cluster", 7.0, -1.1, 0, h=.42); m("grain_sheaf", 7.7, -1.2, 20, h=.40); m("saddle_bundle", -2.6, 15.4, 30, h=.34); m("pannier_pair", -1.9, 15.6, 0, .6); m("grindstone", 19.0, 16.7, 20, h=.46); m("net_bundle", 19.6, 16.8, 0, h=.3); m("tent_roll", 22.1, 14.1, 40, .5); m("travel_pack", 21.9, 14.5, 0, h=.34); m("crate_sack_stack", 20.7, -6.8, 0, h=.5); m("cloth_jar", 21.2, -6.6, 0, h=.36); m("wash_tub", 22.0, 9.4, 0, .5); m("waterskins", 21.6, 7.9, 0, h=.3); m("produce_basket", -1.8, .9, 0, h=.3); m("loom" if False else "sewing_hamper", 8.3, -1.0, 0, .4)
    for x, z, s in ((-2.4, 17.6, .7), (20.6, 18.0, .8), (24.6, 17.4, .9), (-7.4, 3.6, .7), (30.4, 1.6, 1.1), (27.6, 1.0, .8), (-9.2, 12.8, .9), (9.0, 22.4, .8), (18.6, 21.6, .9)): K.rock((x, float(land(x, z)) + s * .15, z), (s * 1.3, s * .8, s), np.array([1.05, .98, .9]), "rock", 2, .35, "land")


def growth(K):
    dry_, wet_ = (3, 4), (0, 1, 2, 5); y_ = lambda x, z: float(land(x, z)) if not (0 <= x <= W and 0 <= z <= H) else 0.0
    kinds = ("greens", "wheat", "melon", "young")
    for x, z in FIELDS: crop(K, x, z, kinds[(x // 5 + z // 4) % 4], 1.0)
    placed = []
    def ok(x, z, h, r, gap=1.3):
        if any(rect(x, z, a - .3, b + .3, c - .3, d + .3) == 0 for a, b, c, d, *_ in PLOTS + FAR_HOUSES) or to_canal(x, z) < .28: return False
        hx, hz = x + .69 * h, z - 1.195 * h                                          # the ground its crown hides from the usual view
        if rect(hx, hz, 0, W, 0, H) < r * .75 or rect(x + .35 * h, z - .6 * h, 0, W, 0, H) < .2: return False
        return all((x - a) ** 2 + (z - b) ** 2 > gap * gap for a, b in placed)
    for x, z, h in ((3.98, 1.02, 2.5), (6.02, 1.0, 2.3), (13.02, 2.98, 2.7), (16.98, 1.02, 2.6), (12.98, .06, 2.6), (20.94, 3.94, 2.6), (20.95, 1.0, 2.9), (.05, .98, 2.2)): palm(K, (x, 0, z), h, (Q.uniform(-.05, .05), Q.uniform(-.05, .02)), 16, 1.15); placed.append((x, z))
    n = t = 0
    while n < 74 and t < 9000:
        t += 1; near = Q.random() < .62; x, z = Q.uniform(X0 + 1, X1 - 1), Q.uniform(Z0 + 1, Z1 - 1); h = Q.uniform(2.7, 4.6)
        if near and to_canal(x, z) > 2.2 or rect(x, z, 0, W, 0, H) < .5 or not ok(x, z, h, 1.6): continue
        n += 1; placed.append((x, z)); palm(K, (x, y_(x, z), z), h, (Q.uniform(-.10, .10), Q.uniform(-.08, .08)), 16, None, Q.uniform(.92, 1.06), Q.random() < .6, dry=5)
    n = t = 0
    while n < 330 and t < 20000:
        t += 1; x, z = Q.uniform(-70, 100), Q.uniform(-95, 60); c = min(abs(z - 7.5) / 6.5, abs(x - 10.5) / 4.5)
        if rect(x, z, X0, X1, Z0, Z1) < .5 or Q.random() > np.exp(-c * c) + .012: continue
        n += 1; far_palm(K, (x, y_(x, z), z), Q.uniform(3.4, 5.4), Q.uniform(.86, 1.05))
    for z in range(H):                                                                    # grass and flowers follow the water
        for x in range(W):
            s = sym(x, z)
            if s not in ".f": continue
            for k in range(13):
                a, b = x + Q.uniform(.03, .97), z + (Q.uniform(.02, .26) if k % 3 else Q.uniform(.84, .98)); m = float(moist(a, b))
                if (x, z) in ((5, 5), (5, 6)) and abs(a - x - .5) < .2: continue
                if s == "f" and k > 3: break
                if Q.random() < (m - .42) * 1.9: name = ("grass", "grass", "grass", "flower", "fern", "grass")[Q.integers(6)]; plant(K, (a, 0, b), name if name != "fern" else "greens", Q.uniform(.34, .60) if name != "fern" else Q.uniform(.3, .42), 1.0, k=wet_ if name == "grass" else None)
                elif m < .16 and k < 2 and Q.random() < .24: plant(K, (a, 0, b), "grass", Q.uniform(.30, .46), 1.35, k=dry_)
    for z in range(Z0, Z1):                                                               # reeds and papyrus stand in the deep reaches
        for x in range(X0, X1):
            if chan(x, z) != "~" or sym(x, z) in "b+": continue
            brd = 0 <= x < W and 0 <= z < H
            for _ in range(2 if brd else 4):
                if Q.random() < (.62 if brd else .3): continue
                e = Q.choice([.07, .93]) if not brd else (.07 if Q.random() < .8 else .93); a, b = (x + e, z + Q.random()) if x == 10 and z not in (4, 10) else (x + Q.random(), z + e); plant(K, (a, WATER - .03, b), "stalk", Q.uniform(.34, .46) if brd else Q.uniform(.5, .95), 1.0)
    n = 0
    while n < 1500:
        x, z = Q.uniform(X0, X1), Q.uniform(Z0, Z1)
        if rect(x, z, 0, W, 0, H) < .05 or to_canal(x, z) < .16 or any(rect(x, z, a, b, c, d) < .12 for a, b, c, d, *_ in PLOTS + FAR_HOUSES): continue
        m = float(moist(x, z))
        if Q.random() > .10 + m: continue
        n += 1
        if m > .35: name = ("grass", "grass", "grass", "flower", "greens", "grass")[Q.integers(6)]; plant(K, (x, y_(x, z), z), name, Q.uniform(.5, .95), 1.0, 2, k=wet_ if name == "grass" else None)
        else: plant(K, (x, y_(x, z), z), "grass", Q.uniform(.4, .8), 1.35, k=dry_)
    n = t = 0
    while n < 85 and t < 5000:
        t += 1; x, z = Q.uniform(X0, X1), Q.uniform(Z0, Z1); s = Q.uniform(.45, .9)
        if rect(x, z, 0, W, 0, H) < .45 or not .4 < to_canal(x, z) < 6 or Q.random() > float(moist(x, z)) + .25 or any(rect(x, z, a, b, c, d) < .3 for a, b, c, d, *_ in PLOTS + FAR_HOUSES): continue
        n += 1; bush(K, (x, y_(x, z), z), s, ((OLIVE, GREEN), (GREEN, LUSH), (GREEN, C("#c25878") * .9, LUSH), (LUSH, OLIVE))[Q.integers(4)])
    for x, z, h in ((-2.0, 8.0 - .4, 0), ): pass
    for x, z, h in ((21.7, 3.0 - 3.6, 2.6), (24.4, 10.0 - 1.0, 2.4), (-1.2, 1.4, 1.7), (22.0, 16.4, 2.0), (6.6, -.9 - 1.6, 2.4), (-6.6, 1.0, 2.2), (28.0, 3.2, 2.8), (17.8, -2.4, 2.2)): tree(K, (x, y_(x, z), z), h, (OLIVE * 1.25, GREEN * 1.3, OLIVE * 1.4), .38, .8)


def weather(K, parts):
    """Age: broad stains, streaks under the parapets, dust at the foot of walls, green slime at the water line."""
    for k, p in parts.items():
        if k in ("props", "leaf", "farleaf", "sprig", "far"): continue
        V, T, M, L, up = p[0], p[3], p[4], p[5], p[1][:, 1]; s = np.isin(L, STONE); v = V[s]
        if not len(v): continue
        u = up[s]; wall = u < .5; a = .90 + .20 * fbm(v * .42 + 3, 3, 60); b = fbm(v * [2.8, .24, 2.8] + 9, 3, 61); a = a * np.where(wall & (v[:, 1] > 0), 1 - .26 * np.clip((b - .52) * 4, 0, 1), 1.0); t = T[s] * a[:, None]
        if k in ("house",): d = np.clip(1 - v[:, 1] / .42, 0, 1) * np.where(wall, 1, 0) * (.45 + .6 * fbm(v * 2.0, 2, 62)); d = np.where(v[:, 1] < 1.0, d, 0)[:, None]; t = t * (1 - .5 * d) + t * np.array([.82, .70, .54]) * .5 * d
        slime = np.clip(1 - np.abs(v[:, 1] + .11) / .10, 0, 1) * (wall) * (k == "world"); t = t * (1 - slime[:, None] * .6) + t * np.array([.66, .82, .48]) * slime[:, None] * .6
        T[s] = np.clip(t, .02, 1.98)


def build():
    K = Kit(); board(K); channels(K); country(K); places(K); village(K); outskirts(K); growth(K); mesas(K); return K
