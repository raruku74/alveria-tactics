"""瑠璃門のオアシス: the whole stage in world metres. x east, z south, y up; one tile = 1 m, one step = elevation_step_m.
Only the sides the fixed camera can see are worked out (it looks north-north-east): south, west and top. Everything on the board stands on
tiles nobody can enter, on the borders between tiles, or above the heads."""
import numpy as np
from goods import *
from palms import *
from board import *
import land
from land import bed, foot, seat, pool

L1, L2 = 1 * E, 2 * E
CITY = (37, -90)                                                              # middle of the far city
FIRES, LAMPS, BOXES, CUTS, STANDS, JETS = [], [], [], {}, {}, []
# FIRES  position, energy, reach, size: baked into the warm channel       LAMPS  position, strength, size, which cut takes it away
# BOXES  tall things a figure can stand behind: cut name or "", x0 y0 z0 x1 y1 z1      CUTS  name -> height of the cut, outline of the walls there
# STANDS tile -> where the feet go inside it, when something shares the tile      JETS  falling and springing water


def lamp(p, e=1.0, reach=4.2, size=.07, halo=True, cut=""):
    FIRES.append((np.asarray(p, float), e, reach, size))
    if halo: LAMPS.append((np.asarray(p, float), e, size, cut))


def tall(x0, y0, z0, x1, y1, z1, cut=""): BOXES.append((cut, x0, y0, z0, x1, y1, z1))
def rect(x0, z0, x1, z1): return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
def disc(x, z, r, n=20): a = np.arange(n) * 2 * np.pi / n; return [(x + r * np.cos(q), z + r * np.sin(q)) for q in a]


# --- the sand ---------------------------------------------------------------------------------------------------------------------------------
SAND, DEEPSAND, BEDSAND = rgb("#dfba80"), rgb("#cf9f62"), rgb("#b9a878")


def sand_tint(X, Y, Z):
    P = flat(X, Z); n1, n2 = fbm(P * .10, 3, 31), fbm(P * .55, 3, 32); t = SAND * (1 - n1[..., None]) + DEEPSAND * n1[..., None]; t = t * (.90 + .20 * n2)[..., None]; d = np.clip((WATER - .02 - Y) / .9, 0, 1)[..., None] * (pool(X, Z) < .1)[..., None]; return np.clip(t * (1 - d) + BEDSAND * (.80 + .35 * n2[..., None]) * d, 0, 1)


def ground_sheet(M, xs, zs, drop, g, skip=None, under=None):
    X, Z = np.meshgrid(xs, zs); Y = bed(X, Z) - (drop if under is None else drop * under(X, Z)); e = min(.25, (xs[1] - xs[0]) / 2); N = land.normal(X, Z, e); c = len(xs); a = np.arange((len(zs) - 1) * c).reshape(len(zs) - 1, c)[:, :-1].ravel(); mx, mz = (X[:-1, :-1] + X[1:, 1:]).ravel() / 2, (Z[:-1, :-1] + Z[1:, 1:]).ravel() / 2
    if skip is not None: a = a[~skip(mx, mz)]
    f = np.concatenate([np.stack([a, a + 1, a + c + 1], 1), np.stack([a, a + c + 1, a + c], 1)]); used, inv = np.unique(f, return_inverse=True); t = sand_tint(X, Y, Z).reshape(-1, 3)[used]; M.add(0, np.stack([X, Y, Z], -1).reshape(-1, 3)[used], N.reshape(-1, 3)[used], np.stack([X, Z], -1).reshape(-1, 2)[used] * 0, inv.reshape(-1, 3), t, 0.0, g, raw=True)


def ground(M):
    masonry = lambda x, z: (x > 4) & (z > 6) & (z < 11) & (x < 22) | (x > 9) & (z > 0) & (z < 6) & (x < 22) | (x > 12) & (x < 16) & (z > 11) & (z < 12) | (x > 3) & (x < 4) & (z > 8) & (z < 10) | (x > 8) & (x < 9) & (z > 1) & (z < 2)
    ground_sheet(M, np.arange(-6, 26.01, .2), np.arange(-4.4, 21.21, .2), 0, "sand", masonry); inner = lambda x, z: (x > -5.1) & (x < 25.1) & (z > -3.5) & (z < 20.3)
    ground_sheet(M, np.arange(-34, 60.1, .8), np.arange(-46, 46.1, .8), .05, "sand", inner, lambda x, z: (x > -5.9) & (x < 25.9) & (z > -4.3) & (z < 21.1)); ground_sheet(M, np.arange(-130, 190, 2.4), np.arange(-190, 60, 2.4), .06, "sandfar", lambda x, z: (x > -32) & (x < 58) & (z > -44) & (z < 44)); ground_sheet(M, np.arange(-420, 760, 12.0), np.arange(-760, 80, 12.0), .4, "sandfar", lambda x, z: (x > -124) & (x < 184) & (z > -184))


# --- masonry -----------------------------------------------------------------------------------------------------------------------------------
def muqarnas(M, fr, A, y0, d0, d1, rows=3, g="world"):
    """Tiers of small glazed cells that carry an arch forwards, like a honeycomb of light and shade."""
    h = (A.apex - .10 - y0) / rows; cols = [TEAL, INDIGO * 1.15, CREAM, rgb("#3f6fd0"), TEAL * 1.1]
    for k in range(rows):
        ya, yb = y0 + k * h, y0 + (k + 1) * h; hw = float(A.half(ya + h * .35)) - .02; n = max(1, int(round(2 * hw / .30))); n = n if (n + k) % 2 else max(1, n - 1); w = 2 * hw / n; da, db = d0 + (d1 - d0) * k / rows, d0 + (d1 - d0) * (k + 1) / rows
        for i in range(n):
            s = A.c - hw + (i + .5) * w; u, v = np.meshgrid(np.linspace(-1, 1, 5), np.linspace(0, 1, 5)); wide = np.where(v < .5, 1.0, np.sqrt(np.clip(1 - ((v - .5) / .5) ** 2 * .96, 0, 1))); S = s + u * w / 2 * wide; Y = ya + v * h * 1.02; D = da + (db - da) * v ** 1.6 - .055 * (1 - (u * wide) ** 2) * (1 - v); P = fr(S, Y, D); M.sheet("clay", P, tone(cols[(i * 2 + k * 3) % 5], .05), .9, g, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out < 0, shadow=False)
            e = fr(np.array([s - w / 2, s - w / 2 * .62, s]), np.array([ya + h * .5, ya + h * .84, yb]), np.array([(da + db) / 2, db, db]) + .012); M.tube("gold", e, .011, GOLD, 4, g=g); e = fr(np.array([s + w / 2, s + w / 2 * .62, s]), np.array([ya + h * .5, ya + h * .84, yb]), np.array([(da + db) / 2, db, db]) + .012); M.tube("gold", e, .011, GOLD, 4, g=g)


def turret(M, x, z, y0, r=.92, h=6.9, tag="", banner_=True, seed=0, lit=.5, windows=True):
    """A round tower of the gate: blocks, a belt of stars, glazed bricks, a balcony, an open lantern and a ribbed dome."""
    c = np.array([x, y0, z], float); D = Drum(c, r, .010); C_ = 2 * np.pi * r; s0, s1 = -C_ / 2, C_ / 2; wall(M, D, s0, s1, 0, .48, ROSE * .94, course=.24, brick=.46, seed=seed, bulge=.03); ledge(M, D, s0, s1, .48, .055, .09, TRIM, .42, back=.06, shadow=False); wall(M, D, s0, s1, .57, h - 2.55, course=.27, brick=.44, seed=seed + 1)
    ledge(M, D, s0, s1, h - 2.55, .06, .08, TRIM, .42, back=.06, shadow=False); strip(M, CHAIN, D, s0, s1, h - 2.46, d=.03); ledge(M, D, s0, s1, h - 2.20, .06, .08, TRIM, .42, back=.06, shadow=False); tiles(M, BANDS, D, s0, s1, h - 2.12, h - .30, .0, (0, 1.06))
    M.lathe("trim", c, [(h - .32, r - .10), (h - .26, r + .02), (h - .18, r + .04), (h - .12, r + .16), (h, r + .28), (h + .10, r + .30), (h + .10, r - .3)], TRIM, 26, sharp=False, cap=(False, True)); R2 = r + .22
    for k in range(16): a = k * np.pi / 8; d = np.array([np.sin(a), 0, np.cos(a)]); M.box("trim", c + d * (r + .11) + UP * (h - .16), (.10, .24, .20), tone(TRIM, .05), ry(np.degrees(a)), bevel=.02, shadow=False); M.lathe("trim", c + d * R2 + UP * (h + .10), [(0, .035), (.10, .05), (.20, .028), (.30, .042)], TRIM, 6)
    M.lathe("trim", c, [(h + .40, R2 - .05), (h + .40, R2 + .05), (h + .46, R2 + .05), (h + .46, R2 - .05)], TRIM, 26, cap=(False, False), sharp=True)
    for k in range(8): a = (k + .5) * np.pi / 4; d = np.array([np.sin(a), 0, np.cos(a)]); column(M, c + d * r * .66 + UP * (h + .10), 1.05, .055, seg=8, cap=False)
    M.lathe("trim", c, [(h + 1.10, r * .60), (h + 1.10, r * .82), (h + 1.24, r * .86), (h + 1.32, r * .98), (h + 1.40, r * .98), (h + 1.40, r * .7)], TRIM, 24, cap=(True, True)); lathe_tiles(M, BANDS, c, [(h + 1.40, r * .80), (h + 1.64, r * .80)], 24, repeat=6, v0=.50); dome(M, c + UP * (h + 1.62), r * .84, 1.42, ribs=8, seg=32, n=13); lamp(lantern(M, c + UP * (h + 1.06), .34, chain=.12), .9, 4.0, .08, cut=tag)
    if windows:
        for a, y in ((-.62, 1.95), (.18, 3.35), (-1.25, 3.5)): window(M, D, a * r, y, .24, .62, glow=lit)
        for a in (-.5, .55): window(M, D, a * r, h - 1.62, .22, .66, glow=lit)
    M.cast(*lathe_body(c, [(0, r + .02), (h - .2, r - .04), (h, r + .28), (h + .42, r + .24)], 14)); M.solid(x - r * .6, y0 + h + 1.05, z - r * .6, x + r * .6, y0 + h + 1.65, z + r * .6)
    if banner_: banner(M, tangent(D, -.16 * r), 0.0, h - 2.75, .58, 2.2, MADDER, .10)


