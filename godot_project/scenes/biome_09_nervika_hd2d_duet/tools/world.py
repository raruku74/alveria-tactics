"""白銀の大冬蔵と凍湖の雪道: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Only the sides the fixed camera can see are worked out (it looks north-north-east): south, west and top. Everything on the board stands on
tiles nobody can enter, on the borders between tiles, or above the heads."""
import numpy as np
from goods import *
from board import *
import land
from land import ST, WATER

L1, L2 = 1 * E, 2 * E
FIRES, LAMPS, STANDS = [], [], {}
# FIRES  position, energy, reach, size: baked into the warm channel       LAMPS  position, strength, size: the glow one sees
# STANDS tile -> where the feet go inside it, when something shares the tile


def lamp(p, e=1.0, reach=4.2, size=.07, halo=True):
    FIRES.append((np.asarray(p, float), e, reach, size))
    if halo: LAMPS.append((np.asarray(p, float), e, size))


def lamps(ps, *a, **k): [lamp(p, *a, **k) for p in ps]
def gy(x, z): return float(land.surface(x, z))
def grid(*parts): return np.unique(np.round(np.concatenate([np.arange(a, b + 1e-6, s) for a, b, s in parts]), 4))


# --- snow -----------------------------------------------------------------------------------------------------------------------------------
def snow_sheet(M, xs, zs, f, g, skip=None, sink=None, e=None):
    X, Z = np.meshgrid(xs, zs); Y = f(X, Z) - (0 if sink is None else sink(X, Z)); N = land.normal(f, X, Z, e or max(.09, (xs[1] - xs[0]) * .6)); c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); mx, mz = (X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2; top = np.maximum(np.maximum(Y[:-1, :-1], Y[1:, 1:]), np.maximum(Y[1:, :-1], Y[:-1, 1:])).ravel(); on = top > WATER - .05
    if skip is not None: on &= ~skip(mx, mz)
    a = a[on]; turn = np.abs(Y.ravel()[a] - Y.ravel()[a + c + 1]) > np.abs(Y.ravel()[a + 1] - Y.ravel()[a + c]); p, q = a[~turn], a[turn]; F = np.concatenate([np.stack([p, p + 1, p + c + 1], 1), np.stack([p, p + c + 1, p + c], 1), np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)]); used, inv = np.unique(F, return_inverse=True); P = np.stack([X, Y, Z], -1).reshape(-1, 3)[used]; T = SNOW * (.96 + .08 * fbm(flat(P[:, 0], P[:, 2], .35), 2, 32))[:, None]
    M.add("snow", P, N.reshape(-1, 3)[used], P[:, [0, 2]] * 0, inv.reshape(-1, 3), T, 0.0, g, raw=True, shadow=False)


def ground(M):
    masonry = lambda x, z: (x > 5) & (x < 27) & (z > 7) & (z < 12) | (x > 17) & (x < 19) & (z > 5) & (z < 12) | (x > 11) & (x < 15) & (z > 6) & (z < 7.1) | (x > 7) & (x < 9) & (z > 11) & (z < 12)
    xs, zs = grid((-7, -1, .3), (-1, 20, .15), (20, 28.6, .3), (5, 5, 1), (17, 17, 1), (19, 19, 1), (27, 27, 1), (11, 15, 1), (7, 9, 1)), grid((-5.6, 0, .28), (0, 16.6, .15), (16.6, 21.4, .24), (5, 7, 1), (12, 12, 1)); snow_sheet(M, xs, zs, land.wild, "field", masonry)
    open_ = lambda x, z: (x > 11) & (x < 15) & (z < 7) & (z > 6) | (x > 7) & (x < 9) & (z > 11) | (x > 17) & (x < 19)
    pave = lambda x, z: land.plaza(x, z) - .10 * ((x < 17) & (land.bare(x, z) > .9)); snow_sheet(M, grid((5, 17, .1)), grid((7, 12, .1)), pave, "field", open_, e=.07); snow_sheet(M, grid((19, 27, .16)), grid((7, 12, .125)), land.plaza, "field")
    inner = lambda x, z: (x > -6.4) & (x < 27.9) & (z > -4.9) & (z < 20.7); snow_sheet(M, grid((-46, -14, .9), (-14, 42, .5), (42, 78, .9)), grid((-60, -14, .9), (-14, 34, .5), (34, 48, .9)), land.wild, "field", inner, lambda x, z: .05 * ((x > -7) & (x < 28.6) & (z > -5.6) & (z < 21.4)))
    snow_sheet(M, np.arange(-190, 230, 3.0), np.arange(-260, 80, 3.0), land.wild, "fieldfar", lambda x, z: (x > -43) & (x < 75) & (z > -57) & (z < 45), lambda x, z: .08 + 0 * x); snow_sheet(M, np.arange(-560, 620, 14.0), np.arange(-640, 90, 14.0), land.wild, "fieldfar", lambda x, z: (x > -180) & (x < 220) & (z > -250), lambda x, z: .5 + 0 * x)


# --- walls of the hill, stairs, paving, bridge ------------------------------------------------------------------------------------------------
def coping(M, fr, s0, s1, y, seed=0, thick=.13, ice=True, out=.10):
    """Cap stones with a cornice of snow that hangs a little over, and icicles below it."""
    ledge(M, fr, s0, s1, y - .10, out, .10, PALE, .8, back=.30, seed=seed, shadow=False); r = np.random.default_rng(seed + 3); s = s0
    while s < s1 - .1:
        w = min(r.uniform(.7, 1.9), s1 - s); t = thick * r.uniform(.65, 1.25); M.pillow(fr(np.array(s), np.array(y), np.array(-.34)), fr(np.array(s + w + .05), np.array(y), np.array(-.34)), fr(np.array(s), np.array(y), np.array(out + r.uniform(.0, .055))), t, seed + int(s * 7), nv=6, lump=.38); s += w * r.uniform(.96, 1.04) + (r.uniform(.0, .25) if r.random() < .25 else 0)
    if ice: [M.spikes(fr(np.array(a), np.array(y - .10), np.array(out - .015)), fr(np.array(a + w), np.array(y - .10), np.array(out - .015)), int(w * 11), .04, r.uniform(.18, .40), .019, seed + int(a * 5)) for a in np.arange(s0 + .2, s1 - .8, 1.5) for w in [r.uniform(.6, 1.2)] if r.random() < .72]