def lathe_body(c, prof, n=12):
    prof = np.asarray(prof, float); a = np.arange(n) * 2 * np.pi / n; V = np.concatenate([np.stack([r * np.sin(a), 0 * a + y, r * np.cos(a)], 1) for y, r in prof] + [[[0, prof[-1, 0], 0]]]) + np.asarray(c, float); F = []
    for i in range(len(prof) - 1):
        for j in range(n): k = (j + 1) % n; F += [[i * n + j, i * n + k, i * n + n + k], [i * n + j, i * n + n + k, i * n + n + j]]
    m = (len(prof) - 1) * n; return V, F + [[m + j, m + (j + 1) % n, len(V) - 1] for j in range(n)]


def gate(M):
    """瑠璃門: a tall frame of glazed tiles round a vaulted recess, the passage in its back wall, a tower on either side."""
    M.tag = "gate."; f = south(14, L2, 3.0); A, P = Arch(0, 1.42, 3.05, 5.40), Arch(0, .95, 1.95, 3.05); h0, top = .46, 6.62; bk = -.46
    # the frame
    for s in (-1, 1): a, b = (-2.0, -1.42) if s < 0 else (1.42, 2.0); wall(M, f, a + (.13 if s < 0 else .075), b - (.075 if s < 0 else .13), 0, h0, ROSE * .94, course=.23, brick=.20, seed=s, bulge=.03); M.box("stone", f((a + b) / 2, h0 / 2, -.07), (.58, h0, .08), MORTAR * .6, f.m, bevel=0, shadow=False); ledge(M, f, a, b, h0, .06, .09, TRIM, .6, shadow=False); u = -1.985 if s < 0 else 1.485; tiles(M, BANDS, f, u, u + .5, h0 + .10, 5.76, .02, (0, 0.0), True); M.box("trim", f(s * 1.455, 3.0, .02), (.05, 5.0, .06), TRIM, f.m, bevel=.012, shadow=False); M.box("trim", f(s * 2.0, 3.2, .02), (.05, 5.4, .08), TRIM, f.m, bevel=.014, shadow=False)
    spandrel(M, f, A, -1.44, 1.44, 3.05, 5.74, .006, FIELD, WHITE, "glaze", (.06, .05), True, n=10, seg=2); L = A.line(16, .02); M.tube("clay", np.stack([f(x, y, .03) for x, y in L]), .040, TEAL * 1.05, 7, .9); L = A.line(16, .085); M.tube("gold", np.stack([f(x, y, .02) for x, y in L]), .018, GOLD, 5)
    ledge(M, f, -2.0, 2.0, 5.76, .07, .06, TRIM, .8, shadow=False); strip(M, VINE, f, -1.98, 1.98, 5.83, d=.02); ledge(M, f, -2.0, 2.0, 6.34, .08, .06, TRIM, .8, shadow=False); strip(M, CHEVRON, f, -2.0, 2.0, 6.41, d=.02); ledge(M, f, -2.06, 2.06, 6.54, .20, .14, TRIM, .7, shadow=False); wall(M, f, -2.04, 2.04, 6.68, 7.02, HONEY, course=.17, brick=.5, seed=9); merlons(M, f, -2.0, 2.0, 7.02, .50, .66, .16, .26, -.02, inlay=True); M.box("pave", (14, L2 + 6.66, 2.4), (4.0, .08, 1.0), PAVE * .95, drop="D", shadow=False)
    # the recess
    b = south(14, L2, 3.0 + bk); soffit(M, f, A, 0.0, bk, HONEY); wall(M, b, -1.42, 1.42, 0, 3.30, HONEY, holes=[P], course=.275, brick=.42, seed=4); ring(M, b, P, .24, -.02, .06, .27, TRIM, alt=rgb("#dfa07a")); strip(M, CHEVRON, b, -1.42, 1.42, 3.33, d=.012); tiles(M, LATTICE, b, -1.40, 1.40, 3.47, 4.02, .008, (.10, .22)); ledge(M, b, -1.40, 1.40, 4.02, .05, .06, TRIM, .5, shadow=False); muqarnas(M, f, A, 4.08, bk + .02, -.02); soffit(M, f, P, bk, -1.0, STONE * .95)
    for s in (-1, 1): niche(M, b, Arch(s * 1.20, .11, 1.35, 1.72, .85), .06, 0, FIELD, ringw=.05); lamp(sconce(M, b, s * 1.20, 2.30), 1.25, 5.2, .07, cut="gate")
    for s in (-1, 1):                                                       # open leaves of the gate, folded against the way outside
        for k in range(4): M.box("paint", (14 + s * .99, L2 + 1.35, 1.88 - .22 * k), (.05, 2.6, .21), tone(TEAL, .06), bevel=.008)
    M.solid(12, L2, 2.0, 13.02, L2 + 3.05, 2.98); M.solid(14.98, L2, 2.0, 16, L2 + 3.05, 2.98); M.solid(12, L2 + 3.0, 2.0, 16, L2 + 7.05, 2.52); M.solid(12, L2 + 3.05, 2.5, 12.75, L2 + 7.05, 2.98); M.solid(15.25, L2 + 3.05, 2.5, 16, L2 + 7.05, 2.98); M.solid(12.7, L2 + 5.0, 2.5, 15.3, L2 + 7.05, 2.98)
    for s in (-1, 1): M.cast(np.array([(14 + s * .95, L2 + 1.95, z) for z in (2.0, 2.55)] + [(14 + s * .95, L2 + 3.05, z) for z in (2.0, 2.55)] + [(14 + s * .1, L2 + 3.05, z) for z in (2.0, 2.55)]), [[0, 1, 5], [0, 5, 4], [0, 4, 2], [1, 3, 5]])
    for x, s in ((11.35, -1), (16.65, 1)): turret(M, x, 2.5, L2, tag="gate", seed=20 + s)
    M.tag = ""; tall(12, L2, 2, 13.02, L2 + 7.6, 3, "gate"); tall(14.98, L2, 2, 16, L2 + 7.6, 3, "gate"); tall(13, L2 + 2.4, 2, 15, L2 + 7.6, 3, "gate"); tall(10.45, L2, 1.6, 12.25, L2 + 9, 3.4, "gate"); tall(15.75, L2, 1.6, 17.55, L2 + 9, 3.4, "gate")
    r = .92; CUTS["gate"] = dict(y=L2 + .44, floor=L2, polys=[rect(12.0, 2.0, 13.05, 2.54), rect(14.95, 2.0, 16.0, 2.54), rect(12.0, 2.54, 12.58, 3.0), rect(15.42, 2.54, 16.0, 3.0), disc(11.35, 2.5, r), disc(16.65, 2.5, r)], box=[10.3, 1.4, 17.7, 3.6])