def terraces(M):
    up = south(5, L1, 7.0); [wall(M, up, a, b, 0, L1 - .10, course=.30, brick=.56, seed=s, spread=.12) or coping(M, up, a, b, L1 + .02, s) for a, b, s in ((-.42, 6.0, 1), (10.0, 12.05, 2))]; M.solid(4.6, L1, 6.6, 11, L2, 6.98); M.solid(15, L1, 6.6, 17, L2, 6.98)
    lo = south(5, 0, 12.0); [wall(M, lo, a, b, -.12, L1 - .10, course=.32, brick=.60, seed=s, spread=.12, base=GRANITE * .97) or coping(M, lo, a, b, L1 + .02, s, ice=True) for a, b, s in ((0, 2.0, 4), (4.0, 7.0, 5), (9.0, 12.0, 6), (14.0, 21.6, 7))]; M.solid(5, -.2, 11.6, 7, L1, 11.98); M.solid(9, -.2, 11.6, 17, L1, 11.98); M.solid(19, -.2, 11.6, 26.6, L1, 11.98)
    w = west(5.0, 0, 7.6); wall(M, w, 0, 4.4, -.12, L1 - .10, course=.32, brick=.60, seed=9, spread=.12); coping(M, w, .5, 4.42, L1 + .02, 9); M.solid(5.02, -.2, 7, 5.4, L1, 12)
    stairs(M, 11, 15, 6, 7, L1, L2, seed=1); stairs(M, 7, 9, 11, 12, 0, L1, seed=2)
    for x, z, y in ((10.88, 6.52, L1), (15.12, 6.52, L1), (6.88, 11.52, 0), (9.12, 11.52, 0)): M.box("trim", (x, y + .53, z), (.24, 1.12, 1.06), tone(PALE, .04), bevel=.024, jit=.006); M.cap((x, y + 1.09, z), .24, 1.06, .12, seed=int(x)); M.box("trim", (x, y + .62, z + .56), (.30, 1.30, .26), tone(PALE, .04), bevel=.03); M.heap((x, y + 1.26, z + .56), .19, .16, int(x * 3), n=5, seg=10)
    paving(M, 5, 17, 7, 12, L1 + land.PAVED, skip=lambda x, z: land.bare(np.linspace(x, x + 1, 7)[:, None], np.linspace(z, z + 1, 7)[None]).max() < .05 or (x, z) in ((7, 11), (8, 11))); [M.box("stone", (x_, L1 + land.PAVED - .045, z_), (w_, .02, d_), MORTAR * .72, bevel=0, g="flat", shadow=False) for x_, z_, w_, d_ in ((11, 9, 12, 4), (6, 11.5, 2, 1), (13, 11.5, 8, 1))]
    # the brook: banks, still ice, two frozen falls
    w = west(19.0, 0, 5.0); wall(M, w, 0, 7.0, -.1, L1 - .06, course=.30, brick=.55, seed=12, spread=.13, base=GRANITE * .95); wall(M, w, 0, 2.3, L1 - .06, 1.32, course=.30, brick=.55, seed=17, spread=.13, base=GRANITE * .95); coping(M, w, 0, 2.35, 1.42, 13, ice=False); coping(M, w, 2.35, 7.05, L1 + .06, 12, ice=False); M.solid(19.02, -.2, 5, 19.4, L1, 12); M.solid(16.6, -.2, 7, 16.98, L1, 12); fs = south(17, 0, 5.02); wall(M, fs, -.1, 2.1, .3, BROOK_HIGH - .02, course=.28, brick=.5, seed=13); wall(M, west(17.02, 0, 5), -.0, 7.0, .3, L1, course=.30, brick=.55, seed=14)
    for i, (x, z, s) in enumerate(((17.05, 5.2, .5), (18.9, 5.4, .45), (17.2, 7.3, .42), (18.75, 11.6, .5), (17.15, 11.7, .45), (17.0, 3.2, .5), (18.95, 2.0, .45), (18.9, 4.3, .5), (17.05, .7, .42), (18.92, 4.88, .62))): y = gy(x, z) if z < 5 else BROOK; M.rock((x, y + .02, z), (s * 1.1, s * .9, s), tone(DARKSTONE, .08), sub=2); M.heap((x, y + s * .34, z), s * .42, s * .26, i, n=5, seg=10)
    wav = lambda b: (lambda X, Z: b + .035 * (fbm(flat(X, Z, 1.3), 2, 51) - .5)); frozen(M, np.linspace(17.0, 19.02, 12), np.linspace(5.0, 12.05, 40), wav(BROOK)); frozen(M, np.linspace(16.9, 19.1, 12), np.linspace(-9, 5.05, 60), lambda X, Z: BROOK_HIGH + .03 * (fbm(flat(X, Z, 1.3), 2, 52) - .5) - np.maximum(-Z - 8, 0) * .16)
    [M.heap((x, y, z), r, h, i + 60, squash=q, yaw=a, n=7, seg=16) for i, (x, y, z, r, h, q, a) in enumerate(((19.42, 1.20, 4.92, .62, .74, 1.3, 20), (19.30, 1.30, 5.45, .42, .30, 1.2, 70), (19.75, 1.5, 4.45, .6, .52, 1.2, 0)))]
    icefall(M, fs, .02, 1.98, BROOK_HIGH + .02, BROOK, seed=3); fl = south(17, 0, 12.02); wall(M, fl, 0, 2, -.1, BROOK - .02, course=.28, brick=.5, seed=15); icefall(M, fl, .05, 1.95, BROOK + .02, WATER, seed=4, deep=.20); icefall(M, w, 4.6, 6.0, L1 - .02, BROOK, seed=8, deep=.06, foot_=.10)


def bridge(M, x0=16.86, x1=19.14, z0=8, z1=10, y=L1 + .03):
    """木橋: beams, planks, a rail on either side, and snow that feet and runners have packed in the middle."""
    for z in (z0 + .16, (z0 + z1) / 2, z1 - .16): M.beam("log", (x0 - .1, y - .17, z), (x1 + .1, y - .17, z), .17, .19, TAR, step=.7)
    deck(M, x0, x1, z0 + .02, z1 - .02, y, "z", .21, seed=3); r = np.random.default_rng(4)
    for z in (z0 + .07, z1 - .07):
        for x in np.linspace(x0 + .06, x1 - .06, 4): M.beam("wood", (x, y - .10, z), (x, y + .72, z), .085, .085, tone(TIMBER, .06), up=(0, 0, 1), step=9); M.heap((x, y + .72, z), .075, .09, int(x * 9), n=4, seg=8)
        M.beam("wood", (x0, y + .60, z), (x1, y + .60, z), .055, .075, tone(OLDWOOD, .06)); M.beam("wood", (x0, y + .32, z), (x1, y + .32, z), .040, .055, tone(OLDWOOD, .06)); s = np.linspace(x0 + .06, x1 - .06, 4); [M.pillow((a + .06, y + .635, z - .035), (b - .06, y + .635, z - .035), (a + .06, y + .635, z + .035), .06, int(a * 5), nu=6, nv=2, lump=.5) for a, b in zip(s[:-1], s[1:])]; M.spikes((x0 + .1, y - .06, z + (.09 if z > 9 else -.09)), (x1 - .1, y - .06, z + (.09 if z > 9 else -.09)), 16, .05, .30, .02, int(z))
    for z, w in ((z0 + .12, .32), (z1 - .44, .32)): M.pillow((x0 + .02, y - .004, z), (x1 - .02, y - .004, z), (x0 + .02, y - .004, z + w), .055, int(z * 3), nu=14, nv=4, lump=.6, cover=lambda s, t, z=z: .16 - np.abs(t - .16) * .8 + (fbm(np.stack([s * 1.7 + z, 0 * s, t], -1), 2, 5) - .45) * .5)


def jetty(M, x0=12, x1=14, z0=12, z1=14, y=L1 + .03):
    """木の桟橋: it stands dry-shod on the ice, collars of ice round its feet."""
    for z in (z0 + .45, z1 - .18):
        M.beam("log", (x0 - .04, y - .15, z), (x1 + .04, y - .15, z), .15, .16, TAR, step=.7)
        for x in (x0 + .14, x1 - .14): M.lathe("log", (x, WATER - .15, z), [(0, .115), (L1 + .10, .095)], tone(TAR, .08), 9); M.lathe("snow", (x, WATER - .02, z), [(0, .27), (.05, .22), (.10, .13)], SNOW, 11, cap=(False, True), wob=.12, shadow=False)
    M.beam("log", (x0 + .14, .12, z1 - .2), (x0 + .14, y - .2, z0 + .4), .07, .07, tone(TAR, .08), step=9); deck(M, x0, x1, z0 + .02, z1, y, "x", .20, seed=5)
    for x, z in ((x0 + .07, z1 - .07), (x1 - .07, z1 - .07)): M.lathe("log", (x, y - .1, z), [(0, .085), (.42, .080)], tone(TAR, .08), 9); M.heap((x, y + .31, z), .105, .12, int(x), n=5, seg=9)
    M.tube("straw", [(x1 - .07, y + .20, z1 - .07), (x1 - .02, y + .02, z1 - .02), (x1 + .10, .35, z1 + .10), (x1 + .34, WATER + .03, z1 + .26), (x1 + .8, WATER + .03, z1 + .2)], .016, rgb("#b99a68"), 5, shadow=False); [M.lathe("straw", (x1 - .07, y + .10 + .04 * k, z1 - .07), [(0, .095), (.02, .102), (.04, .095)], rgb("#b99a68"), 9, cap=(False, False), shadow=False) for k in range(3)]
    for x, d in ((x0 + .02, .26), (x1 - .30, .28)): M.pillow((x, y - .004, z0 + .1), (x + d, y - .004, z0 + .1), (x, y - .004, z1 - .24), .055, int(x), nu=4, nv=12, lump=.6)
    M.spikes((x0 + .1, y - .06, z1 + .01), (x1 - .1, y - .06, z1 + .01), 18, .05, .36, .022, 9); M.spikes((x0 - .01, y - .06, z0 + .2), (x0 - .01, y - .06, z1 - .1), 14, .05, .28, .02, 10)
    for q in (.0, 1.0): M.beam("wood", (x0 + .55 + q * .34, WATER - .02, z1 + .22), (x0 + .55 + q * .34, y + .04, z1 + .02), .045, .045, tone(OLDWOOD, .06), step=9)
    [M.beam("wood", (x0 + .55, WATER + .16 + k * .21, z1 + .20 - k * .042), (x0 + .89, WATER + .16 + k * .21, z1 + .20 - k * .042), .036, .036, tone(OLDWOOD, .06), step=9) for k in range(5)]


# --- the great winter store --------------------------------------------------------------------------------------------------------------------
def rose(M, fr, s, y, r=.46, g="world"):
    """A round window with the snow crystal in its tracery."""
    a = np.linspace(0, 2 * np.pi, 25)[:-1]; C_ = np.stack([np.sin(a), np.cos(a)], 1); M.plate("lattice", fr, C_ * r + [s, y], 0, CREAM, .014, g=g, shadow=False, exact=True, mask=1.0)
    for k in range(12): b = np.linspace(k, k + 1, 4) * np.pi / 6; P = np.concatenate([np.stack([np.sin(b), np.cos(b)], 1) * r, np.stack([np.sin(b), np.cos(b)], 1)[::-1] * (r + .13)]) + [s, y]; M.plate("board", fr, P, .07, tone(BIRCHW, .05), .0, g=g, bevel=.01, shadow=False)
    for c in crystal(r * .93): M.plate("wood", fr, c + [s, y], .035, TIMBER * .7, .016, g=g, shadow=False)