def curtain(M, x0, x1, name, end="", bays=1, seed=0, y=L2, h=3.15, open_=True):
    """A stretch of the town wall with blind arches between flat buttresses."""
    M.tag = name + "."; f = south(x0, y, 2.96); L = x1 - x0; w = L / bays; holes = [Arch((k + .5) * w, min(.42, w * .27), 1.45, 2.05, .62) for k in range(bays)]; wall(M, f, 0, L, 0, .46, ROSE * .94, course=.23, brick=.55, seed=seed, bulge=.03); ledge(M, f, 0, L, .46, .055, .09, TRIM, .8, shadow=False); wall(M, f, 0, L, .55, h - .42, holes=holes, seed=seed + 1); [niche(M, f, A, .14, 0, (FIELD, LATTICE)[k % 2], ringw=.14) for k, A in enumerate(holes)]
    for k in range(bays + 1): s = np.clip(k * w, .16, L - .16); g = south(x0 + s - .16, y, 3.06); wall(M, g, 0, .32, .55, h - .42, TRIM * .97, course=.30, brick=.6, seed=seed + k, spread=.05); [M.box("trim", g(.16 + q * .155, (.55 + h - .42) / 2, -.05), (.012, h - .97, .10), TRIM * .9, bevel=.0, shadow=False) for q in (-1, 1)]
    ledge(M, f, 0, L, h - .42, .12, .10, TRIM, .8, shadow=False); strip(M, CHEVRON, f, 0, L, h - .31, d=.02); ledge(M, f, 0, L, h - .17, .16, .11, TRIM, .8, shadow=False); wall(M, f, 0, L, h - .06, h + .18, HONEY, course=.12 * 2, brick=.5, seed=seed + 2); merlons(M, f, .05, L - .05, h + .18, .46, .56, .15, .24, .0, inlay=True); M.box("pave", ((x0 + x1) / 2, y + h - .04, 2.35), (L, .08, .78), PAVE * .95, drop="D", shadow=False)
    if "w" in end: e = west(x0, y, 2.0); wall(M, e, 0, .96, 0, h + .18, seed=seed + 7); quoin(M, x0, 2.96, -1, 1, .0 + y, y + h + .1); merlons(M, e, .02, .94, h + .18, .40, .56, .1, .24, .0)
    M.solid(x0, y, 2.0, x1, y + h + .18, 2.94); M.tag = ""; tall(x0, y, 2.0, x1, y + h + .7, 3.0, name if open_ else ""); CUTS[name] = dict(y=y + .44, floor=y, polys=[rect(x0, 2.0, x1, 2.96)], box=[x0 - .2, 1.6, x1 + .2, 3.4])


def terraces(M):
    """The two steps of the hill as walls, with tiles where the light falls on them."""
    def low(f, a, b, y0, y1, seed=0, arcade=False, tile=True, holes=(), course=None):
        if y0 == 0: wall(M, f, a, b, -.72, 0, ROSE * .92, course=.24, brick=.7, seed=seed + 60, bulge=.03)
        h = y1 - y0; hs = [Arch(a + (k + .5) * (b - a) / max(1, int(round((b - a) / 1.0))), .25, .42, .64, .10) for k in range(1 if seed == 5 else 0, max(1, int(round((b - a) / 1.0))))] if arcade else []; t = .125 if tile else 0.0; wall(M, f, a, b, 0, h - .10 - t, seed=seed, course=course or .29, brick=.60, holes=hs + list(holes), spread=.10)
        for A in hs: niche(M, f, A, .10, 0, FIELD, ringw=.06, base=HONEY); M.box("trim", f(A.c, .052, -.035), (.62, .104, .17), tone(TRIM * .94, .03), f.m, bevel=.014, shadow=False); spandrel(M, f, A, A.c - .36, A.c + .36, A.y0, h - .10 - t, .002, "stone", STONE * .93, "world")
        if tile: strip(M, CHEVRON, f, a, b, h - .10 - t, d=.012)
        ledge(M, f, a, b, h - .10, .075, .13, TRIM, .72, back=.24, g="world")
    low(south(9, L1, 6.0), 0, 3.0, L1, L2, 1); low(south(16, L1, 6.0), 0, 10.4, L1, L2, 2); low(west(9, L1, 0), -1.5, 1.0, L1, L2, 3, tile=False); low(west(9, L1, 0), 2.0, 6.0, L1, L2, 4, tile=False); quoin(M, 9, 6, -1, 1, L1, L2 - .1)
    low(south(4, 0, 11.0), 0, 8.0, 0, L1, 5, arcade=True, holes=[Slot(3.80, 4.20, .30, 1.2)]); low(south(16, 0, 11.0), 0, 10.4, 0, L1, 6, arcade=True); low(west(4, 0, 0), 6.0, 8.0, 0, L1, 7); low(west(4, 0, 0), 10.0, 11.0, 0, L1, 8); quoin(M, 4, 11, -1, 1, -.9, L1 - .1); M.box("stone", (4.16, .1, 10.84), (.28, 1.5, .28), STONE * .8, bevel=0, g="flat", shadow=False); quoin(M, 4, 6, -1, -1, 0, L1 - .1)
    M.solid(9, L1 - .1, 2.9, 12, L2, 5.98); M.solid(16, L1 - .1, 2.9, 26, L2, 5.98); M.solid(9.02, L1 - .1, -1.4, 26, L2, 3.0); M.solid(4.02, -.3, 6, 26, L1 - .02, 10.98)
    stairs(M, 12, 16, 5, 6, L1, L2); stairs(M, 12, 16, 11, 12, 0, L1); stairs(M, 3, 4, 8, 10, 0, L1, along="x"); stairs(M, 8, 9, 1, 2, L1, L2, along="x"); M.solid(12, 0, 11, 16, .42, 11.6)
    for x in (11.90, 16.10): M.box("trim", (x, (L1 - .13 - .7) / 2, 11.40), (.20, L1 - .13 + .7, .80), tone(TRIM * .95, .03), bevel=.02)              # low walls beside the flight to the pool
    M.box("trim", (16.03, (L1 + L2) / 2 - .06, 5.50), (.06, L2 - L1 - .12, .99), tone(TRIM * .95, .03), bevel=.01, shadow=False); M.box("trim", (14, -.36, 11.94), (4.0, .72, .10), TRIM * .92, bevel=.01, shadow=False)
    for x, z, y in ((3, 9, 0), (8, 1.5, L1)): M.box("trim", (x + .10, y - .32, z), (.16, .64, 2.0 if y == 0 else 1.0), TRIM * .92, bevel=.01, shadow=False)
    for p, q in (((12, L1 - .11, 6.02), (16, L2 - .11, 5.02)), ((12, -.11, 12.02), (16, L1 - .11, 11.02))):                                                 # mortar below the treads
        M.add("stone", np.array([[p[0], p[1], p[2]], [q[0], p[1], p[2]], [q[0], q[1], q[2]], [p[0], q[1], q[2]]]), np.repeat(unit(np.array([[0, 1.0, 1.0]])), 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], MORTAR * .7, 0.0, "flat", shadow=False)
    for x, z, lo in ((3, 10, 0), (8, 2, L1)):                                # their cheeks
        st = [q for i in range(5) for q in ((.2 * i + .012, lo + .2 * i), (.2 * i + .012, lo + .2 * (i + 1) - .09))]; M.plate("stone", south(x, 0, z), np.array([(1.0, lo - .6)] + [(1.0, lo + .91)] + st[::-1] + [(.012, lo - .6)]), .0, STONE * .97, -.012, shadow=False)
    for i, y in enumerate((-.20, -.40, -.60)): M.box("trim", (14, y - .06, 12.10 + .24 * i), (4.0, .12, .30), TRIM * .92, bevel=.02, g="flat", drop="D")
    for x, z, y0, y1 in ((11.86, 6.02, L1, L2 + .02), (16.14, 6.02, L1, L2 + .02), (11.86, 11.98, -.7, L1 - .1), (16.14, 11.98, -.7, L1 - .1)):                      # pedestals at the feet of the flights
        d = .42 if y0 > 0 else .46; zz = z - .0; M.box("trim", (x, (y0 + y1) / 2 - .06, zz), (d, y1 - y0 - .12, d), tone(TRIM * .97, .03), bevel=.025); M.box("trim", (x, y1 - .02, zz), (d + .12, .12, d + .12), TRIM, bevel=.025); f = south(x - d / 2 + .06, y1 - .5, zz + d / 2); tiles(M, FIELD, f, 0, d - .12, 0, d - .12, .006, (.0 + .10, .10)); f = west(x - d / 2, y1 - .5, zz - d / 2 + .06); tiles(M, FIELD, f, 0, d - .12, 0, d - .12, .006, (.10, .10))
    [jar(M, (x, L2 + .06, 6.02), .74, VASE, rgb("#c08a5a"), glaze=INDIGO, handles=True) for x in (11.86, 16.14)]; [bush(M, (x, L2 + .62, 6.02), .52, seed=int(x), n=14) for x in (11.86, 16.14)]
    for x in (11.86, 16.14): [lamp(p, 1.1, 4.6, .07) for p in lamp_post(M, (x, L1 - .04, 11.98), 1.75, arms=2, yaw=np.pi / 2)]


def floors(M):
    """Paving of both terraces, the star, a small channel from the fountain to the pool."""
    ch = lambda x, z: z == 10 and x in (7, 8); paving(M, 4, 22, 6, 11, L1 + .02, skip=lambda x, z: sym(x, z) in "M" or ch(x, z)); paving(M, 9, 22, 0, 5, L2 + .02, PAVE * .98, skip=lambda x, z: sym(x, z) in "#O"); paving(M, 9, 12, 5, 6, L2 + .02); paving(M, 16, 22, 5, 6, L2 + .02); paving(M, 22, 27, 6, 11, L1 + .015); paving(M, 22, 26, 3, 6, L2 + .015)
    paving(M, 9, 22, 2, 3, L2 + .004, PAVE * .9, skip=lambda x, z: sym(x, z) not in "#O")                              # under the gate: it shows when the cut opens
    for x0, x1, z0, z1, y in ((4.03, 22, 5.6, 10.97, L1 - .04), (9.03, 12, 4.9, 5.96, L2 - .04), (16, 22, 4.9, 5.96, L2 - .04), (9.03, 22, 0, 4.9, L2 - .04)): M.add("pave", np.array([[x0, y, z0], [x1, y, z0], [x1, y, z1], [x0, y, z1]]), np.repeat(UP[None], 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], PAVE * .4, 0.0, "flat")      # bed of the slabs: closes the fine cracks
    X, Z = np.meshgrid(np.linspace(0, 2, 5), np.linspace(0, 2, 5))
    for sx in (-1, 1):
        for sz in (-1, 1): P = np.stack([14 + sx * X, 0 * X + L1 + .024, 9 + sz * Z], -1); medal(M, P, X, Z)
    for x0, x1 in ((7, 7.80), (8.20, 9)): M.box("pave", ((x0 + x1) / 2, L1 - .06, 10.5), (x1 - x0 - .01, .16, .985), tone(PAVE, .05), bevel=.014, g="flat")
    for x in (7.83, 8.17): M.box("trim", (x, L1 - .02, 10.50), (.085, .12, 1.0), TRIM, bevel=.014, g="flat")
    f = np.stack(np.meshgrid(np.linspace(7.87, 8.13, 2), np.linspace(9.96, 11.0, 3)), -1); P = np.stack([f[..., 0], 0 * f[..., 0] + L1 - .10, f[..., 1]], -1); M.sheet(FIELD, P, WHITE, 0.0, "floor", uv=f - [7, 9], exact=True, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0)
    # the chute: tiled, the water falls over it into the pool
    s = south(7.80, 0, 11.10); M.box("trim", (7.78, .32, 11.12), (.08, 1.24, .30), TRIM, bevel=.016); M.box("trim", (8.22, .32, 11.12), (.08, 1.24, .30), TRIM, bevel=.016); tiles(M, FIELD, s, .02, .40, -.5, .92, .0, (0, 0)); JETS.append(("sheet", 7.84, 8.16, .92, WATER, 11.14)); JETS.append(("flow", 7.87, 8.13, L1 - .045, 9.98, 11.14)); JETS.append(("foam", 8.0, WATER, 11.30, .34))


def medal(M, P, X, Z):
    n = X.shape[0]; i = np.arange(n - 1)[:, None] * n; j = np.arange(n - 1)[None]; a = i + j; f = np.concatenate([np.stack([a, a + 1, a + n + 1], -1).reshape(-1, 3), np.stack([a, a + n + 1, a + n], -1).reshape(-1, 3)]); M.add(MEDAL, P.reshape(-1, 3), np.repeat(UP[None], n * n, 0), np.stack([X, Z], -1).reshape(-1, 2), f, WHITE, 0.0, "floor", exact=True)