def store(M, cx=13.0, z=2.75, y0=L2, tag="store."):
    """高床式の大冬蔵: twelve posts under wide flat stones, a dark body of logs, a pale loft that juts out on every side with its gallery,
    and a slate roof steep enough to shed a winter."""
    M.tag = tag
    with Put(M, (cx, y0, z)):
        base, floor_, mid, eave, half = .95, 1.13, 2.72, 3.60, 2.86; drop = half * 1.04; ridge = eave + drop; zb, zf = -1.42, 1.38; hx = 2.28; gx, gb, gf = 2.72, -1.86, 1.86
        for i, x in enumerate((-2.1, -.72, .72, 2.1)): [footing(M, x, z_, 0, base, seed=i * 3 + j) for j, z_ in enumerate((-1.25, 0, 1.2))]
        for z_ in (-1.25, 0, 1.2): M.beam("log", (-hx - .34, base + .09, z_), (hx + .34, base + .09, z_), .20, .18, TAR, step=.7)
        for x in (-2.1, -.72, .72, 2.1): M.beam("log", (x, base + .20, zb - .1), (x, base + .20, zf + .32), .17, .14, TAR, step=.7)
        M.box("wood", (0, floor_ + .03, 0), (hx * 2, .06, 2.8), TIMBER * .6, bevel=0, shadow=False); M.solid(-hx, base + .02, zb, hx, mid, zf)
        s, w = south(-hx, 0, zf), west(-hx, 0, zb); lw = 2.80; dr = Slot(hx - .52, hx + .52, floor_ - .1, floor_ + 1.36); wl = [Slot(q - .20, q + .20, floor_ + .62, floor_ + 1.12) for q in (.86, 2 * hx - .86)]; logs(M, s, 0, 2 * hx, floor_, mid, .235, [dr] + wl, seed=1); ww = [Slot(q - .19, q + .19, floor_ + .66, floor_ + 1.14) for q in (.75, 2.05)]; logs(M, w, 0, lw, floor_, mid, .235, ww, half=1, seed=2)
        # great door: carved posts, two leaves, one of them open on the light within
        for q in (-1, 1): M.box("board", s(hx + q * .60, floor_ + .70, .06), (.19, 1.46, .20), tone(BIRCHW, .03), s.m, bevel=.03, shadow=False); [M.lathe("board", s(hx + q * .60, floor_ + .14 + k * .22, .16), [(-.05, .055), (0, .085), (.05, .055)], tone(BIRCHW, .05), 7, rot=ry(90) @ rz(90), shadow=False) for k in range(6)]
        M.box("board", s(hx, floor_ + 1.46, .08), (1.56, .20, .24), tone(BIRCHW, .03), s.m, bevel=.03, shadow=False); M.plate("board", s, np.array([(-.62, 1.55), (.62, 1.55), (.36, 1.70), (0, 1.78), (-.36, 1.70)]) + [hx, floor_], .08, tone(BIRCHW, .03), .06, shadow=False, bevel=.015); door(M, s, hx - .26, .50, 1.36, BLUE, d=.03, arch=False, frame=None, y0=floor_); M.plate("glow", s, [(hx, floor_), (hx + .50, floor_), (hx + .50, floor_ + 1.36), (hx, floor_ + 1.36)], 0, rgb("#ffa040"), -.10, mask=.62, shadow=False)
        with Put(M, s(np.array(hx + .50), np.array(floor_), np.array(.04)), -112): door(M, south(0, 0, 0), -.25, .49, 1.34, BLUE, arch=False, frame=None)
        for q in (.86, 2 * hx - .86): pane(M, s, q, floor_ + .62, .36, .48, d=.02, shutters=BLUE * .95, glow=.95)
        for q in (.75, 2.05): pane(M, w, q, floor_ + .66, .34, .46, d=.02, glow=.8)
        # loft: beams that stick out, a floor, walls of boards set back behind the gallery
        for x in np.linspace(-gx + .12, gx - .12, 9): M.beam("log", (x, mid + .07, gb), (x, mid + .07, gf + .02), .13, .15, TAR * 1.05, step=.9)
        for z_ in np.linspace(gb + .14, gf - .7, 6): M.beam("log", (-gx - .02, mid + .07, z_), (-hx, mid + .07, z_), .13, .15, TAR * 1.05, step=9)
        M.box("board", (0, mid + .18, 0), (2 * gx + .10, .07, gf - gb + .08), tone(BIRCHW, .04), bevel=.014, shadow=False); M.solid(-gx, mid + .02, gb, gx, mid + .24, gf); y1 = mid + .21; zi = 1.02; si = south(-gx + .10, 0, zi); wo = west(-gx + .03, 0, gb); top = lambda q: ridge - .10 - np.abs(np.asarray(q) - gx + .10) * drop / half; hd = Slot(gx - .10 - .40, gx - .10 + .40, y1, y1 + 1.18); holes = [Slot(q - .23, q + .23, y1 + .36, y1 + .94) for q in (1.10, 2 * gx - 1.30)]
        boards(M, si, 0, 2 * gx - .20, y1, 0, .185, [hd] + holes, seed=3, top=lambda q: np.minimum(top(q), y1 + 1.62)); boards(M, wo, 0, gf - gb - .82, y1, eave + .10, .185, [Slot(q - .20, q + .20, y1 + .24, y1 + .68) for q in (.95, 2.02)], seed=4); M.solid(-gx + .05, mid, gb, gx - .05, eave + .05, zi - .02)
        for q in (1.10, 2 * gx - 1.30): pane(M, si, q, y1 + .36, .42, .54, d=.02, glow=1.0, frame=TIMBER)
        for q in (.95, 2.02): pane(M, wo, q, y1 + .24, .36, .42, d=.02, glow=.85, frame=TIMBER)
        door(M, si, gx - .10, .74, 1.14, OCHRE, arch=False, frame=TIMBER, y0=y1); f = south(0, 0, gf - .05)
        # gallery: carved posts, braces like arches, a balustrade under its own line of snow
        px = (-gx + .07, -1.48, -.62, .62, 1.48, gx - .07)
        for x in px: M.lathe("board", (x, y1, gf - .07), np.array([(0, .085), (.10, .085), (.14, .065), (.30, .088), (.52, .062), (.66, .086), (.72, .060), (.98, .058), (1.06, .085)]), tone(BIRCHW, .05), 9)
        for a, b in zip(px[:-1], px[1:]):
            m, hw = (a + b) / 2, (b - a) / 2 - .05; A = np.linspace(0, np.pi, 11); arc = np.stack([m + np.cos(A) * hw, y1 + .78 + np.sin(A) * min(hw * .75, .30)], 1); M.plate("board", f, np.concatenate([arc, [(m - hw - .05, y1 + .78), (m - hw - .05, y1 + 1.16), (m + hw + .05, y1 + 1.16), (m + hw + .05, y1 + .78)]]), .06, tone(BIRCHW, .05), -.05, shadow=False)
            rail(M, (a + .07, y1, gf - .07), (b - .07, y1, gf - .07), .50, seed=int(a * 9))
        rail(M, (-gx + .07, y1, zi + .05), (-gx + .07, y1, gf - .12), .50, seed=77); M.beam("wood", (-gx - .05, y1 + 1.21, gf - .07), (gx + .05, y1 + 1.21, gf - .07), .13, .13, tone(TIMBER, .04))
        # gable: boards, a round window with the crystal, a hatch, the beam with the hoist
        g0 = y1 + 1.27; fg = south(-gx, 0, gf - .10); tg = lambda q: ridge - .16 - np.abs(np.asarray(q) - gx) * drop / half; boards(M, fg, .62, 2 * gx - .62, g0, 0, .19, [], tone(BIRCHW * .92, .02), seed=6, top=tg); rose(M, fg, gx, g0 + .74, .44); M.beam("wood", fg(np.array(.30), np.array(g0 + .02), np.array(.04)), fg(np.array(2 * gx - .30), np.array(g0 + .02), np.array(.04)), .10, .14, tone(TIMBER, .04)); M.cast([(-gx, eave, gf - .10), (gx, eave, gf - .10), (0, ridge, gf - .10)], [[0, 1, 2]])
        M.beam("log", (0, ridge - .92, gf - .3), (0, ridge - .92, gf + .74), .13, .15, TAR, step=.8); M.pillow((-.06, ridge - .84, gf + .02), (.06, ridge - .84, gf + .02), (-.06, ridge - .84, gf + .72), .08, 5, nu=2, nv=6); M.lathe("iron", (0, ridge - 1.12, gf + .62), [(-.03, .11), (.03, .11)], IRON, 10, rot=rz(90)); M.tube("straw", [(.0, ridge - 1.10, gf + .73), (.0, floor_ + 2.2, gf + .73), (.01, floor_ + 1.98, gf + .73)], .013, rgb("#b99a68"), 4, shadow=False); M.tube("iron", [(.01, floor_ + 1.98, gf + .73), (.06, floor_ + 1.90, gf + .73), (.01, floor_ + 1.84, gf + .73), (-.05, floor_ + 1.90, gf + .73)], .014, IRON, 4, shadow=False)
        # roof
        za, zb_ = gb - .30, gf + .36; roof(M, (0, ridge, zb_), (0, ridge, za), half + .22, (half + .22) * drop / half, seed=2, thick=.30, lo=.50, hi=1.0); roof_body(M, (0, ridge, zb_), (0, ridge, za), half + .22, (half + .22) * drop / half); M.cast([(-half - .22, eave - .25, za), (half + .22, eave - .25, za), (0, ridge, za), (-half - .22, eave - .25, zb_), (half + .22, eave - .25, zb_), (0, ridge, zb_)], [[0, 1, 2], [3, 4, 5]], hides=False)
        for q in (-1, 1): a = np.array([q * (half + .24), eave - .26, zb_ + .03]); b = np.array([-q * .34, ridge + .40, zb_ + .03]); M.beam("board", a, b, .07, .22, tone(BIRCHW * .96, .03), up=(0, 0, 1) if False else UP, step=.8); M.lathe("board", b, [(-.02, .03), (.03, .075), (.09, .06), (.16, .015)], GOLD, 7, shadow=False)
        [M.plate("board", south(0, 0, zb_ + .02), np.array([(-.16, 0), (0, -.24), (.16, 0), (0, .12)]) * .9 + [q * (half + .22) * t, ridge - (half + .22) * drop / half * t - .20], .04, tone(BIRCHW, .05), shadow=False) for q in (-1, 1) for t in (.22, .40, .58, .76)]
        # steps of granite beside the door, not joined to the house: no mouse and no damp comes in this way
        lz0, lz1 = zf + .10, zf + .86; M.box("trim", (.0, floor_ - .09, (lz0 + lz1) / 2), (1.30, .14, .78), tone(PALE, .03), bevel=.02, jit=.005); wall(M, south(-.62, 0, lz1 - .04), 0, 1.24, 0, floor_ - .16, course=.20, brick=.36, seed=8); M.solid(-.62, 0, lz0, .62, floor_ - .02, lz1 - .06); M.pillow((.30, floor_ - .02, lz0 + .02), (.66, floor_ - .02, lz0 + .02), (.30, floor_ - .02, lz1), .09, 3, nu=5, nv=7)
        for k in range(5): x, hh = -.62 - .25 * (k + .5), (floor_ - .02) * (5 - k) / 6; M.box("trim", (x - .01, hh - .06, (lz0 + lz1) / 2), (.28, .12, .76), tone(PALE, .05), bevel=.018, jit=.004); wall(M, south(x - .125, 0, lz1 - .04), 0, .25, 0, hh - .12, course=.2, brick=.4, seed=20 + k, back=True); M.pillow((x - .12, hh, lz1 - .24), (x + .10, hh, lz1 - .24), (x - .12, hh, lz1), .06, k, nu=4, nv=4); M.pillow((x - .12, hh, lz0), (x + .10, hh, lz0), (x - .12, hh, lz0 + .18), .05, k + 9, nu=4, nv=3)
        M.cast([(-.62, 0, lz1 - .06), (-1.9, 0, lz1 - .06), (-.62, floor_, lz1 - .06), (-.62, 0, lz0), (-1.9, 0, lz0), (-.62, floor_, lz0)], [[0, 1, 2], [3, 4, 5], [1, 2, 5], [1, 5, 4]], hides=False)
        # what stands dry below the floor
        barrel(M, (-1.45, 0, .62), .60, snow=False); barrel(M, (-1.02, 0, .38), .56, tone(OLDWOOD * .9, .04), snow=False); crate(M, (1.36, 0, .50), (.56, .42, .46), 6, snow=0); crate(M, (1.44, .43, .46), (.44, .32, .38), -10, snow=0); sack(M, (.94, 0, .72), .44); sack(M, (1.0, 0, .30), .42, yaw=60); [split_log(M, (-2.0 + .15 * (i % 3) + .07 * (i // 3 % 2), .08 + .13 * (i // 3), .30), (0, 0, 1), .55, .072, i) for i in range(12)]
        # lights and cloth
        lamps([sconce(M, s, hx - .92, floor_ + .98), sconce(M, s, hx + .92, floor_ + .98)], 1.35, 4.6, .07); lamps([lantern(M, (x, y1 + 1.10, gf + .03), .24, hue=i, chain=.05) for i, x in enumerate((-1.05, 1.05))], .9, 4.0, .06); lamp(here(M, s(np.array(hx + .25), np.array(floor_ + .7), np.array(.12))), 1.1, 3.2, .20, halo=False); lamp(here(M, fg(np.array(gx), np.array(g0 + .74), np.array(.30))), .75, 3.0, .3, halo=False)
        for q in (1.10, 2 * gx - 1.30): lamp(here(M, si(np.array(q), np.array(y1 + .6), np.array(.28))), .42, 2.4, .16, halo=False)
        for q in (.95, 2.02): lamp(here(M, wo(np.array(q), np.array(y1 + .45), np.array(.30))), .34, 2.4, .16, halo=False)
        for q in (.75, 2.05): lamp(here(M, w(np.array(q), np.array(floor_ + .9), np.array(.32))), .34, 2.4, .16, halo=False)
        [banner(M, south(0, 0, gf + .02), x, y1 - .02, .60, 1.72, BLUE, .02) for x in (-2.12, 2.12)]; garland(M, (-1.44, y1 + .52, gf + .0), (-.66, y1 + .52, gf + .0), 6, .10, .20); garland(M, (.66, y1 + .52, gf + .0), (1.44, y1 + .52, gf + .0), 6, .10, .20); wreath(M, si, gx - .10, y1 + .74, .13, .06)
        # a chimney for the keeper's stove on the far slope
        chimney(M, (1.28, eave + 1.0, -1.1), ridge + .55, .46, seed=4)
        M.heap((-2.5, -.08, 1.0), .52, .42, 11, squash=1.5); M.heap((2.45, -.08, 1.15), .48, .34, 12, squash=1.3); M.heap((-2.4, -.08, -.6), .55, .50, 13, squash=1.7)
    M.tag = ""


def chimney(M, c, top, w=.44, seed=0, s=1.0, g="world", smoke_=True):
    """A stack of granite with a slab on four little feet and smoke that tells of the stove below."""
    x, y, z = c
    for fr in (south(x - w / 2, y, z + w / 2), west(x - w / 2, y, z - w / 2)): wall(M, fr, 0, w, 0, top - y, course=.16, brick=.24, seed=seed, spread=.12, bulge=.03, g=g)
    M.solid(x - w / 2 + .02, y, z - w / 2 + .02, x + w / 2 - .02, top, z + w / 2 - .02, "shade" if g == "world" else "shadefar"); M.box("trim", (x, top + .04, z), (w + .16, .09, w + .16), tone(PALE, .04), bevel=.02, g=g, shadow=False); M.box("glow", (x, top + .095, z), (w * .5, .02, w * .5), rgb("#ff7a22"), bevel=0, mask=.30, g=g, shadow=False); [M.box("trim", (x + a * w * .34, top + .16, z + b * w * .34), (.09, .16, .09), tone(PALE, .05), bevel=.01, g=g, shadow=False) for a in (-1, 1) for b in (-1, 1)]; M.box("slate", (x, top + .26, z), (w + .14, .05, w + .14), SLATE, bevel=.01, g=g, shadow=False); M.cap((x - .04, top + .285, z), w * .9, w, .10, seed=seed, g=g)
    if smoke_: smoke(M, (x, top + .18, z), s)


# --- hut, houses ------------------------------------------------------------------------------------------------------------------------------
def hut(M, cx=6.5, z=2.45, y0=L2, tag="hut."):
    """雪山の石造避難小屋: thick granite, a low arched door, a bell that is rung in the blizzard."""
    M.tag = tag
    with Put(M, (cx, y0, z)):
        hw, zb, zf, eave, half = 1.32, -1.30, 1.18, 1.42, 1.50; drop = half * 1.18; ridge = eave + drop; s, w = south(-hw, 0, zf), west(-hw, 0, zb); A = Arch(hw - .18, .40, .78, 1.24, .0); win = Slot(2 * hw - .60, 2 * hw - .24, .62, 1.02); wn = [Slot(q - .17, q + .17, .62, 1.0) for q in (.80, 1.72)]
        gable = lambda q: ridge - .10 - abs(q - hw) * drop / half
        wall(M, s, 0, 2 * hw, 0, eave, course=.235, brick=.42, holes=[A, win], seed=41, spread=.15, bulge=.04)
        n = 7
        for k in range(n): ya, yb = eave + (drop - .10) * k / n, eave + (drop - .10) * (k + 1) / n; q = (ridge - .10 - yb) * half / drop; q0 = (ridge - .10 - ya) * half / drop; (wall(M, s, hw - q0 + .04, hw + q0 - .04, ya, yb, course=.24, brick=.42, seed=50 + k, spread=.15, bulge=.04) if q0 > .16 else None)
        wall(M, w, 0, zf - zb, 0, eave, course=.235, brick=.42, holes=wn, seed=42, spread=.15, bulge=.04); quoin(M, -hw, zf, -1, 1, 0, eave, h=.30, long=.44, short=.26); quoin(M, hw, zf, 1, 1, 0, eave, h=.30, long=.44, short=.26); ring(M, s, A, .16, step=.20, base=PALE); M.solid(-hw + .02, 0, zb, hw - .02, eave, zf - .03); M.cast([(-hw, eave, zf - .04), (hw, eave, zf - .04), (0, ridge, zf - .04)], [[0, 1, 2]])
        M.plate("wood", s, [(hw - .60, 0), (hw + .24, 0), (hw + .24, 1.3), (hw - .60, 1.3)], 0, TIMBER * .3, d0=-.22, shadow=False); door(M, s, hw - .18, .80, 1.20, OCHRE, d=-.12, arch=True, frame=None); soffit(M, s, A, 0, -.14); pane(M, s, 2 * hw - .42, .62, .34, .40, d=-.05, frame=TIMBER, glow=1.0); [pane(M, w, q, .62, .32, .38, d=-.05, frame=TIMBER, glow=.9) for q in (.80, 1.72)]
        M.box("trim", s(hw - .18, .04, .16), (1.0, .10, .40), tone(PALE, .04), s.m, bevel=.02); za, zf_ = zb - .20, zf + .26; k = half + .10; roof(M, (0, ridge, zf_), (0, ridge, za), k, k * drop / half, seed=9, thick=.27, lo=.62, hi=1.1); roof_body(M, (0, ridge, zf_), (0, ridge, za), k, k * drop / half); chimney(M, (.72, eave + .5, -.70), ridge + .42, .42, seed=7)
        # bell cote on the front of the ridge
        for q in (-.21, .21): M.beam("wood", (q, ridge - .1, zf_ - .16), (q, ridge + .56, zf_ - .16), .075, .075, tone(TIMBER, .05), up=(0, 0, 1), step=9)
        M.beam("wood", (-.29, ridge + .50, zf_ - .16), (.29, ridge + .50, zf_ - .16), .07, .07, tone(TIMBER, .05), step=9); M.lathe("gold", (0, ridge + .20, zf_ - .16), [(0, .125), (.03, .115), (.10, .075), (.20, .055), (.235, .02)], GOLD * .9, 11, cap=(False, True)); [M.beam("slate", (0, ridge + .76, zf_ - .16), (q * .34, ridge + .50, zf_ - .16), .40, .035, SLATE, step=9) for q in (-1, 1)]; M.pillow((-.30, ridge + .56, zf_ - .36), (-.0, ridge + .80, zf_ - .36), (-.30, ridge + .56, zf_ + .04), .08, 3, nu=5, nv=5); M.pillow((.0, ridge + .80, zf_ - .36), (.30, ridge + .56, zf_ - .36), (.0, ridge + .80, zf_ + .04), .08, 4, nu=5, nv=5); M.tube("straw", [(.02, ridge + .22, zf_ - .10), (.05, eave + .5, zf_ + .02), (.06, 1.36, zf + .10)], .010, rgb("#b99a68"), 4, shadow=False)
        lamps([sconce(M, s, hw - .82, 1.10, size=.26)], 1.25, 4.4, .07); lamp(here(M, s(np.array(2 * hw - .42), np.array(.8), np.array(.28))), .50, 2.4, .14, halo=False); [lamp(here(M, w(np.array(q), np.array(.8), np.array(.28))), .42, 2.4, .14, halo=False) for q in (.80, 1.72)]
        M.heap((-hw - .06, -.06, -.45), .55, .60, 21, squash=1.7); M.heap((-hw - .04, -.06, .95), .36, .30, 22, squash=1.2); M.heap((hw + .02, -.06, .9), .36, .38, 23, squash=1.3); tools_(M, (.92, 0, zf + .16), 0); bench(M, (-.98, 0, zf + .24), 0, .62, 3)
    M.tag = ""


def house(M, x0, z0, x1, z1, y0, h=2.1, tint=GRANITE, style="stone", seed=0, g="town", ridge_="x", pitch=1.05, chim=True, dormer=True, near=False, lit=.9, tag=""):
    """急勾配青灰屋根の家: granite below or all the way up, boards above, a steep slate roof under snow. ridge_ x: the slope faces the camera."""
    r = np.random.default_rng(seed + 400); M.tag = tag; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; L, D = x1 - x0, z1 - z0; far = g != "world"; c_, b_ = (.42, .85) if far else (.25, .46); hs = h * (.52 if style == "mixed" else 1.0)
    with Put(M, (cx, y0, cz)):
        s, w = south(-L / 2, 0, D / 2), west(-L / 2, 0, -D / 2); n = max(1, int(L / 1.25)); dx = r.integers(0, n); wh, ww = .52, .42; xs = [(i + .5) * L / n for i in range(n)]; yw = max(hs * .42, h * .30) if style != "mixed" else hs + .20; HS = [Slot(q - ww / 2, q + ww / 2, yw, yw + wh) for i, q in enumerate(xs) if i != dx]; m = max(1, int(D / 1.4)); HW = [Slot((i + .5) * D / m - ww / 2, (i + .5) * D / m + ww / 2, yw, yw + wh) for i in range(m)]; dr = Slot(xs[dx] - .42, xs[dx] + .42, 0, 1.42)
        wall(M, s, 0, L, -.3, hs, tint, course=c_, brick=b_, holes=[] if far else HS * (style != "mixed") + [dr], g=g, seed=seed, spread=.13, bulge=.03); wall(M, w, 0, D, -.3, hs, tint, course=c_, brick=b_, holes=[] if far else HW * (style != "mixed"), g=g, seed=seed + 1, spread=.13, bulge=.03)
        if style == "mixed": bt = [BIRCHW * .92, OLDWOOD, OCHRE * .92, TAR * 1.2][seed % 4]; boards(M, s, 0, L, hs, h, .22 if not far else .34, [] if far else HS, bt, seed=seed, g=g, d=.05); boards(M, w, 0, D, hs, h, .22 if not far else .34, [] if far else HW, bt, seed=seed + 1, g=g, d=.05); [M.beam("wood", a, b, .12, .14, tone(TIMBER, .05), g=g) for a, b in (((-L / 2 - .04, hs, D / 2 + .05), (L / 2 + .04, hs, D / 2 + .05)), ((-L / 2 - .05, hs, -D / 2), (-L / 2 - .05, hs, D / 2)))]
        else: quoin(M, -L / 2, D / 2, -1, 1, -.1, h, h=.36, long=.5, short=.3, g=g); quoin(M, L / 2, D / 2, 1, 1, -.1, h, h=.36, long=.5, short=.3, g=g)
        dd = .05 if style == "mixed" else 0.0; [pane(M, s, q, yw, ww, wh, g=g, d=dd, glow=lit * r.uniform(.75, 1.1), shutters=(BLUE, OCHRE, None)[seed % 3]) for i, q in enumerate(xs) if i != dx]; [pane(M, w, (i + .5) * D / m, yw, ww, wh, g=g, d=dd, glow=lit * r.uniform(.6, 1.0)) for i in range(m)]; door(M, s, xs[dx], .78, 1.42, (OCHRE, BLUE, TIMBER)[seed % 3], g=g, arch=style == "stone"); M.box("trim", s(xs[dx], .03, .16), (1.0, .12, .36), tone(PALE, .04), s.m, bevel=.02, g=g)
        k = .34; sg = "shade" if not far else "shadefar"; M.solid(-L / 2 + .03, -.3, -D / 2, L / 2 - .03, h, D / 2 - .03, sg); th = .26 if not far else .30
        if ridge_ == "x": hf = D / 2 + k; dp = hf * pitch; ry_ = h + D / 2 * pitch; a, b = (-L / 2 - .30, ry_, 0), (L / 2 + .30, ry_, 0); roof(M, a, b, hf, dp, seed=seed, g=g, thick=th, sides=(False, True), lo=.55, hi=1.08); roof_body(M, a, b, hf, dp, sg); tri = [(q, h + (D / 2 - abs(q - D / 2)) * pitch) for q in (0, D / 2, D)]; boards(M, w, 0, D, h, 0, .22 if not far else .4, [], BIRCHW * .9 if style == "stone" else bt, g=g, seed=seed + 5, top=lambda q: h + (D / 2 - np.abs(np.asarray(q) - D / 2)) * pitch - .04, d=dd); pane(M, w, D / 2, h + D / 2 * pitch * .32, .36, .46, g=g, d=dd + .02, glow=lit, snow=not far); M.cast([(-L / 2, h, -D / 2), (-L / 2, h, D / 2), (-L / 2, ry_, 0)], [[0, 1, 2]], sg)
        else: hf = L / 2 + k; dp = hf * pitch; ry_ = h + L / 2 * pitch; a, b = (0, ry_, D / 2 + .30), (0, ry_, -D / 2 - .30); roof(M, a, b, hf, dp, seed=seed, g=g, thick=th, sides=(True, False), lo=.55, hi=1.08); roof_body(M, a, b, hf, dp, sg); boards(M, s, 0, L, h, 0, .22 if not far else .4, [], BIRCHW * .9 if style == "stone" else bt, g=g, seed=seed + 5, top=lambda q: h + (L / 2 - np.abs(np.asarray(q) - L / 2)) * pitch - .04, d=dd); pane(M, s, L / 2, h + L / 2 * pitch * .30, .42, .52, g=g, d=dd + .02, glow=lit, snow=not far); M.cast([(-L / 2, h, D / 2), (L / 2, h, D / 2), (0, ry_, D / 2)], [[0, 1, 2]], sg)
        if dormer and ridge_ == "x" and L > 3:                                       # a dormer looks out of the slope
            q = L * .22 * (1 if seed % 2 else -1); zf = D / 2 * .50; yd = h + (D / 2 - zf) * pitch; f = south(q - .42, yd - .15, zf + .16); boards(M, f, 0, .84, 0, .62, .17 if not far else .28, [], BIRCHW, g=g, seed=seed + 7); pane(M, f, .42, .10, .40, .44, g=g, d=.02, glow=lit, snow=False); wd = west(q - .42, yd - .15, zf - .6); boards(M, wd, 0, .76, 0, .62, .2, [], BIRCHW * .9, g=g, seed=seed + 8); M.plate("board", f, [(0, .62), (.84, .62), (.42, 1.06)], .02, tone(BIRCHW, .04), d0=-.01, g=g, shadow=False); a, b = (q, yd + .95, zf + .30), (q, yd + .95, zf - .85); roof(M, a, b, .56, .56, seed=seed + 9, g=g, thick=.18, lo=1.1, hi=1.4, ice=False); M.solid(q - .4, yd - .2, zf - .7, q + .4, yd + .5, zf + .14, sg)
        if chim: chimney(M, (L * (.30 if seed % 2 == 0 else -.28), h + D / 2 * pitch * .35, -.22) if ridge_ == "x" else (L * .20, h + .4, -D * .22), ry_ + .55, .46, seed=seed, g=g, s=1.0)
        lamp(here(M, s(np.array(xs[dx] + .62), np.array(1.45), np.array(.34))), .9, 4.2, .07); lantern(M, s(np.array(xs[dx] + .62), np.array(1.62), np.array(.34)), .26, g); M.tube("iron", [s(xs[dx] + .62, 1.60, .02), s(xs[dx] + .62, 1.66, .2), s(xs[dx] + .62, 1.62, .34)], .014, IRON, 4, g=g, shadow=False)
        [lamp(here(M, s(np.array(q), np.array(yw + .25), np.array(.32 + dd))), .34 * lit, 2.4, .16, halo=False) for i, q in enumerate(xs) if i != dx]; [lamp(here(M, w(np.array((i + .5) * D / m), np.array(yw + .25), np.array(.32 + dd))), .30 * lit, 2.4, .16, halo=False) for i in range(m)]
    M.tag = ""


def village(M):
    house(M, 19.35, 3.5, 23.5, 7.1, L1, 2.0, style="mixed", seed=5, g="world", tag="house."); house(M, 26.2, 2.0, 30.4, 5.6, 1.5, 2.3, seed=2); house(M, 25.4, -3.2, 28.6, .8, 2.0, 2.2, style="mixed", seed=4, ridge_="z"); house(M, 31.4, -2.4, 36.0, 1.6, 2.1, 2.5, seed=8, style="mixed"); house(M, 32.8, 5.4, 37.2, 9.2, 1.1, 2.2, seed=6, style="mixed"); house(M, 38.8, -.6, 42.0, 3.8, 2.0, 2.6, seed=7, ridge_="z"); house(M, 28.6, -9.6, 33.0, -6.0, 2.8, 2.3, seed=10, style="mixed"); house(M, 37.0, -9.0, 41.6, -5.2, 3.4, 2.4, seed=11, style="mixed"); house(M, 30.2, 10.6, 34.0, 13.8, .5, 1.9, seed=12, style="stone")
    chapel(M, 44.5, -12.0, 4.2)
    with Put(M, (24.4, gy(24.4, 9.1), 9.1)): lamps(hearth(M, (0, 0, 0), 0, 3), 1.7, 4.8, .16)


def chapel(M, x, z, y0, g="town"):
    """The tall wooden spire that sledge drivers steer by."""
    for fr in (south(x - 1.3, y0, z + 1.3), west(x - 1.3, y0, z - 1.3)): wall(M, fr, 0, 2.6, -.5, 5.2, course=.42, brick=.8, seed=60, g=g); boards(M, fr, .1, 2.5, 5.3, 7.4, .3, [], TAR * 1.1, g=g, seed=61); [pane(M, fr, 1.3, y, .5, 1.0, g=g, glow=1.0, snow=False) for y in (1.6, 3.6)]; pane(M, fr, 1.3, 5.8, .9, 1.1, g=g, glow=1.0, snow=False)
    quoin(M, x - 1.3, z + 1.3, -1, 1, y0, y0 + 5.2, h=.42, g=g); M.box("trim", (x, y0 + 5.3, z), (3.0, .2, 3.0), PALE, g=g); M.solid(x - 1.3, y0, z - 1.3, x + 1.3, y0 + 7.4, z + 1.3, "shadefar"); M.lathe("slate", (x, y0 + 7.4, z), [(0, 2.0), (.5, 1.55), (1.6, .95), (3.4, .55), (6.6, .05)], SLATE, 8, g=g, phase=np.pi / 8, sharp=True, shadow=False); M.cast(*cone((x, y0 + 7.4, z), [(0, 1.9), (1.6, .95), (6.6, .05)], 8), "shadefar"); M.lathe("snow", (x, y0 + 7.44, z), [(0, 2.06), (.46, 1.60), (1.2, 1.18), (1.9, .90)], SNOW, 8, g=g, phase=np.pi / 8, cap=(False, False), shadow=False); M.lathe("gold", (x, y0 + 14.0, z), [(0, .06), (.2, .22), (.4, .06), (1.2, .02)], GOLD, 7, g=g, shadow=False); house(M, x + 1.3, z - 1.9, x + 6.4, z + 1.9, y0, 3.0, seed=14, pitch=1.2, chim=False, dormer=False)


def far_town(M):
    """千湖の島の町: spires and lit windows on the island in the north, drawn with next to nothing."""
    r = np.random.default_rng(12); cx, cz = land.TOWN; g = "far"

    def gab(x, z, w, d, h, y, rx_=True, wallc=GRANITE):
        s = south(x - w / 2, y, z + d / 2); q = west(x - w / 2, y, z - d / 2); M.plate("stone", s, [(0, -1), (w, -1), (w, h), (0, h)] if rx_ else [(0, -1), (w, -1), (w, h), (w / 2, h + w * .62), (0, h)], 0, wallc * r.uniform(.8, 1.1), g=g); M.plate("stone", q, [(0, -1), (d, -1), (d, h), (d / 2, h + d * .62), (0, h)] if rx_ else [(0, -1), (d, -1), (d, h), (0, h)], 0, wallc * r.uniform(.6, .8), g=g); o = .12 * d
        if rx_: P = np.array([(x - w / 2 - o, y + h - o * .6, z + d / 2 + o), (x + w / 2 + o, y + h - o * .6, z + d / 2 + o), (x + w / 2 + o, y + h + d * .62, z), (x - w / 2 - o, y + h + d * .62, z)])
        else: P = np.array([(x - w / 2 - o, y + h - o * .6, z - d / 2 - o), (x - w / 2 - o, y + h - o * .6, z + d / 2 + o), (x, y + h + w * .62, z + d / 2 + o), (x, y + h + w * .62, z - d / 2 - o)])
        M.add("snow", P, np.repeat(unit(np.cross(P[1] - P[0], P[2] - P[0]) * np.sign(np.cross(P[1] - P[0], P[2] - P[0])[1]))[None], 4, 0), P[:, [0, 2]], [[0, 1, 2], [0, 2, 3]], SNOW * .97, 0.0, g)
        n = max(1, int(w / 2.0))
        for i in range(n):
            if r.random() < .85: M.plate("glow", s, np.array([(-.24, 0), (.24, 0), (.24, .62), (-.24, .62)]) * 1.5 + [(i + .5) * w / n, h * .42], 0, GLASS[r.integers(0, 3)], .06, mask=.85, g=g)
        if r.random() < .7: M.plate("glow", q, np.array([(-.24, 0), (.24, 0), (.24, .62), (-.24, .62)]) * 1.5 + [d / 2, h * .42], 0, GLASS[r.integers(0, 3)], .06, mask=.7, g=g)
    spots = []
    for _ in range(900):
        a, q = r.uniform(0, 6.28), 25 * r.random() ** .5; x, z = cx + np.cos(a) * q, cz + np.sin(a) * q * .85 + 1
        if all(np.hypot(x - p[0], (z - p[1]) * 1.2) > 4.9 for p in spots) and land.shore(x, z) > 2.5: spots.append((x, z))
    for x, z in sorted(spots, key=lambda p: p[1])[:64]: gab(x, z, r.uniform(3.6, 5.6), r.uniform(3.4, 4.6), r.uniform(2.6, 4.4), gy(x, z) + .6 + max(0, 14 - np.hypot(x - cx, z - cz)) * .22, r.random() < .6, [GRANITE, OLDWOOD, OCHRE, BIRCHW * .9][r.integers(0, 4)])
    for x, z, h, w in ((cx + 1, cz - 2, 17, 4.6), (cx - 9, cz + 3, 11, 3.2), (cx + 11, cz + 1, 13, 3.4), (cx + 17, cz + 8, 8, 2.8), (cx - 17, cz + 7, 8, 2.6)):
        y = gy(x, z) + 1.5; [M.plate("stone", f, [(0, -2), (w, -2), (w, h), (0, h)], 0, GRANITE * k, g=g) for f, k in ((south(x - w / 2, y, z + w / 2), 1.0), (west(x - w / 2, y, z - w / 2), .72))]; M.lathe("slate", (x, y + h, z), [(0, w * .78), (h * .10, w * .46), (h * .85, .05)], SLATE * .95, 8, g=g, phase=np.pi / 8); M.lathe("snow", (x, y + h + .1, z), [(0, w * .80), (h * .10, w * .50), (h * .34, w * .34)], SNOW, 8, g=g, phase=np.pi / 8, cap=(False, False)); [M.plate("glow", f, np.array([(-.3, 0), (.3, 0), (.3, 1.3), (0, 1.8), (-.3, 1.3)]) * w / 3.4 + [w / 2, k], 0, GLASS[1], .08, mask=1.0, g=g) for f in (south(x - w / 2, y, z + w / 2), west(x - w / 2, y, z - w / 2)) for k in (h * .45, h * .74)]


# --- furniture of the board ---------------------------------------------------------------------------------------------------------------------
def furniture(M):
    lamps(brazier(M, (10.5, L1 + land.PAVED, 9.5), 1.05, 1), 3.4, 6.2, .22); firewood(M, (6.0, L1 + .02, 7.42), 1.86, 1.08, .70, 0, 1); freight_sledge(M, (15.12, L1 + .06, 8.46), 8, 2); STANDS[(8, 5)] = (.34, .62); STANDS[(16, 5)] = (.36, .62); STANDS[(16, 7)] = (.40, .60); STANDS[(19, 10)] = (.62, .40); STANDS[(5, 11)] = (.62, .42); STANDS[(13, 11)] = (.34, .42)
    for x, z, yaw, two in ((8.80, 5.22, 180, 0), (16.78, 5.24, 180, 0), (16.76, 7.24, 180, 0), (19.26, 10.74, 0, 0), (5.26, 11.74, 0, 0), (13.76, 11.74, 180, 0)): lamps(lantern_post(M, (x, gy(x, z) - .03, z), 2.02, yaw, drift=z != 11.74), 1.55, 5.0, .075)
    for x, z in ((10.86, 7.20), (15.14, 7.20)): lamps(snow_lantern(M, (x + (.30 if x > 13 else -.30), L1 + .05, z + .12), .92, int(x)), .75, 2.6, .10)
    # poles beside the slide and along the winter road
    for i, (x, z) in enumerate(((.98, 6.02), (4.02, 6.02), (1.0, 10.0), (4.0, 10.35))): lamps(marker(M, (x, gy(x, z) - .02, z), 1.35 if i < 2 else 1.2, (.04 * (-1) ** i, .02), i < 2, i), .75, 3.0, .055)
    for i, (x, z) in enumerate(((7.0, 14.98), (10.0, 14.0), (12.0, 16.0), (16.0, 15.0), (18.6, 18.1), (22.4, 16.4), (27.5, 19.9), (33.0, 18.2), (40.0, 22.5), (48.0, 21.8))): lamps(marker(M, (x, max(gy(x, z), WATER) - .02, z), 1.72, (.05 * np.sin(i * 2.1), .04 * np.cos(i * 1.7)), True, i + 5), .95, 3.8, .055)
    torch_ = [(5.08, 6.86, L2), (17.0, 11.98, L1)]; [lamps(torch(M, (x, y - .1, z), 1.35, i), 1.6, 4.6, .12) for i, (x, z, y) in enumerate(torch_)]
    # beside the board
    fence(M, (.04, 0, 12.0), (-5.4, 0, 13.6), 1, ground=lambda p: gy(p[0], p[2])); fence(M, (19.4, 0, 12.0), (26.6, 0, 12.0), 2, .62, ground=lambda p: L1); fence(M, (4.1, 0, -.1), (-1.6, 0, -4.2), 3, ground=lambda p: gy(p[0], p[2])); fence(M, (24.2, 0, 1.6), (24.0, 0, -5.0), 4, ground=lambda p: gy(p[0], p[2]))
    boat(M, (3.0, gy(3.0, 18.4) - .04, 18.4), 24, 1); fish_rack(M, (-2.2, gy(-2.2, 16.6) - .02, 16.6), 14, 1); log_pile(M, (-2.6, gy(-2.6, 10.6) - .06, 10.6), 24, 4, 2.0, .15, 3); ice_hole(M, (13.1, WATER, 17.9), 1); ice_blocks(M, (15.6, max(gy(15.6, 17.2), WATER) - .01, 17.2), 12, 2); small_sled(M, (13.9, max(gy(13.9, 17.4), WATER), 17.4), 24, 1, "ice"); small_sled(M, (21.7, gy(21.7, 8.3) - .01, 8.0), -30, 4, "wood"); block(M, (23.6, gy(23.6, 7.7) - .02, 7.75), 2); supplies(M, (25.9, gy(25.9, 9.0) - .02, 8.6), 10, 4); firewood(M, (21.8, L1 + .1, 7.66), 1.5, .85, .55, 0, 6)


# --- trees -----------------------------------------------------------------------------------------------------------------------------------------
SPRUCES = [(.45, .42, 5.2), (.55, 1.62, 4.3), (.42, 2.70, 4.8), (.50, 3.62, 3.6), (.40, 4.62, 3.0), (.46, 5.55, 2.3), (.34, 6.50, 1.9), (.52, 7.62, 1.55), (.36, 8.5, 1.35), (.46, 9.42, 1.15), (19.6, .45, 4.6), (20.7, 1.35, 5.4), (21.5, .30, 6.2), (19.55, 2.0, 3.2), (21.3, 2.3, 4.4), (21.55, 9.45, 1.5), (21.42, 10.5, 1.25),
           (-1.0, 1.0, 6.4), (-1.3, 3.3, 5.2), (-2.6, 5.0, 4.6), (-1.5, 7.0, 3.0), (-3.6, 2.0, 7.0), (-4.4, 4.2, 5.4), (-3.4, 7.6, 3.8), (-5.4, 6.6, 4.8), (-1.2, 9.0, 1.9), (-4.8, 9.4, 3.0), (-6.6, 9.0, 4.2), (-.6, -1.0, 7.2), (-3.0, -.6, 7.8), (-5.8, .4, 7.2), (1.4, -1.6, 6.6), (3.2, -2.2, 5.6), (.4, -3.2, 7.6), (5.0, -3.2, 6.6), (7.2, -2.6, 5.8), (8.8, -3.8, 6.8), (11.0, -3.0, 6.2), (12.8, -4.2, 7.4), (14.6, -3.0, 6.0), (16.2, -4.4, 6.8), (20.4, -2.2, 6.4), (22.6, -1.6, 5.4), (21.8, -4.2, 7.2), (24.2, 13.4, 2.0), (26.6, 14.2, 2.8), (27.9, 12.9, 2.3),
           (-9.4, 17.6, 2.6), (-8.2, 20.4, 3.0), (-5.6, 21.6, 2.2), (-10.6, 13.2, 3.4), (-3.4, 24.6, 2.4), (-9.8, 5.0, 5.8), (-8.0, 2.4, 7.0), (-7.4, 11.6, 2.4), (29.6, 15.6, 3.0), (31.6, 16.6, 2.4)]
BIRCHES = [(-3.2, 14.9, 4.2), (-4.4, 15.8, 4.8), (.2, 19.6, 3.8), (-1.0, 20.6, 4.4), (25.0, 11.0, 4.6), (26.0, 10.4, 5.2), (24.4, -2.6, 5.4), (9.9, -1.4, 5.0), (16.7, -1.6, 4.8), (-7.0, 15.4, 5.2), (22.9, 2.6, 3.4), (35.2, 11.4, 5.4), (36.6, 12.4, 4.8)]


def woods(M):
    r = np.random.default_rng(21)
    for i, (x, z, h) in enumerate(SPRUCES): spruce(M, (x, gy(x, z) - .05, z), h, i, .9 + .25 * (i % 3), .21 + .012 * (i % 5) + (.05 if h < 2.4 else 0), near=-3.2 < x < 26 and -3.5 < z < 20); (M.heap((x, gy(x, z) - .05, z), .30 + h * .05, .14 + h * .025, i) if h > 2 else None)
    for i, (x, z, h) in enumerate(BIRCHES): birch(M, (x, gy(x, z) - .05, z), h, i + 20, (r.uniform(-.5, .6), r.uniform(-.3, .3)))
    for i, (x, z, s) in enumerate(((4.6, 7.62, .56), (4.58, 9.62, .58), (-.8, 11.2, .7), (18.0, 13.0, .0), (27.0, 9.2, .8), (28.0, 7.6, .7), (24.9, 7.0, .55), (-3.4, 18.3, .8), (5.0, 21.0, .7), (10.0, -.9, .6), (3.6, -.7, .7), (22.6, 12.7, .6))): bush(M, (x, gy(x, z) + (.05 if x != 4.5 else 0), z), s, i) if s else None
    X, Z = r.uniform(-9, 29, 900), r.uniform(-5, 23, 900); sy = np.array([sym(int(np.floor(x)), int(np.floor(z))) for x, z in zip(X, Z)]); s = land.shore(X, Z); on = np.isin(sy, list(" .,:")) & ~((X > 5) & (X < 27) & (Z > 7) & (Z < 12)) & (land.way(X, Z) < .15) & ((s > -.2) & (s < 1.6) | (r.random(900) < .24)) & (s > -.4)
    X, Z, s, sy = X[on], Z[on], s[on], sy[on]; edge = sy != " "; X = np.where(edge, np.floor(X) + r.choice([.08, .92], len(X)), X); Z = np.where(edge, np.floor(Z) + r.choice([.10, .92], len(Z)), Z); Y = land.surface(X, Z)
    for x, y, z, s_, e in zip(X, Y, Z, s, edge):                                          # dry grass that looks out of the drifts, reeds at the shore
        if s_ < .7 and r.random() < .8 and not e: blades(M, (x, y - .05, z), r.uniform(.42, .72), "reed", WHITE_ * 1.02, n=2, aspect=1.7)
        else: blades(M, (x, y - .05, z), r.uniform(.26, .50), r.choice(["grass", "straw"]), WHITE_ * r.uniform(.85, 1.05), n=1)
    for i, (x, z, s) in enumerate(((10.6, 13.1, .42), (9.9, 13.6, .30), (4.2, 15.2, .0), (-1.2, 12.4, .5), (6.2, 18.0, .7), (6.9, 17.5, .42), (20.8, 13.0, .6), (21.8, 12.9, .42), (25.4, 13.0, .8), (-4.6, 19.2, .9), (11.7, 12.3, .34), (4.62, 8.62, .46), (4.5, 10.4, .0), (9.2, -1.2, .7), (18.0, -2.4, .0), (16.95, 12.9, .5), (19.2, 13.0, .55), (-7.6, 6.6, 1.0), (3.2, -4.0, .9))):
        if not s: continue
        y = max(gy(x, z), WATER); M.rock((x, y + s * .16, z), (s * r.uniform(1.0, 1.4), s * r.uniform(.8, 1.05), s * r.uniform(.9, 1.2)), tone((GRANITE, DARKSTONE)[i % 2], .08), sub=3 if s > .6 else 2, cuts=8); M.heap((x + .02, y + s * .40, z - .02), s * .50, s * .32, i, squash=.9, n=6, seg=13)
    # the middle distance: whole trees with fewer boughs, then cards
    pts = []; X, Z = r.uniform(-46, 74, 6000), r.uniform(-52, 44, 6000); s = land.shore(X, Z); on = (s > 1.2) & ~((X > -11) & (X < 30) & (Z > -5) & (Z < 25)) & ~((X > 23.5) & (X < 45) & (Z > -11) & (Z < 15) & ~((Z > 9.8) & (X > 36))) & (land.near(land.FAR_ROAD, X, Z) > 3) & ~((X > 17) & (X < 19.4) & (Z < 0)) & ~((X > 26) & (Z > -30) & (r.random(6000) < .55)); X, Z = X[on], Z[on]; keep = []
    for i in range(len(X)):
        if len(keep) < 640 and (not keep or ((X[keep] - X[i]) ** 2 + (Z[keep] - Z[i]) ** 2).min() > 3.3): keep.append(i)
    X, Z = X[keep], Z[keep]; Y = land.wild(X, Z)
    for i, (x, y, z) in enumerate(zip(X, Y, Z)):
        d = np.hypot(x - 13, z - 6); h = r.uniform(3.6, 8.2) * (1.0 if z < 5 else .72)
        if d < 25 and i % 3: spruce(M, (x, y - .1, z), h, i + 200, 1.0, .20 + .03 * r.random(), near=False, body=d < 24)
        elif r.random() < .12 and d < 60: birch(M, (x, y - .1, z), h * .8, i + 300, (r.uniform(-.5, .5), 0), near=False)
        else: pts.append((x, y - .15, z, h * 1.05))
    P = np.array(pts); forest(M, P[:, :3], P[:, 3], 1)
    x, z = r.uniform(-230, 330, 60000), r.uniform(-520, 60, 60000); s = land.shore(x, z); d = np.hypot(x - 13, z - 6); near_ = (x > -46) & (x < 74) & (z > -52) & (z < 44); thick = fbm(flat(x, z, .035), 3, 88); keep = ~near_ & (s > 1.5) & (thick > .44 - .10 * (z < -60)) & (np.hypot(x - land.TOWN[0], (z - land.TOWN[1]) * 1.1) > 30) & (r.random(60000) < np.clip(70 / d, .16, 1.0)); x, z, d = x[keep][:5200], z[keep][:5200], d[keep][:5200]; y = np.maximum(land.wild(x, z), 0); forest(M, np.stack([x, y - .3, z], 1), r.uniform(6, 10.5, len(x)) * (1 + np.clip(d - 120, 0, 300) / 420), 2, stretch=3.0, small=True)


def living(M):
    """Cards on which shaders/flame and shaders/smoke draw fire and smoke. COLOR = number of the piece, size, 0."""
    for i, (p, s) in enumerate(FLAMES): w, h = .62 * s, 1.0 * s; q = np.array([p - RIGHT * w / 2 - UP * .10 * s, p + RIGHT * w / 2 - UP * .10 * s, p + RIGHT * w / 2 + UP * h, p - RIGHT * w / 2 + UP * h]) + BACK * .05 * s; M.add("bark", q, np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, min(s / 2, 1), 0], 1.0, "flame", raw=True)
    for i, (p, s) in enumerate(SMOKES):
        n = 9; t = np.linspace(0, 1, n); h = 4.4 * s; w = (.17 + .92 * t ** .8) * s; c = p + np.outer(t * h, UP) + np.outer(t ** 1.7 * 1.9 * s, RIGHT) ; q = np.concatenate([c - RIGHT * w[:, None], c + RIGHT * w[:, None]]); k = np.arange(n - 1); M.add("bark", q, np.repeat(BACK[None], 2 * n, 0), np.concatenate([np.stack([0 * t, t], 1), np.stack([0 * t + 1, t], 1)]), np.concatenate([np.stack([k, k + n, k + n + 1], 1), np.stack([k, k + n + 1, k + 1], 1)]), [(i * .37) % 1, min(s / 2, 1), 0], 1.0, "smoke", raw=True)


def build(only=None):
    [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES)]; M = Kit()
    for f in (ground, terraces, bridge, jetty, store, hut, village, furniture, woods, far_town, living):
        if only is None or f.__name__ in only: f(M)
    return M


if __name__ == "__main__":
    import time
    t = time.time(); M = build(); n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1])); print({k: sum(len(f) for _, f in v) for k, v in BODIES.items()}, len(FLAMES), len(SMOKES), len(LAMPS), len(FIRES)); print("nan in", [k for k, v in M.parts.items() if any(np.isnan(a).any() for p in v for a in p[:5])])