# --- the town --------------------------------------------------------------------------------------------------------------------------------------
def house(M, x0, z0, x1, z1, y0, h, tint=PLASTER, kind="plaster", seed=0, door=True, g="town", shop=None, dome_=False, tower=False, rows=2, near=True, base=True):
    """A cube of plaster or mud with a parapet, beam ends, lattice windows; only its south and west sides are worked out."""
    r = np.random.default_rng(seed + 300); f, w = south(x0, y0, z1), west(x0, y0, z0); Lx, Lz = x1 - x0, z1 - z0; t = tone(tint, .05)
    for fr, L in ((f, Lx), (w, Lz)): S, Y = np.meshgrid(np.linspace(0, L, max(2, int(L / .9) + 1)), np.linspace(-1.0, h, max(2, int(h / .9) + 2))); D = .02 * np.sin(S * 1.7 + seed) * np.cos(Y * 1.3); P = fr(S, Y, D); M.sheet(kind, P, t, .2, g, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out < 0, shadow=False)
    M.box(kind, ((x0 + x1) / 2, y0 + h - .42, (z0 + z1) / 2), (Lx - .3, .06, Lz - .3), t * .92, g=g, drop="D", shadow=False, bevel=0); q = .22
    for c, s in ((((x0 + x1) / 2, z1 - q / 2), (Lx, q)), ((x0 + q / 2, (z0 + z1) / 2), (q, Lz)), (((x0 + x1) / 2, z0 + q / 2), (Lx, q)), ((x1 - q / 2, (z0 + z1) / 2), (q, Lz))): M.box(kind, (c[0], y0 + h, c[1]), (s[0] + .04, .30, s[1] + .04), t * 1.03, g=g, shadow=False, bevel=.03, jit=.012)
    M.solid(x0 + .02, y0 - 1, z0, x1, y0 + h + .14, z1 - .02, "shadefar"); gg = "town"
    if base: ledge(M, f, 0, Lx, 0.0, .05, .34, ROSE * .95, .7, kind="stone", g=gg, shadow=False, back=.05); ledge(M, w, 0, Lz, 0.0, .05, .34, ROSE * .95, .7, kind="stone", g=gg, shadow=False, back=.05)
    for fr, L in ((f, Lx), (w, Lz)):                                   # beam ends, windows
        n = int(L / .62)
        for k in range(n): s = (k + .5) * L / n; M.box("wood", fr(s, h - .72, .10), (.10, .11, .26), tone(CEDAR, .12), fr.m, g=gg, bevel=.012, shadow=False)
        m = max(1, int(round(L / 1.75)))
        for row in range(rows):
            for k in range(m):
                s = (k + .5) * L / m; y = .95 + row * (h - 1.7) / max(rows - .15, 1)
                if row == 0 and door and k == m // 2: continue
                if y + .9 > h - .75: continue
                u = r.random(); lit = .0 if r.random() < .45 else r.uniform(.4, .9); window(M, fr, s, y, .46 if row else .40, .92 if row else .74, g=gg, glow=lit, frame=TRIM if u < .6 else TEAL * 1.1)
                if lit > .5: FIRES.append((fr(s, y + .4, .35), .28, 2.4, .1))
                if row and u > .72: M.box("wood", fr(s, y - .10, .22), (.72, .05, .40), CEDAR, fr.m, g=gg, bevel=.01, shadow=False); [M.box("wood", fr(s + q * .34, y + .12, .40), (.035, .40, .035), CEDAR, fr.m, g=gg, bevel=.005, shadow=False) for q in (-1, -.33, .33, 1)]; M.box("wood", fr(s, y + .32, .40), (.74, .04, .045), CEDAR, fr.m, g=gg, bevel=.006, shadow=False); hung_carpet(M, fr, s, y + .30, .62, .74, d=.44, g=gg) if u > .86 else None
        if door:
            s = (m // 2 + .5) * L / m; A = Arch(s, .46, 1.35, 1.95); M.plate("paint", fr, A.line(7), .02, tone(TEAL if seed % 2 else INDIGO * 1.2, .05), .02, g=gg, shadow=False); ring(M, fr, A, .20, .0, .08, .28, TRIM, g=gg); M.box("wood", fr(s, .95, .055), (.05, 1.9, .03), CEDAR * .8, fr.m, g=gg, shadow=False, bevel=.006); [M.lathe("brass", fr(s + q * .22, yy, .045), [(-.02, .028), (.02, .02)], BRASS, 6, rot=fr.m @ rx(90), g=gg) for q in (-1, 1) for yy in (.5, .85, 1.2)]
    if dome_: c = np.array([(x0 + x1) / 2, y0 + h - .4, (z0 + z1) / 2]); rr = min(Lx, Lz) * .36; M.lathe("plaster", c, [(0, rr * 1.08), (.7, rr * 1.04), (.78, rr * 1.1), (.90, rr * 1.1), (.90, rr)], t * 1.02, 24, g=g); lathe_tiles(M, BANDS, c, [(.44, rr * 1.075), (.69, rr * 1.06)], 24, v0=.5, g="glaze"); dome(M, c + UP * .88, rr, rr * 1.35, ribs=12, seg=36, n=12, gm=g)
    if tower: windtower(M, (x1 - 1.0, y0 + h - .4, z0 + 1.1), 1.25, 3.6, seed, g)
    # things on the roof
    for k in range(2): p = np.array([r.uniform(x0 + .6, x1 - .6), y0 + h - .38, r.uniform(z0 + .6, z1 - .6)]); (jar(M, p, r.uniform(.5, .8), JAR, g=g) if r.random() < .5 else crate(M, p, (.6, .4, .5), r.uniform(0, 90), g=g))


def windtower(M, c, w=1.3, h=4.0, seed=0, g="town"):
    """風塔: a chimney that catches the wind: slender piers above a plain shaft, with poles left in the mud."""
    c = np.asarray(c, float); x, y, z = c; t = tone(MUD, .05); M.box("mud", c + UP * h * .32, (w, h * .64, w), t, g=g, bevel=.04, jit=.01); M.box("trim", c + UP * h * .645, (w + .12, .09, w + .12), TRIM, g=g, bevel=.02); M.box("plaster", c + UP * h * .80, (w - .30, h * .28, w - .30), rgb("#3a2c22"), g=g, bevel=0)
    for fr in (south(x - w / 2, y, z + w / 2), west(x - w / 2, y, z - w / 2)):
        for k in range(4): M.box("plaster", fr((k + .02) / 3 * (w - .10) + .05, h * .80, -.06), (.11, h * .29, .16), PLASTER, fr.m, g=g, bevel=.015)
        for k in range(3): s = (k + .5) / 3 * (w - .10) + .05; ring(M, fr, Arch(s, (w - .4) / 6, h * .88, h * .93, h * .87), .06, -.10, .03, .1, PLASTER, g=g, kind="plaster", bevel=0)
    M.box("plaster", c + UP * h * .965, (w + .10, h * .07, w + .10), PLASTER, g=g, bevel=.03); M.box("trim", c + UP * (h + .03), (w + .2, .07, w + .2), TRIM, g=g, bevel=.02); [M.beam("wood", c + [-w * .5 - .32, h * q, s * w * .28], c + [w * .5 + .32, h * q, s * w * .28], .06, .06, CEDAR, g=g) for q in (.30, .52) for s in (-1, 1)]


def beacon(M, x, z, y0, h=14.0, r=1.05):
    """尖塔: a slim tower whose lamp leads caravans over the sand by night."""
    c = np.array([x, y0, z], float); D = Drum(c, r, .032); C_ = 2 * np.pi * r; a, b = -C_ / 2, C_ / 2; M.box("trim", c + UP * .3, (2 * r + .7, 1.6, 2 * r + .7), TRIM * .95, bevel=.05, g="town"); wall(M, D, a, b, 1.05, h * .38, course=.34, brick=.60, g="town", seed=70)
    y = h * .38; ledge(M, D, a, b, y, .07, .10, TRIM, .6, g="town", shadow=False); strip(M, VINE, D, a, b, y + .12, d=.03); ledge(M, D, a, b, y + .64, .07, .10, TRIM, .6, g="town", shadow=False); tiles(M, BANDS, D, a, b, y + .75, h * .72, .0, (0, 1.0 + .12)); y = h * .72; ledge(M, D, a, b, y, .06, .09, TRIM, .5, g="town", shadow=False); strip(M, CHAIN, D, a, b, y + .10, d=.03); rr = r - .032 * y
    M.lathe("trim", c, [(y + .40, rr), (y + .62, rr + .20), (y + .80, rr + .46), (y + .92, rr + .48), (y + .92, rr)], TRIM, 26, g="town", cap=(False, True)); k = 18; [M.lathe("trim", c + np.array([np.sin(q) * (rr + .40), y + .92, np.cos(q) * (rr + .40)]), [(0, .04), (.14, .055), (.40, .035)], TRIM, 6, g="town") for q in np.arange(k) * 2 * np.pi / k]; M.lathe("trim", c, [(y + 1.30, rr + .34), (y + 1.30, rr + .46), (y + 1.38, rr + .46), (y + 1.38, rr + .34)], TRIM, 26, g="town", cap=(False, False))
    lathe_tiles(M, BANDS, c, [(y + .92, rr * .70), (h * .90, rr * .66)], 24, repeat=4, v0=1.0); y = h * .90; M.lathe("trim", c, [(y, rr * .66), (y + .10, rr * .9), (y + .22, rr * .9)], TRIM, 20, g="town"); [column(M, c + np.array([np.sin(q) * rr * .62, y + .20, np.cos(q) * rr * .62]), 1.05, .05, g="town", seg=7, cap=False) for q in np.arange(8) * np.pi / 4]; M.lathe("trim", c, [(y + 1.22, rr * .5), (y + 1.22, rr * .84), (y + 1.36, rr * .86)], TRIM, 20, g="town"); dome(M, c + UP * (y + 1.36), rr * .74, 1.55, ribs=8, seg=28, n=12, gm="town"); p = lantern(M, c + UP * (y + 1.20), .62, "town", chain=.10); lamp(p, 2.4, 9.0, .15)
    for q, yy in ((-.6, 2.2), (.35, 4.0), (-.9, 5.0)): window(M, D, q, yy, .28, .75, g="town", glow=.6)
    M.cast(*lathe_body(c, [(0, r), (h * .72, rr), (h * .72 + .9, rr + .4), (h * .9, rr * .8), (h + 1.6, .4)], 12), g="shadefar")


def hall(M, x, z, y0, r=3.7):
    """The great blue dome behind the wall."""
    c = np.array([x, y0, z], float); b = 5.0; f, w = south(x - b, y0, z + b), west(x - b, y0, z - b); h = 5.6
    for fr in (f, w):
        A = [Arch(1.35 + 2.43 * k, .78, 2.5, 3.7, .7) for k in range(4)]; wall(M, fr, 0, 2 * b, .5, h, HONEY, course=.42, brick=.85, holes=A, g="town", seed=81)
        for q in A: niche(M, fr, q, .22, 0, LATTICE, g="town", ringw=.20)
        ledge(M, fr, 0, 2 * b, .0, .10, .52, ROSE, 1.0, kind="stone", g="town", shadow=False); ledge(M, fr, 0, 2 * b, h - .96, .08, .12, TRIM, 1.0, g="town", shadow=False); strip(M, VINE, fr, 0, 2 * b, h - .82, d=.025); ledge(M, fr, 0, 2 * b, h - .30, .16, .16, TRIM, 1.0, g="town", shadow=False); merlons(M, fr, .1, 2 * b - .1, h, .60, .72, .20, .30, .0, g="town", inlay=True)
    M.box("pave", c + UP * (h - .1), (2 * b, .1, 2 * b), PAVE, g="town", bevel=0, drop="D", shadow=False); M.lathe("trim", c, [(h, r * 1.12), (h + .5, r * 1.12), (h + .62, r * 1.05)], TRIM, 8, g="town", phase=np.pi / 8); D = Drum(c, r * 1.0); C_ = 2 * np.pi * r; lathe_tiles(M, BANDS, c, [(h + .6, r), (h + 1.1, r)], 56, v0=0.0); A = [Arch((k + .5) * C_ / 16 - C_ / 2, .36, h + 1.85, h + 2.35, h + 1.25) for k in range(16)]; wall(M, D, -C_ / 2, C_ / 2, h + 1.1, h + 2.6, CREAM * .97, course=.25, brick=.6, g="town", seed=82, spread=.05); [window(M, D, q.c, h + 1.25, .66, 1.05, g="town", glow=.75) for q in A]
    ledge(M, D, -C_ / 2, C_ / 2, h + 2.6, .14, .14, TRIM, .7, g="town", shadow=False); lathe_tiles(M, BANDS, c, [(h + 2.72, r * 1.0), (h + 2.97, r * 1.0)], 56, v0=.50); dome(M, c + UP * (h + 2.95), r * .985, r * 1.42, ribs=24, seg=96, n=22, gm="town", finial_h=1.9, deep=.035); M.solid(x - b, y0, z - b, x + b, y0 + h, z + b, "shadefar"); M.cast(*lathe_body(c + UP * h, [(0, r), (2.9, r), (4.2, r * 1.04), (5.6, r * .9), (7.0, r * .5), (8.3, .05)], 20), g="shadefar")
    for sx, sz in ((-1, 1), (-1, -1), (1, 1)): p = c + [sx * b * .96, 0, sz * b * .96]; M.lathe("trim", p, [(0, .55), (h + 1.6, .50), (h + 1.7, .62), (h + 1.9, .62)], CREAM * .96, 14, g="town", sharp=True); lathe_tiles(M, BANDS, p, [(h * .9, .525), (h * .9 + .5, .52)], 14, repeat=4, v0=0.0); dome(M, p + UP * (h + 1.9), .56, .95, ribs=8, seg=24, n=11, gm="town")


def far_city(M):
    """A city on the floor of the valley, two hundred paces wide: domes, towers and roofs that swim in the haze."""
    r = np.random.default_rng(17); g = "far"
    for i in range(230):
        a, b = r.uniform(-46, 40), r.normal(0, 13); x, z = CITY[0] + a * .866 + b * .5, CITY[1] + a * .5 - b * .866; y = float(bed(x, z)); w, d, h = r.uniform(3, 7), r.uniform(3, 7), r.uniform(2.6, 6.5) * (1.5 if abs(a) < 14 and r.random() < .3 else 1); t = tone(PLASTER if r.random() < .5 else MUD * 1.08, .10); M.box("plaster", (x, y + h / 2 - 1, z), (w, h + 2, d), t, g=g, bevel=0, drop="D", shadow=False)
        if r.random() < .7: M.box("plaster", (x + r.uniform(-1, 1), y + h + .5, z + r.uniform(-1, 1)), (w * .5, 1.6, d * .5), t * 1.02, g=g, bevel=0, drop="D", shadow=False)
        for fr, L in ((south(x - w / 2, y, z + d / 2), w), (west(x - w / 2, y, z - d / 2), d)):
            for k in range(int(L / 1.5)): M.add("glow" if r.random() < .45 else "wood", fr(np.array([0, .6, .6, 0]) + .5 + 1.5 * k, np.array([0, 0, 1.0, 1.0]) + h * .55, .03), np.repeat(fr.out[None], 4, 0), np.array([[0, 0], [.6, 0], [.6, 1], [0, 1.0]]), [[0, 1, 2], [0, 2, 3]], rgb("#5a4030"), .8, g)
    for a, b, rr in ((0, 0, 5.4), (-14, 5, 3.0), (9, -7, 3.6), (22, 3, 2.6), (-27, -3, 2.8), (31, -6, 3.2), (-8, -12, 2.4), (14, 10, 2.2)):
        x, z = CITY[0] + a * .866 + b * .5, CITY[1] + a * .5 - b * .866; y = float(bed(x, z)); h = 5 + rr * 1.1; M.box("plaster", (x, y + h / 2 - 1, z), (rr * 2.5, h + 2, rr * 2.5), CREAM * .95, g=g, bevel=0, shadow=False); M.lathe("plaster", (x, y + h, z), [(0, rr * 1.02), (rr * .5, rr)], CREAM, 18, g=g, cap=(False, False)); M.lathe("clay", (x, y + h + rr * .5, z), onion(rr, rr * 1.45, n=11), rgb("#2f8fb4") if rr > 3.1 else rgb("#3aa7ae"), 20, mask=.9, g=g, cap=(False, False)); M.lathe("gold", (x, y + h + rr * 1.9, z), [(0, .16), (1.6, .03)], GOLD, 5, g=g)
    for a, b, h in ((-6, 4, 24), (6.5, 4, 24), (-20, -4, 17), (17, -5, 19), (27, 5, 15), (-34, 3, 15), (2, -14, 20), (38, 1, 17)): x, z = CITY[0] + a * .866 + b * .5, CITY[1] + a * .5 - b * .866; y = float(bed(x, z)); M.lathe("plaster", (x, y - 1, z), [(0, 1.1), (h * .72, .82), (h * .72 + .3, 1.35), (h * .72 + 1.0, 1.35), (h * .72 + 1.0, .62), (h * .92, .56)], CREAM * .97, 12, g=g, sharp=True); M.lathe("clay", (x, y - 1 + h * .92, z), onion(.78, 1.6, n=8), rgb("#2f8fb4"), 12, mask=.9, g=g, cap=(False, False)); LAMPS.append((np.array([x, y + h * .78, z]), 1.6, .5, ""))


def mesas(M):
    """Table mountains on the horizon."""
    r = np.random.default_rng(23)
    for x, z, w, h in ((-70, -230, 46, 30), (-128, -196, 34, 22), (18, -300, 70, 36), (120, -290, 54, 30), (210, -250, 60, 34), (-10, -210, 24, 17)):
        for k in range(3): M.rock((x + r.uniform(-.4, .4) * w, h * .30 - 6, z + r.uniform(-.3, .3) * w), (w * r.uniform(.7, 1.1), h * r.uniform(1.0, 1.5), w * .7), tone(rgb("#c08158"), .06), sub=3, rough=.30, g="far", top=h * r.uniform(.62, .92), cuts=9, shadow=False)


# --- the things of the day ---------------------------------------------------------------------------------------------------------------------------
def shades(M):
    """Awnings over both terraces, on poles that stand on the borders between tiles."""
    def post(x, z, y, h): pole(M, (x, y, z), h); STAKES.append((x, z))
    A = lambda name, *q, **k: (awning(M, *q, tag=name + ".", **k))
    def cover(name, x0, z0, x1, z1, y0, y1): CUTS[name] = dict(y=None, floor=y0, polys=[], box=[x0, z0, x1, z1]); tall(x0, y1 - .75, z0, x1, y1 + .1, z1, name)
    # gate terrace, west and east
    post(9.10, 5.60, L2, 2.55); post(11.45, 5.60, L2, 2.55); A("shade_a", (9.05, L2 + 3.05, 3.06), (10.75, L2 + 3.15, 3.30), (11.45, L2 + 2.52, 5.60), (9.10, L2 + 2.52, 5.60), INDIGO * 1.25, style=2, seed=1); cover("shade_a", 9.0, 3.05, 11.5, 5.7, L2, L2 + 3.1)
    post(17.0, 5.55, L2, 2.45); post(19.35, 5.55, L2, 2.45); A("shade_b", (17.60, L2 + 3.10, 3.10), (19.40, L2 + 3.05, 3.08), (19.35, L2 + 2.42, 5.55), (17.0, L2 + 2.42, 5.55), MADDER, style=1, seed=2); cover("shade_b", 17.0, 3.05, 19.45, 5.65, L2, L2 + 3.1)
    post(19.75, 5.45, L2, 2.75); post(22.10, 5.45, L2, 2.75); A("shade_c", (19.70, L2 + 2.85, 3.08), (22.20, L2 + 2.95, 3.08), (22.10, L2 + 2.72, 5.45), (19.75, L2 + 2.72, 5.45), TEAL * 1.08, style=1, seed=3); cover("shade_c", 19.7, 3.05, 22.2, 5.55, L2, L2 + 3.0)
    # market
    post(17.96, 8.02, L1, 2.45); post(20.02, 8.02, L1, 2.45); post(22.0, 8.02, L1, 2.45); post(17.96, 6.10, L1, 3.05); post(22.0, 6.10, L1, 3.05); A("shade_d", (17.96, L1 + 3.02, 6.12), (20.05, L1 + 2.86, 6.12), (20.02, L1 + 2.42, 8.02), (17.96, L1 + 2.42, 8.02), rgb("#e0a63c"), style=1, seed=4); A("shade_d", (20.10, L1 + 2.86, 6.12), (22.0, L1 + 3.02, 6.12), (22.0, L1 + 2.42, 8.02), (20.06, L1 + 2.42, 8.02), TEAL * 1.08, style=2, seed=5); cover("shade_d", 17.9, 6.05, 22.1, 8.15, L1, L1 + 3.0)
    post(18.96, 10.04, L1, 2.25); post(22.02, 10.04, L1, 2.25); A("shade_e", (18.98, L1 + 2.72, 8.14), (22.02, L1 + 2.78, 8.14), (22.02, L1 + 2.22, 10.04), (18.96, L1 + 2.22, 10.04), MADDER * 1.02, style=2, seed=6); cover("shade_e", 18.9, 8.1, 22.1, 10.15, L1, L1 + 2.75)
    for p, q in (((11.45, L2 + 2.5, 5.6), (11.95, L2 + .1, 5.98)), ((9.10, L2 + 2.5, 5.6), (9.04, L2 + .05, 6.0)), ((17.0, L2 + 2.4, 5.55), (16.4, L2 + .1, 5.98)), ((17.96, L1 + 2.4, 8.02), (17.02, L1 + .03, 9.02)), ((18.96, L1 + 2.2, 10.04), (18.02, L1 + .03, 10.98))): rope(M, p, q)
    for a, b, n, e in (((9.10, L2 + 2.50, 5.60), (11.45, L2 + 2.50, 5.60), 3, .55), ((17.0, L2 + 2.40, 5.55), (19.35, L2 + 2.40, 5.55), 3, .55), ((19.75, L2 + 2.70, 5.45), (22.10, L2 + 2.70, 5.45), 3, .55), ((17.96, L1 + 2.40, 8.02), (20.02, L1 + 2.40, 8.02), 3, .6), ((20.02, L1 + 2.40, 8.02), (22.0, L1 + 2.40, 8.02), 2, .6), ((18.96, L1 + 2.20, 10.04), (22.02, L1 + 2.20, 10.04), 4, .6)): [lamp(p, e, 3.6, .05) for p in lamp_string(M, a, b, n, .16)]


STAKES = []


def furniture(M):
    fountain(M, (8, L1 + .02, 9)); JETS.append(("pool", 8.0, 9.0, .80, L1 + .36)); JETS.append(("bowl", 8.0, 9.0, .38, L1 + .885)); JETS.append(("jet", 8.0, L1 + 1.14, 9.0, .36)); JETS.append(("drip", 8.0, L1 + .88, 9.0, .42, L1 + .36))
    for (x, z), y in (((6, 7), L1), ((17, 10), L1), ((10, 4), L2), ((18, 4), L2)):
        o = (x + .80, y + .02, z + .16); STANDS[(x, z)] = (.42, .66); [lamp(p, 1.15, 4.8, .07) for p in lamp_post(M, o, 2.35, arms=2, yaw=np.pi / 3)]
    for x, z in ((9, 12), (9, 13), (9, 14), (9, 15)): c = (x + .5 + R.uniform(-.03, .03), 0, z + .5); M.lathe("trim", c, [(-1.7, .24), (-.36, .27), (-.24, .40), (-.09, .455), (-.02, .435), (.0, .40)], tone(TRIM * .93, .04), 18, wob=.03, mask=0.0)
    # market: spice under the yellow cloth, pots under the blue, carpets under the red
    y = L1 + .02; spice_stall(M, (19.5, y, 6.46), 0, 1); jar_group(M, (20.55, y, 6.40), 6, 3, .34); jar_group(M, (21.62, y, 6.45), 5, 6, .30, (INDIGO, TEAL, TEAL, None)); [carpet(M, (x, y, z), 1.18, 1.18) for x, z in ((18.5, 7.5), (19.6, 9.02))]; carpet(M, (20.55, y, 7.52), 1.72, .86, tint=rgb("#dfe8ff")); hung_carpet(M, south(0, 0, 6.10), 18.72, L1 + 2.0, .98, 1.5); table(M, (20.5, y, 8.62), .96, .70, .44, 0); [rolled(M, (20.5, y + .56 + .19 * (i // 3), 8.46 + .20 * (i % 3) + .10 * (i // 3)), .92, .095, 0, c) for i, c in enumerate((MADDER, INDIGO, rgb("#c9973c"), TEAL, MADDER * .8))]; [cushion(M, (20.30 + .42 * (i % 2), y + .02 + .10 * (i // 2), 9.46 + .10 * i), .46, c, 20 * i) for i, c in enumerate((TEAL, MADDER, INDIGO * 1.2))]
    basket(M, (18.20, y, 6.32), .24, SPICE[2]); basket(M, (18.14, y, 6.86), .18, SPICE[1]); sack(M, (18.86, y, 6.24), .46); sack(M, (18.62, y, 6.40), .38, yaw=60); crate(M, (21.62, y, 8.40), (.56, .44, .46), 8); crate(M, (21.55, y + .46, 8.42), (.42, .32, .36), -14); basket(M, (21.70, y, 9.02), .22); fruit(M, (21.70, y + .16, 9.02), .17, rgb("#d9702c"), 16, .048)
    # things left along the walls, never in the middle of a tile
    for p, s, pr, gl in (((9.24, L2 + .02, 3.22), .66, JAR, None), ((9.62, L2 + .02, 3.16), .48, VASE, TEAL), ((19.62, L2 + .02, 3.20), .64, JAR, INDIGO), ((20.05, L2 + .02, 3.16), .46, POT, None), ((21.80, L2 + .02, 3.24), .70, JAR, None), ((4.20, L1 + .02, 6.24), .62, JAR, TEAL), ((4.62, L1 + .02, 6.20), .44, POT, None), ((4.22, L1 + .02, 10.76), .60, VASE, INDIGO), ((9.10, L1 + .02, 6.18), .58, JAR, None), ((11.36, L1 + .02, 6.18), .50, VASE, TEAL), ((16.62, L1 + .02, 6.18), .60, JAR, None)): jar(M, p, s, pr, glaze=gl, handles=pr is VASE)
    crate(M, (10.10, L1 + .02, 6.26), (.60, .46, .42), 4); crate(M, (10.66, L1 + .02, 6.24), (.44, .36, .40), -10); sack(M, (10.12, L1 + .50, 6.26), .36); crate(M, (21.10, L2 + .02, 3.26), (.62, .44, .46), 6); sack(M, (20.60, L2 + .02, 3.24), .44); cart(M, (1.2, .0, 6.7), 28); [sack(M, (x, float(bed(x, z)), z), s, yaw=40 * i) for i, (x, z, s) in enumerate(((2.05, 6.98, .46), (2.30, 6.74, .40)))]
    jar(M, (5.3, float(bed(5.3, 11.32)), 11.24), .66, JAR, handles=True); jar(M, (5.72, float(bed(5.7, 11.3)), 11.22), .50, VASE, glaze=TEAL, handles=True); basket(M, (10.24, float(bed(10.2, 11.2)), 11.22), .24)


def oasis(M):
    """Palms, papyrus, lilies, grass and red rocks."""
    r = np.random.default_rng(8); g0 = lambda x, z: float(bed(x, z))
    for k, ((x, z), h, lean) in enumerate((((2, 4), 6.6, (-.9, -.5)), ((1, 11), 6.0, (-1.4, -.4)), ((20, 11), 6.4, (.9, -.3)), ((21, 15), 5.8, (1.3, .2)), ((7, 3), 6.0, (-.7, -.8)))): p = (x + .78, g0(x + .78, z + .20), z + .20); t = palm(M, p, h, lean, seed=k * 3 + 2, n=32); STANDS[(x, z)] = (.36, .76); tall(t[0] - 2.2, t[1] - 1.7, t[2] - 2.2, t[0] + 2.2, t[1] + 1.0, t[2] + 2.2, "leaf"); [blades(M, (p[0] + r.normal(0, .32), p[1], p[2] + abs(r.normal(0, .16))), r.uniform(.24, .42), col=rgb(r.choice(["#74843c", "#857f46", "#627433"]))) for _ in range(7)]
    for k, (x, z, h, lean) in enumerate(((-3.4, 13.6, 6.8, (-1.0, .2)), (-5.0, 15.6, 5.6, (-1.5, .6)), (-4.4, 11.6, 7.6, (-.8, -.9)), (23.4, 16.8, 6.6, (.8, .6)), (25.2, 15.2, 7.6, (.6, -.6)), (26.6, 18.4, 5.8, (1.4, .8)), (-2.4, 1.6, 7.0, (-.9, -.8)), (-5.2, -.6, 5.8, (-1.2, .4)), (1.2, -3.0, 6.4, (-.6, -1.0)), (6.2, -5.4, 7.0, (.4, -1.2)), (29.6, 13.6, 7.2, (.6, -.8)), (-8.5, 6.6, 6.2, (-1.0, -.5)))): palm(M, (x, g0(x, z), z), h, lean, g="leaf" if k < 9 else "farleaf", w="world" if k < 9 else "town", seed=40 + k, n=26, skirt=6, seg=6)
    for k in range(14): x, z = r.uniform(27, 34), r.uniform(-4, 18); palm(M, (x, g0(x, z), z), r.uniform(5, 8), (r.uniform(-1, 1), r.uniform(-1, 1)), g="farleaf", w="town", seed=70 + k, n=18, skirt=4, seg=5) if abs(x - 29.7) > 2.6 and (z < 1 or z > 13) else None
    for k in range(40): a, b = r.uniform(-44, 40), r.normal(0, 15); x, z = CITY[0] + a * .866 + b * .5, CITY[1] + a * .5 - b * .866; palm(M, (x, g0(x, z), z), r.uniform(6, 9), (r.uniform(-1, 1), 0), g="farleaf", w="far", seed=100 + k, n=9, L=3.4, dates=False, skirt=0, seg=3)
    # the bank
    for k in range(900):
        x, z = r.uniform(-1.5, 24), r.uniform(10.4, 21.5); d = float(pool(x, z)); s = sym(int(np.floor(x)), int(np.floor(z)))
        if s in "TSMlcm" or s == "," and r.random() < .92 or not -.25 < d < 2.1 or r.random() > np.exp(-max(d, 0) * 1.5) * (.35 + 1.3 * float(fbm(flat(x * .7, z * .7), 2, 77))): continue
        mid = max(abs(x - np.floor(x) - .5), abs(z - np.floor(z) - .5))
        if s != " " and mid < .30: continue
        y = g0(x, z); u = r.random(); on = s != " "
        if d < .22 and u < .34 and (not on or z > 11.9): blades(M, (x, y - .03, z), r.uniform(.70, 1.0) if on else r.uniform(.9, 1.4), "papyrus" if u < .17 else "reed", PAPY if u < .17 else REED, n=2, aspect=1.7, sway=1.0)
        elif u < .92: blades(M, (x, y - .01, z), r.uniform(.22, .46), col=rgb(r.choice(["#74843c", "#627433", "#7f8446", "#5a6e30"])))
        else: blades(M, (x, y, z), r.uniform(.22, .32), "flower", np.array([.7, .7, .7]), n=1)
    for k, (x, z, n, s) in enumerate(((6.0, 13.6, 9, .9), (16.8, 14.2, 10, 1.0), (11.8, 16.8, 9, 1.0), (4.6, 15.4, 6, .6), (18.2, 13.0, 5, .5))): pads(M, (x, z), n, s, WATER + .012, k)
    for x, z, s in ((-1.6, 12.6, .9), (-2.4, 15.2, 1.1), (21.9, 16.6, .9), (22.8, 13.2, .8), (24.6, 12.9, 1.0), (4.4, 19.8, .8), (17.6, 19.2, .9), (19.4, 18.6, .7), (8.7, 5.4, .6), (4.4, .3, .6)): bush(M, (x, g0(x, z), z), s, seed=int(x * 7 + z), n=18)
    for _ in range(70):                                                                       # thorn and dry grass out on the sand
        x, z = r.uniform(-9, 27), r.uniform(-9, 24)
        if land.away(x, z) < -30 or sym(int(np.floor(x)), int(np.floor(z))) not in " .:" or pool(x, z) < 1.4 or 9 < x < 27 and -2 < z < 12: continue
        x = np.floor(x) + r.choice([.08, .92]); blades(M, (x, g0(x, z), z), r.uniform(.26, .5), "straw", np.array([.50, .43, .30]), n=1)
    # red sandstone: the face of the natural ledge, boulders, steps of rock out in the dunes
    red = rgb("#c98058"); ST_ = [(4.0, z) for z in (-2.2, -1.4, -.5, .35, 1.2, 4.55, 5.3)]
    for i, (x, z) in enumerate(ST_): s = r.uniform(.8, 1.15); M.rock((x + .10, .34, z), (s * .9, 1.40, s * 1.25), tone(red, .07), sub=3, rough=.30, top=.98, cuts=8, rot=ry(r.uniform(-20, 20))); M.rock((x - .32, .02, z + r.uniform(-.3, .3)), (r.uniform(.3, .6), r.uniform(.3, .55), r.uniform(.35, .6)), tone(red * .97, .08), sub=2, cuts=6)
    for x, z, s in ((3.86, 1.62, .55), (3.88, 4.28, .5), (-1.4, 4.4, .8), (-.8, 5.0, .45), (-6.4, 3.0, 1.6), (-7.4, 4.0, 1.0), (22.6, 12.6, .7), (3.2, 18.6, .8), (2.4, 19.2, .5), (19.9, 19.6, 1.0), (20.8, 20.2, .6), (12.6, 20.6, .7), (-4.6, 18.6, 1.3), (-3.4, 19.4, .7), (6.8, -3.2, 1.0), (7.9, -3.9, .7), (2.6, -6.6, 1.6), (.9, -7.8, 1.1)): M.rock((x, g0(x, z) + s * .16, z), (s * r.uniform(.9, 1.3), s * r.uniform(.7, 1.0), s * r.uniform(.8, 1.2)), tone(red, .08), sub=3 if s > .7 else 2, rough=.32, cuts=8)
    for x, z, s in ((-22, -16, 7.0), (-26, -12, 5.0), (-14, -30, 6.0), (-34, 6, 6.0), (6, -44, 7.5), (13, -46, 5.0)): M.rock((x, g0(x, z) + s * .15, z), (s * 1.5, s * .95, s * 1.2), tone(red, .05), sub=4, rough=.30, g="town", top=g0(x, z) + s * .52, cuts=12)
    for _ in range(260):                                                                      # pebbles
        x, z = r.uniform(-3, 24), r.uniform(-3, 20); s_ = sym(int(np.floor(x)), int(np.floor(z)))
        if s_ not in " .,g:;wr" or 9 < x and z < 11 or 4 < x < 9 and 6 < z < 11: continue
        s = r.uniform(.025, .08); M.rock((x, g0(x, z) + s * .15, z), r.uniform(.75, 1.3, 3) * [s * 1.2, s * .7, s], tone(rgb(r.choice(["#e2c8a0", "#b98a62", "#c98058", "#8a6a50"])), .1), sub=1, g="detail", cuts=2)


def town(M):
    house(M, 23.2, 6.3, 27.2, 10.6, L1, 4.6, PLASTER, seed=1, rows=2); house(M, 23.6, 11.8, 27.0, 15.4, .55, 3.4, MUD, "mud", 2, rows=1); house(M, 28.2, 3.2, 33.0, 8.6, L1 + .2, 6.0, PLASTER, seed=3, dome_=True, rows=3); house(M, 28.0, 9.6, 32.4, 13.0, .7, 4.4, MUD, "mud", 4, tower=True, rows=2); house(M, 23.4, -.9, 27.4, 1.9, L2, 4.9, MUD, "mud", 5, tower=True, rows=2, door=False); house(M, 34.0, -2.0, 39.0, 4.0, 1.0, 6.6, PLASTER, seed=6, rows=3, near=False); house(M, 34.4, 5.6, 38.6, 10.4, .6, 5.0, MUD, "mud", 7, rows=2, near=False); house(M, 19.0, -5.2, 22.4, -2.2, L2 - .3, 3.8, PLASTER, seed=8, rows=2, door=False); house(M, 33.0, 13.4, 37.2, 17.6, .2, 4.2, PLASTER, seed=10, dome_=True, rows=2, near=False)
    hall(M, 27.0, -9.0, 1.6); beacon(M, 5.6, -8.4, float(bed(5.6, -8.4)) - .3); curtain(M, 22.0, 26.4, "wall_east2", bays=2, seed=33, open_=False); M.tag = ""
    x, z = 27.2, 2.5; f = south(x - .9, L2, z + .9); w = west(x - .9, L2, z - .9)                                                # square tower at the end of the wall
    for fr in (f, w): wall(M, fr, 0, 1.8, 0, 5.2, seed=36, g="town"); ledge(M, fr, 0, 1.8, 5.2, .12, .12, TRIM, .6, g="town", shadow=False); merlons(M, fr, 0, 1.8, 5.32, .46, .56, .14, .24, 0.0, g="town", inlay=True); window(M, fr, .9, 2.6, .44, 1.0, g="town", glow=.8)
    quoin(M, x - .9, z + .9, -1, 1, L2, L2 + 5.2, g="town"); M.solid(x - .9, L2, z - .9, x + .9, L2 + 5.3, z + .9)
    for p in ((22.9, L1 + 2.1, 8.4), (23.0, L1 + 2.0, 12.6)): lamp(lantern(M, p, .30, "town", 1), 1.0, 4.4, .07)


def springs(M):
    """The moving water of fountain, channel and chute as thin sheets; shaders/spring.gdshader does the rest. uv.x = 64 * kind + 2 + metres across, uv.y metres
    along the flow. Kinds: 0 a small still face with rings (uv from its middle), 1 falling, 2 foam, 3 running in a channel."""
    def put(kind, P, uv, f): M.add("bark", P, np.repeat(UP[None], len(P), 0), np.asarray(uv, float) + [64 * kind + 2, 0], f, WHITE, 0.0, "spring", raw=True)
    def round_(kind, x, y, z, r, n=20): a = np.arange(n) * 2 * np.pi / n; d = np.stack([np.cos(a), np.sin(a)], 1) * r; put(kind, np.concatenate([np.stack([x + d[:, 0], 0 * a + y, z + d[:, 1]], 1), [[x, y, z]]]), np.concatenate([d, [[0, 0]]]) + [2, 2], [[i, (i + 1) % n, n] for i in range(n)])
    def fall(P, w): n = len(P) // 2; put(1, P, np.stack([np.tile([0, w], n), np.repeat(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[::2], axis=0), axis=1))]), 2)], 1), [t for i in range(n - 1) for t in ([2 * i, 2 * i + 1, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 2])])
    for j in JETS:
        k = j[0]
        if k == "sheet": x0, x1, y0, y1, z = j[1:]; t = np.linspace(0, 1, 7); q = np.stack([y0 + (y1 - y0) * t ** 1.5, z + .16 * t ** .7], 1); fall(np.array([[x, y, zz] for y, zz in q for x in (x0, x1)]), x1 - x0)
        elif k == "flow": x0, x1, y, z0, z1 = j[1:]; put(3, np.array([[x0, y, z0], [x1, y, z0], [x1, y - .015, z1], [x0, y - .015, z1]]), [[0, 0], [x1 - x0, 0], [x1 - x0, z1 - z0], [0, z1 - z0]], [[0, 1, 2], [0, 2, 3]])
        elif k == "foam": x, y, z, r = j[1:]; round_(2, x, y + .012, z, r)
        elif k in ("pool", "bowl"): x, z, r, y = j[1:]; round_(0, x, y, z, r)
        elif k == "jet":
            x, y, z, h = j[1:]
            for a in np.arange(6) * np.pi / 3: t = np.linspace(0, 1, 9); r, yy = .02 + .24 * t, y + h * (1 - (1 - 2.35 * t * .85) ** 2) * .55; d = np.array([np.cos(a), np.sin(a)]); s = np.array([.866, .5]) * .011; fall(np.array([[x + d[0] * q + e * s[0], yq, z + d[1] * q + e * s[1]] for q, yq in zip(r, yy) for e in (-1, 1)]), .04)
        elif k == "drip":
            x, y, z, r, y1 = j[1:]
            for a in np.arange(18) * np.pi / 9: t = np.linspace(0, 1, 5); d = np.array([np.cos(a), np.sin(a)]); s = np.array([.866, .5]) * .013; fall(np.array([[x + d[0] * (r + .09 * q ** .6) + e * s[0], y + (y1 - y) * q ** 1.6, z + d[1] * (r + .09 * q ** .6) + e * s[1]] for q in t for e in (-1, 1)]), .028)


def caps(M):
    """The faces that show where a wall is cut open: a pale rim, a dark heart of rubble."""
    for name, c in CUTS.items():
        for poly in c["polys"]:
            P = np.array(poly, float); P = P if ((P[:, 0] * np.roll(P[:, 1], -1)) - (np.roll(P[:, 0], -1) * P[:, 1])).sum() > 0 else P[::-1]; n = len(P); e = unit(np.roll(P, -1, 0) - P); en = np.stack([e[:, 1], -e[:, 0]], 1); vn = en + np.roll(en, 1, 0); vn = vn / np.maximum((vn * vn).sum(1, keepdims=True) / 2, .3); I = P - vn * .055; y = c["y"]; at = lambda Q: np.stack([Q[:, 0], 0 * Q[:, 0] + y, Q[:, 1]], 1); M.tag = name + "."; u = np.repeat(UP[None], n, 0)
            M.add("stone", at(I), u, I, ears(I), rgb("#5a4032"), 0.0, "cap"); M.add("trim", np.concatenate([at(P), at(I)]), np.concatenate([u, u]), np.concatenate([P, I]), [t for i in range(n) for t in ([i, (i + 1) % n, n + (i + 1) % n], [i, n + (i + 1) % n, n + i])], CREAM, 1.0, "cap")
    M.tag = ""


def build():
    [q.clear() for q in (FIRES, LAMPS, BOXES, CUTS, STANDS, JETS, STAKES)]; M = Kit(); ground(M); gate(M); curtain(M, 9.0, 10.62, "wall_west", "w", 1, 31); curtain(M, 17.38, 22.0, "wall_east", "", 2, 32); terraces(M); floors(M); shades(M); furniture(M); oasis(M); town(M); far_city(M); mesas(M); springs(M); caps(M); return M


if __name__ == "__main__":
    import time
    t = time.time(); M = build(); n = {k: sum(len(p[5]) for p in v) for k, v in M.parts.items()}; print(round(time.time() - t, 1), "s", sum(n.values())); print(sorted(n.items(), key=lambda q: -q[1]))
