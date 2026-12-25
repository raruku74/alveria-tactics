"""The Iron West Gate at full size. x east, y up, z south; one tile and one step = 1 m (map JSON), figures are 1 m tall.
The board keeps its rules; everything round it is built five to twenty times as tall as a figure, and where a tall body would
hide the board it grows downwards instead: sheer walls into the moat and the gorge."""
import json, os
from props import *

MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../data/map_iron_gate.json"), encoding="utf-8")); ROWS = MAP["grid_rows"]; W, H = 20, 26; E = MAP["elevation_step_m"]
WATER, DEEP, CUT = -1.15, -13.0, 2.35
CUT_F = 3.4                     # where the furnace is opened
PIVOTS, SLOTS, POUR, BOXES = {}, {}, [], []
BLACK, WARM, PALE = np.array([.92, .91, .92]), np.array([.96, .92, .87]), np.array([.92, .90, .87])


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def lev(x, z):
    l = MAP["tile_legend"].get(sym(x, z)); return (0.0, 0.0) if l is None else tuple(E * v for v in (reversed(l["connects_elevations"]) if "connects_elevations" in l else (l["elevation"],) * 2))
def slot(name, c, note): SLOTS[name] = dict(origin=[float(v) for v in c], note=note); return "slot_" + name
def tall(part, *b): BOXES.append([part] + [float(v) for v in b])


# --- repeated parts --------------------------------------------------------------------------------------------------------------
def merlons(K, fr, s0, s1, y, d=0.0, w=.44, gap=.30, h=.50, t=.26, g=None, tint=BLACK, cap=True):
    n = max(1, int(round((s1 - s0 + gap) / (w + gap)))); p = (s1 - s0 + gap) / n; w = p - gap
    for i in range(n):
        c = s0 + p * i + w / 2; q = vary(tint, .06); K.box("ashlar", fr(c, y + h / 2, d - t / 2), (w, h, t), q, fr.m, .018, drop="D", g=g)
        if cap: K.box("trim", fr(c, y + h + .035, d - t / 2), (w + .07, .07, t + .08), vary(PALE, .06), fr.m, .022, g=g)


def corbels(K, fr, s0, s1, y, out, h, step=.46, w=.17, g=None, tint=PALE):
    """Stepped brackets that carry an overhanging parapet, with small round arches between them."""
    n = max(1, int(round((s1 - s0) / step))); p = (s1 - s0) / n; P = np.array([(0, 0), (out * .30, h * .10), (out * .36, h * .32), (out * .62, h * .40), (out * .70, h * .62), (out * .96, h * .72), (out, h), (0, h)])
    for i in range(n + 1): s = s0 + p * i; f = Frame(fr(s + w / 2, y, 0), fr.out); K.plate("trim", f, P, w, vary(tint, .07), g=g, back=True, bevel=.0)
    for i in range(n): c = s0 + p * (i + .5); q = Hole(c, y + h * .42, p - w, h * .52, "round"); K.wall("trim", fr, c - (p - w) / 2, c + (p - w) / 2, y + h * .42, y + h, [q], out * .94, tint, g, res=.2); K.reveal("trim", fr, q, out * .94, out * .55, np.asarray(tint) * .8, g, False)


def quoins(K, x, z, sx, sz, y0, y1, g=None, h=.27, a=.40, b=.26, tint=PALE, out=.022):
    """Dressed corner stones, long and short by turns; sx, sz point to the inside of the corner."""
    n = max(1, int(round((y1 - y0) / h))); h = (y1 - y0) / n
    for i in range(n): p, q = (a, b) if i % 2 else (b, a); K.box("trim", (x + sx * (p / 2 - out), y0 + h * (i + .5), z + sz * (q / 2 - out)), (p, h - .010, q), vary(tint, .09), None, .016, g=g)


def lancet(K, fr, c, y, w, h, power=.7, g=None, depth=.30, d=0.0, order=.13, head="pointed", bars=True, col=AMBER, light=0.0):
    """Trim, reveal, glass and bars of a window; the hole itself is cut by K.wall with the Hole that is returned."""
    o = Hole(c, y, w, h, head); K.reveal("trim", fr, o, d, d - depth, PALE * .9, g); K.sweep("trim", *K.around(o, fr, d, 7), ORDER, (order, order * .55), PALE, g); K.fill("glow", fr, o, d - depth, col, power, g)
    if bars:
        n = max(1, int(w / .22))
        for i in range(1, n): s = c - w / 2 + w * i / n; K.beam("trim" if w > .7 else "iron", fr(s, y, d - depth + .05), fr(s, o.top(s) - .02, d - depth + .05), .07 if w > .7 else .025, .07, .8 if w > .7 else .8, up=fr.out, g=g)
        for j in range(1, int(h / .34)):
            yy = y + j * .34; hw = w / 2
            if yy > o.spring: hw = max(0, np.sqrt(max(0, o.r ** 2 - (yy - o.spring) ** 2)) - o.r + w / 2)
            K.beam("iron", fr(c - hw, yy, d - depth + .03), fr(c + hw, yy, d - depth + .03), .022, .022, .8, up=fr.out, g=g)
    K.box("trim", fr(c, y - .05, d + .05), (w + order * 2 + .06, .10, .16), PALE, fr.m, .02, g=g)
    if light: fire(fr(c, y + h * .45, d + .30), light, 4.5, .2)
    return o


def slit(K, fr, s, y, h=.75, g=None, d=0.0, lit=.5):
    K.box("trim", fr(s, y, d + .012), (.26, h + .22, .05), PALE, fr.m, .015, g=g); K.box("glow" if lit else "slag", fr(s, y, d + .035), (.055, h, .012), AMBER * [1, 1, .4] if lit else .1, fr.m, .001, mask=lit, g=g); K.box("glow" if lit else "slag", fr(s, y + h * .08, d + .034), (.18, .05, .012), AMBER * [1, 1, .4] if lit else .1, fr.m, .001, mask=lit, g=g)


def buttress(K, fr, s, y0, y1, w=.62, out=.60, g=None, stages=3, mat="ashlar", tint=BLACK, foot=0.0):
    y = y0
    for k in range(stages):
        h = (y1 - y0) / stages; o = out * (1 - k / (stages + .4)); p, q = fr(s - w / 2, 0, 0), fr(s + w / 2, 0, 0); a = Frame(fr(s, 0, o), fr.r); K.panel(mat, a, -w / 2, w / 2, y, y + h, 0, tint, g); K.panel(mat, Frame(p, fr.out), 0, o, y, y + h, 0, tint, g); K.panel(mat, Frame(q + fr.out * o, -fr.out), 0, o, y, y + h, 0, tint, g); y += h; n = out * (1 - (k + 1) / (stages + .4)) if k < stages - 1 else 0
        lo, hi = fr(np.array([s - w / 2 - .04, s + w / 2 + .04]), y - .02, o + .05), fr(np.array([s - w / 2 - .04, s + w / 2 + .04]), y + (o - n) * 1.1, n); K.grid("trim", np.stack([lo, hi]), None, PALE * .80, 0, g, n=np.broadcast_to(unit(fr.out + UP), (2, 2, 3))); K.box("trim", fr(s, y - .06, o / 2 + .02), (w + .10, .09, o + .06), PALE, fr.m, .02, g=g)
        for e in (-1, 1): F = Frame(fr(s + e * w / 2, 0, 0), fr.out * -e); T = np.array([(0, y), (o, y), (n, y + (o - n) * 1.1), (0, y + (o - n) * 1.1)]) * [-e, 1]; K.plate("trim", F, T, 0, PALE, g=g)


def hip(K, x0, x1, z0, z1, y, h, over=.22, g=None, tint=1.0, ridge=0.0, mat="slate"):
    """Hipped roof; ridge = length of the ridge along x (negative: along z)."""
    x0, x1, z0, z1 = x0 - over, x1 + over, z0 - over, z1 + over; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; rx_, rz_ = max(ridge, 0) / 2, max(-ridge, 0) / 2; C = [(x0, z1), (x1, z1), (x1, z0), (x0, z0)]; T = [(cx - rx_, cz + rz_), (cx + rx_, cz + rz_), (cx + rx_, cz - rz_), (cx - rx_, cz - rz_)]
    for i in range(4):
        a, b, c, d = (np.array([p[0], yy, p[1]]) for p, yy in ((C[i], y), (C[(i + 1) % 4], y), (T[(i + 1) % 4], y + h), (T[i], y + h))); L = np.linalg.norm(b - a); sl = np.linalg.norm((c + d) / 2 - (a + b) / 2); m, n = max(2, int(sl / .4)), max(2, int(L / .5)); t = np.linspace(0, 1, m + 1)[:, None, None]; s = np.linspace(0, 1, n + 1)[None, :, None]
        P = (a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t; P[..., 1] -= .10 * h * np.sin(np.pi * t[..., 0]) * .6; u = ((P - a) * unit(b - a)).sum(-1); K.grid(mat, P, np.stack([u, np.broadcast_to((1 - t[..., 0]) * sl, u.shape)], -1), tint, 0, g, n=np.broadcast_to(unit(np.cross(b - a, d - a) * -np.sign(np.cross(b - a, d - a)[1] * -1)), P.shape)); e = np.stack([a, (a * .5 + d * .5) - UP * .06 * h, d]); K.tube("iron", e, .035, .9, 6, 0, g)
    K.tube("iron", [(T[0][0], y + h, T[0][1]), (T[2][0] + .01, y + h, T[2][1])], .05, .9, 6, 0, g); K.box("timber", (cx, y - .05, cz), (x1 - x0 - .06, .10, z1 - z0 - .06), .6, g=g); return [np.array([p[0], y + h, p[1]]) for p in (T[0], T[2])]


def finial(K, p, h=.9, g=None, flag=False):
    p = np.asarray(p, float); K.lathe("iron", p, [(-.05, .05), (0, .09), (.05, .05), (.14, .10), (.22, .04), (h * .6, .018), (h, .004)], [1.7, 1.3, .6], 10, g=g)
    if flag: n = 9; t = np.linspace(0, 1, n); P = np.stack([np.stack([p[0] + t * .95, p[1] + h * .95 - .10 * t - k * (.42 - .30 * t), p[2] + .05 * np.sin(t * 7)], 1) for k in (0, 1)]); K.grid("cloth", P, None, RED * CLOTH, np.stack([t, t]), "cloth", double=True)


def gable(K, x0, x1, z0, z1, y, h, axis="x", over=.3, g=None, tint=1.0, wall="ashlar", wt=BLACK, ends=True):
    if axis == "x": A, B = (x0 - over, x1 + over), ((z1 + over, z0 - over)); f = lambda s, y, q: np.stack(np.broadcast_arrays(s, y, q), -1)
    else: A, B = (z0 - over, z1 + over), ((x0 - over, x1 + over)); f = lambda s, y, q: np.stack(np.broadcast_arrays(q, y, s), -1)
    m = (B[0] + B[1]) / 2; dr = over * h / (abs(B[0] - B[1]) / 2 - over)
    for q in B:
        sl = np.hypot(h + dr, q - m); S, T = np.meshgrid(np.linspace(*A, max(2, int((A[1] - A[0]) / .5) + 1)), np.linspace(0, 1, max(2, int(sl / .4) + 1))); P = f(S, y - dr + (h + dr) * T - .04 * h * np.sin(np.pi * T), q + (m - q) * T); d = np.sign(q - m); nn = unit(np.array([0, abs(q - m), d * (h + dr)]) if axis == "x" else np.array([d * (h + dr), abs(q - m), 0])); K.grid("slate", P, np.stack([S, (1 - T) * sl], -1), tint, 0, g, n=np.broadcast_to(nn, P.shape))
    K.tube("iron", [f(np.array(A[0]), y + h, m), f(np.array(A[1]), y + h, m)], .06, .9, 6, 0, g)
    if ends:
        for fr, a, b in (((west(x0), z0, z1), (east(x1), -z1, -z0)) if axis == "x" else ((south(z1), x0, x1), (north(z0), -x1, -x0))): K.plate(wall, fr, [(a, y), (b, y), ((a + b) / 2, y + h)], 0, wt, g=g)


def shaft(K, x0, x1, z0, z1, y0, y1, mat="ashlar", g=None, tint=BLACK, holes=None, res=None):
    """Four walls; holes = {"S": [...], "W": [...]}."""
    holes = holes or {}; K.wall(mat, south(z1), x0, x1, y0, y1, holes.get("S", ()), 0, tint, g, res); K.wall(mat, west(x0), z0, z1, y0, y1, holes.get("W", ()), 0, tint, g, res); K.panel(mat, east(x1), -z1, -z0, y0, y1, 0, tint, g, .9); K.panel(mat, north(z0), -x1, -x0, y0, y1, 0, tint, g, .9)


def rect(x0, x1, z0, z1): return [(x0, z0), (x0, z1), (x1, z1), (x1, z0)]


def crown(K, x0, x1, z0, z1, y, out=.30, h=.62, g=None, par=.42, mer=.48, floor=True):
    """Overhanging battlement of a tower."""
    for fr, a, b in ((south(z1), x0, x1), (west(x0), z0, z1)): corbels(K, fr, a, b, y, out, h, g=g)
    a = rect(x0 - out, x1 + out, z0 - out, z1 + out); K.ledge("trim", a, y + h, STRING, (.07, .12), PALE, g, True); shaft(K, *(a[0][0], a[2][0], a[0][1], a[1][1]), y + h, y + h + par, g=g); K.ledge("trim", a, y + h + par - .03, STRING, (.05, .08), PALE, g, True)
    for fr, s0, s1 in ((south(z1 + out), x0 - out, x1 + out), (west(x0 - out), z0 - out, z1 + out), (north(z0 - out), -x1 - out, -x0 + out), (east(x1 + out), -z1 - out, -z0 + out)): merlons(K, fr, s0, s1, y + h + par, g=g, h=mer)
    if floor: K.panel_top = None; X, Z = np.meshgrid(np.linspace(x0 - out + .2, x1 + out - .2, 5), np.linspace(z0 - out + .2, z1 + out - .2, 5)); K.grid("pave", np.stack([X, 0 * X + y + h + .12, Z], -1), np.stack([X, Z], -1), .8, 0, g, n=np.broadcast_to(UP, X.shape + (3,)))


def hoarding(K, x0, x1, z0, z1, y, h=1.5, out=.42, g=None, roof=2.6, ridge=0.0, lit=.8):
    """Timber fighting gallery on brackets with a slate roof, as on the towers of the western marches."""
    a, b, c, d = x0 - out, x1 + out, z0 - out, z1 + out
    for fr, s0, s1 in ((south(z1), x0, x1), (west(x0), z0, z1)):
        for s in np.linspace(s0 + .12, s1 - .12, max(2, int((s1 - s0) / .55) + 1)): K.beam("timber", fr(s, y - .62, .02), fr(s, y - .02, out - .04), .10, .10, .75, g=g); K.beam("timber", fr(s, y - .06, -.1), fr(s, y - .06, out + .10), .11, .11, .8, g=g)
    K.turn = True; K.box("timber", ((a + b) / 2, y + .03, (c + d) / 2), (b - a, .09, d - c), .7, g=g)
    for fr, s0, s1 in ((south(d), a, b), (west(a), c, d), (east(b), -d, -c), (north(c), -b, -a)):
        K.panel("timber", fr, s0, s1, y, y + h, 0, .92, g); K.turn = False
        for s in np.linspace(s0, s1, max(2, int((s1 - s0) / .8) + 1)): K.beam("timber", fr(s, y, .02), fr(s, y + h, .02), .11, .08, .62, up=fr.out, g=g)
        for yy in (.10, h * .42, h - .08): K.beam("timber", fr(s0 - .04, y + yy, .025), fr(s1 + .04, y + yy, .025), .07, .10, .66, g=g)
        n = max(1, int((s1 - s0) / 1.0))
        for i in range(n): s = s0 + (s1 - s0) * (i + .5) / n; K.box("timber", fr(s, y + h * .66, .03), (.34, .44, .05), .55, fr.m, .01, g=g); K.box("glow", fr(s, y + h * .66, .058), (.24, .34, .01), AMBER, fr.m, .001, mask=lit, g=g); K.beam("iron", fr(s, y + h * .66 - .17, .07), fr(s, y + h * .66 + .17, .07), .018, .018, .7, up=fr.out, g=g); K.beam("iron", fr(s - .12, y + h * .66, .07), fr(s + .12, y + h * .66, .07), .018, .018, .7, up=fr.out, g=g)
        K.turn = True
    K.turn = False; t = hip(K, a, b, c, d, y + h, roof, .26, g, 1.0, ridge)
    for p in t[:1] if ridge == 0 else t: finial(K, p, 1.1, g, True)


def steps(K, x0, x1, z0, z1, y0, y1, n=6, mat="pave", tint=.86):
    """Flight that climbs to the north."""
    for i in range(n): a = z1 - (z1 - z0) * i / n; b = z1 - (z1 - z0) * (i + 1) / n; h = y0 + (y1 - y0) * (i + 1) / n; K.box("trim", ((x0 + x1) / 2, h - .10, (a + b) / 2 + .02), (x1 - x0, .20, a - b + .04), vary(tint, .05), None, .016, drop="D", cut=.25)


def drum(K, x, z, prof, seg=24, mat="ashlar", g=None, tint=BLACK, **k): K.lathe(mat, (x, 0, z), prof, tint, seg, g=g, cap=(False, True), **k)


def ringed(K, x, z, r, y, out=.30, h=.6, par=.40, g=None, seg=24, mer=.46, floor=True):
    """Overhanging battlement of a round tower."""
    n = int(round(2 * np.pi * r / .50)); P = np.array([(0, 0), (out * .30, h * .10), (out * .36, h * .32), (out * .62, h * .40), (out * .70, h * .62), (out * .96, h * .72), (out, h), (0, h)])
    for i in range(n): a = 2 * np.pi * i / n; o = np.array([np.cos(a), 0, np.sin(a)]); t = np.array([-o[2], 0, o[0]]); f = Frame(np.array([x, y, z]) + o * (r - .02) + t * .085, o); K.plate("trim", f, P, .17, vary(PALE, .07), g=g, back=True) if np.cross(o, UP) @ t < 0 else K.plate("trim", Frame(np.array([x, y, z]) + o * (r - .02) - t * .085, o), P, .17, vary(PALE, .07), g=g, back=True)
    R0 = r + out; K.lathe("trim", (x, y + h - .06, z), [(0, R0 - .12), (0, R0 + .06), (.10, R0 + .06), (.14, R0)], PALE, seg, g=g, cap=(True, False)); K.lathe("ashlar", (x, y + h, z), [(0, R0), (par, R0)], BLACK, seg, g=g, cap=(False, False)); K.lathe("trim", (x, y + h + par - .05, z), [(0, R0), (.02, R0 + .05), (.08, R0 + .05), (.09, R0 - .26)], PALE, seg, g=g, cap=(False, False)); K.lathe("ashlar", (x, y + h, z), [(par, R0 - .26), (0, R0 - .26)], BLACK, seg, g=g, cap=(False, False)); m = int(round(2 * np.pi * R0 / .78))
    if floor: K.lathe("pave", (x, y + h + .10, z), [(0, R0 - .2), (.01, R0 - .22)], .85, seg, g=g, cap=(False, True))
    for i in range(m): a = 2 * np.pi * i / m; q = ry(-np.degrees(a) + 90); c = np.array([x + np.cos(a) * (R0 - .13), y + h + par, z + np.sin(a) * (R0 - .13)]); K.box("ashlar", c + UP * mer / 2, (.46, mer, .26), vary(BLACK, .06), q, .018, drop="D", g=g); K.box("trim", c + UP * (mer + .035), (.53, .07, .34), vary(PALE, .06), q, .022, g=g)


# --- the board -------------------------------------------------------------------------------------------------------------------
def flat(K, x0, x1, z0, z1, y, mat, tint=1.0, n=4, blend=None, wob=0.0, mask=0.0):
    X, Z = np.meshgrid(np.linspace(x0, x1, n + 1), np.linspace(z0, z1, n + 1)); Y = y + (wob * (fbm(np.stack([X, 0 * X, Z], -1) * .9, 3) - .5) if wob else 0 * X); b = None if blend is None else (blend[0], blend[1](X, Z)); K.grid(mat, np.stack([X, Y, Z], -1), np.stack([X, Z], -1), tint, mask, None, n=np.broadcast_to(UP, X.shape + (3,)), lock=True, blend=b)


def road(X, Z):
    """1 on the trodden earth, 0 on the paved road to the bridge."""
    c = 10 + .8 * np.sin(Z * .13 - 2.6) * np.clip((Z - 24) / 6, 0, 3); return np.clip((np.abs(X - c) - 1.9 + 1.7 * (fbm(np.stack([X, 0 * X, Z], -1) * .8 + 5, 3) - .5)) * 1.3 + .5, 0, 1)


def floors(K):
    q = np.random.default_rng(9)
    for z in range(1, 26):
        for x in range(W):
            s = sym(x, z)
            if s in "~DprsuvLlTG#KHE ": continue
            y = lev(x, z)[0]; t = q.uniform(.94, 1.06) * (1.0 + .02 * ((x + z) % 2))
            if s == "m": continue
            if y < .1: flat(K, x, x + 1, z, z + 1, .0, "cobble", 1.02, 4, ("dirt", road), .05)
            else:
                a = 1.0 - .26 * np.exp(-((x + .5 - 14.5) ** 2 + (z + .5 - 13.5) ** 2) / 7); flat(K, x, x + 1, z, z + 1, y, "pave", np.array([1.0, .99, .97]) * t * a)
    for x, z in ((6, 11), (7, 11), (0, 11), (1, 11), (2, 11), (3, 11), (8, 11), (9, 11), (10, 11), (11, 11), (12, 11), (13, 11), (16, 11), (17, 11), (19, 11)): flat(K, x, x + 1, z, z + 1, 2.0, "pave", .9)
    for x in (0, 1, 3, 4, 5, 14, 15, 16, 17, 18, 19): flat(K, x, x + 1, 17, 18, 1.0, "pave", .95)
    for x in range(W): flat(K, x, x + 1, 0, 1, 3.0, "pave", .9)
    for x, z, y in ((0, 6, 2.0), (19, 6, 2.0), (0, 5, 3.0), (6, 5, 3.0), (13, 5, 3.0), (19, 5, 3.0)): flat(K, x, x + 1, z, z + 1, y, "pave", .9)
    for x in range(15, 19): flat(K, x, x + 1, 13, 15, 1.0, "pave", .8)
    flat(K, 1, 2, 5, 6, 3.0, "pave", .9); flat(K, 18, 19, 11, 12, 2.0, "pave", .9)
    for x in list(range(2, 9)) + list(range(11, 19)): flat(K, x, x + 1, 5, 6, 3.0, "pave", .9)


def retaining(K, z, y0, y1, runs, col=BLACK):
    """Wall between two wards, one step high: pilasters, blind arches, a carved band and a low kerb with iron rail."""
    fr = south(z)
    for a, b in runs:
        n = max(1, int(round((b - a) / 1.0))); p = (b - a) / n; H_ = []
        for i in range(n): H_.append(Hole(a + p * (i + .5), y0 + .10, p * .56, .62, "round"))
        K.wall("ashlar", fr, a, b, y0, y1 - .12, H_, 0, col, res=.25)
        for i, h in enumerate(H_): K.reveal("trim", fr, h, 0, -.12, PALE * .85); K.fill("rubble", fr, h, -.12, col * .72); K.sweep("trim", *K.around(h, fr, 0, 7), STRING, (.07, .045), PALE)
        for i in range(n + 1): s = a + p * i; K.box("trim", fr(min(max(s, a + .1), b - .1), (y0 + y1) / 2 - .05, .035), (.20, y1 - y0 - .1, .13), vary(PALE, .06), fr.m, .02, cut=.3)
        K.ledge("trim", [(a, z), (b, z)], y0, PLINTH, (.07, .10), PALE); K.ledge("trim", [(a, z), (b, z)], y1 - .16, CORNICE, (.13, .17), PALE)
        for i in range(max(1, int((b - a) / .74))): m = max(1, int((b - a) / .74)); s = a + (b - a) * (i + .5) / m; K.box("trim", fr(s, y1 + .035, -.10), ((b - a) / m - .008, .09, .40), vary(PALE, .06), fr.m, .018)
        m = max(1, int(round((b - a) / .95)))
        for i in range(m + 1): s = a + .08 + (b - a - .16) * i / m; K.lathe("iron", fr(s, y1 + .08, .0), [(0, .035), (.03, .035), (.04, .016), (.26, .014), (.28, .03), (.31, .03), (.35, .004)], 1.0, 8)
        for y in (.12, .24): K.beam("iron", fr(a + .08, y1 + y, 0), fr(b - .08, y1 + y, 0), .016, .016, 1)


def ladder(K, x, z, y0, y1):
    K.wall("ashlar", south(z), x, x + 1, y0, y1, (), -.06, BLACK * .9, res=.25)
    for s in (.28, .72): K.beam("iron", (x + s, y0 + .0, z + .20), (x + s, y1 + .34, z - .02), .045, .03, 1.1)
    for i in range(9): t = (i + .5) / 8.4; K.beam("iron", (x + .28, y0 + (y1 - y0 + .30) * t, z + .20 - .22 * t), (x + .72, y0 + (y1 - y0 + .30) * t, z + .20 - .22 * t), .026, .026, 1.25)


def stairs(K):
    steps(K, 4.0, 6.0, 11, 12, 1, 2); steps(K, 14.0, 16.0, 11, 12, 1, 2); steps(K, 9.0, 11.0, 5, 6, 2, 3); steps(K, 9.0, 11.0, 16, 17, 0, 1)
    for x in (3.94, 6.06, 13.94, 16.06): cheek(K, x, 11, 12, 1)
    for x in (8.86, 11.14): cheek(K, x, 5, 6, 2, .24, True)
    ladder(K, 18, 12, 1, 2); ladder(K, 1, 6, 2, 3)


def cheek(K, x, z0, z1, y, w=.16, big=False):
    """Low wall beside a stair with a stone at its foot."""
    for s in (-1, 1): K.plate("trim", Frame((x + s * w / 2, 0, 0), (0, 0, -s)), np.array([(-z1 * 1.0, y), (-z0 * 1.0, y), (-z0, y + 1.16), (-z1, y + .22)]) * [s, 1], 0, PALE)
    K.beam("trim", (x, y + .22, z1 + .02), (x, y + 1.18, z0), w + .08, .07, PALE); h = .50 if big else .34; K.box("trim", (x, y + h / 2, z1 + .10), (w + .14, h, w + .14), PALE, bevel=.02); K.box("trim", (x, y + h + .03, z1 + .10), (w + .22, .07, w + .22), PALE, bevel=.022)
    if not big: K.rock((x, y + h + .14, z1 + .10), (.19, .19, .19), PALE, "trim", 2, .02)


# --- south front ------------------------------------------------------------------------------------------------------------------
def curtain(K, x0, x1, top, z=18.0, y0=WATER - 1.6, g=None, far=False, face=None):
    """The outer wall over the moat: battered foot, buttresses, loops, machicolated parapet."""
    fr = south(z); K.panel("block", fr, x0, x1, y0, -.10, 0, BLACK * .95, g, batter=.13); K.ledge("trim", [(x0, z), (x1, z)], -.12, STRING, (.09, .13), PALE, g, caps=False); K.panel("ashlar", fr, x0, x1, 0, top, 0, BLACK, g); n = max(1, int(round((x1 - x0) / 2.4))); p = (x1 - x0) / n
    out, h = .20, .36; corbels(K, fr, x0, x1, top - h, out, h, .42, .14, g); K.ledge("trim", [(x0, z + out), (x1, z + out)], top - .03, STRING, (.06, .10), PALE, g, caps=False); K.panel("ashlar", fr, x0, x1, top, top + .30, out, BLACK, g); merlons(K, fr, x0 + .05, x1 - .05, top + .30, out, h=.40, g=g); K.panel("ashlar", north(z + out - .26), -x1, -x0, top, top + .30, 0, BLACK, g); K.box("trim", ((x0 + x1) / 2, top + .31, z + out - .13), (x1 - x0, .04, .27), PALE, g=g, cut=1)
    for i in range(n + 1 if far else n):
        s = x0 + p * i + (0 if far else p / 2)
        if far or i % 2 == 0: buttress(K, fr, s, y0, top - .62, .62, .42, g, 2)
        slit(K, fr, min(s + p * .5, x1 - .3), top * .45, min(.7, top * .55), g, 0, .45)


def ore_ramp(K):
    """Tile r: the ramp of the ore bridge through a timbered gap in the wall, and the trestle over the moat."""
    n = 9
    for i in range(n): z = 18 - (i + .5) / n; y = (i + .5) / n; K.box("timber", (2.5, y - .05, z), (.98, .10, .125), vary(.92, .12), rx(45), .008, ga=0)
    for x, f in ((2.0, east), (3.0, west)): K.panel("ashlar", f(x), *((-18.2, -17) if x == 2 else (17, 18.2)), -2.6, 1.0, 0, BLACK)
    for x in (2.06, 2.94): K.beam("timber", (x, -.02, 18.10), (x, 1.95, 18.10), .16, .16, .7); K.box("iron", (x, 1.90, 18.10), (.20, .16, .20), .9)
    K.beam("timber", (1.86, 1.95, 18.10), (3.14, 1.95, 18.10), .20, .18, .75); K.beam("timber", (2.10, 1.45, 18.10), (2.42, 1.90, 18.10), .09, .09, .7); K.beam("timber", (2.90, 1.45, 18.10), (2.58, 1.90, 18.10), .09, .09, .7); lamp(K, south(18.2), 2.94, 1.62)
    for z in np.arange(18.04, 21.02, .152): K.box("timber", (2.5 + R.uniform(-.02, .02), -.045 + R.uniform(-.006, .006), z + .07), (.98, .07, .142), vary(.98, .14), ry(R.uniform(-1, 1)), .008, ga=0)
    for x in (2.09, 2.91): K.beam("timber", (x, -.15, 18), (x, -.15, 21.1), .11, .14, .7); K.beam("timber", (x, .06, 18.1), (x, .06, 21), .06, .08, .8)
    for z in (18.9, 20.1):
        for s in (-1, 1): K.beam("timber", (2.5 + s * .34, -.15, z), (2.5 + s * .62, -2.8, z), .13, .13, .62)
        K.beam("timber", (2.0, -.85, z), (3.0, -.85, z), .09, .10, .65); K.beam("timber", (2.1, -.2, z + .06), (2.95, -1.4, z + .06), .06, .07, .65); K.beam("timber", (1.85, -.20, z), (3.15, -.20, z), .12, .12, .7)
    rails(K, [(2.5, .012, 21.0), (2.5, .012, 18.0), (2.5, 1.012, 17.0), (2.5, 1.012, 13.9), (2.9, 1.012, 13.2), (3.9, 1.012, 12.62), (9.4, 1.012, 12.62)])


def rails(K, pts, gauge=.40):
    P = np.array(pts, float); d = unit(np.gradient(P, axis=0) * [1, 0, 1]); s = np.stack([-d[:, 2], 0 * d[:, 0], d[:, 0]], 1)
    for e in (-1, 1):
        q = P + s * e * gauge / 2 + UP * .035
        for a, b in zip(q, q[1:]): K.beam("iron", a, b, .035, .045, 1.35)
    for a, b in zip(P, P[1:]):
        L = np.linalg.norm(b - a)
        if a[2] > 17.5 or abs(a[1] - b[1]) > .1: continue
        v = (b - a) / L; w = np.array([-v[2], 0, v[0]])
        for t in np.arange(.15, L, .34): c = a + v * t; K.beam("timber", c - w * .31 - UP * .002, c + w * .31 - UP * .002, .10, .05, vary(.72, .1))


def gatehouse(K):
    """Rows 16-17: nine metres of wall round a five-metre gate, two towers of thirteen. The part above CUT can be opened."""
    K.g = "gate"; z = 18.22; fr = south(z); y0 = WATER - 1.8; cx = 10.0; gate = Hole(cx, 0, 2.56, 5.0, "pointed"); L, Rr = (5.45, 7.62), (12.46, 14.63); zt = 18.46; zb = 17.03; top = 7.35
    # centre
    K.panel("block", fr, L[1], Rr[0], y0, -.10, 0, BLACK * .95, batter=.10); K.wall("ashlar", fr, L[1], Rr[0], -.10, top, [gate], 0, BLACK, res=.25)
    for i, (gr, d, sz, dep) in enumerate(((.56, .0, (.24, .20), 0), (.30, -.10, (.22, .16), 0), (.06, -.22, (.20, .16), 0))):
        q = gate.grow(gr); K.sweep("trim", *K.around(q, fr, d, 13), ORDER, sz, PALE * (1.04 - .05 * i))
    K.reveal("trim", fr, gate, 0, -1.2, PALE * .82)
    # portcullis, half raised behind the bridge chains, and the iron door as a replaceable part
    zp = z - .46; q = fr
    for x in np.arange(cx - 1.20, cx + 1.21, .24): t = float(gate.top(x)) if abs(x - cx) < 1.27 else 0; K.beam("iron", (x, 2.55, zp), (x, t + .1, zp), .055, .035, 1.05, up=(0, 0, 1)); K.lathe("iron", (x, 2.34, zp), [(0, .004), (.21, .036)], 1.25, 6)
    for y in np.arange(2.70, 5.0, .24): w = 1.28 if y < gate.spring else max(0, np.sqrt(max(0, gate.r ** 2 - (y - gate.spring) ** 2)) - gate.r + 1.28); K.beam("iron", (cx - w, y, zp + .03), (cx + w, y, zp + .03), .035, .055, 1.05, up=(0, 0, 1)); [K.rock((x, y, zp + .055), (.05, .05, .03), 1.4, "iron", 1, .02) for x in np.arange(cx - 1.20, cx + 1.21, .24) if abs(x - cx) < w]
    g = slot("gate_door", (cx, 0, z - .74), "城門の大扉（幅2.6×高さ5.0×奥行0.3m・南が正面。落とし格子の奥）"); fd = south(z - .74); K.fill("plate", fd, gate, 0, 1.05, 0, g)
    K.beam("iron", fd(cx, 0, .03), fd(cx, 5.0, .03), .09, .06, 1.2, up=(0, 0, 1), g=g)
    for y in (.35, 1.25, 2.15, 3.05): K.beam("iron", fd(cx - 1.26, y, .03), fd(cx + 1.26, y, .03), .06, .15, 1.15, up=(0, 0, 1), g=g); [K.lathe("iron", fd(x, y, .06), [(0, .042), (.03, .03), (.045, .004)], 1.5, 8, rot=rx(90), g=g, cap=(False, False)) for x in np.arange(cx - 1.15, cx + 1.2, .23)]
    for s in (-1, 1): a = np.linspace(0, 2 * np.pi, 21); K.tube("iron", fd(cx + s * .30 + .13 * np.cos(a), 1.62 + .13 * np.sin(a), .10), .022, [2.4, 1.9, .9], 8, 0, g)
    # frieze, crest, machicolation, battlement
    K.ledge("trim", [(L[1], z), (Rr[0], z)], 5.95, STRING, (.12, .18), PALE, caps=False)
    for i in range(9): x = L[1] + (Rr[0] - L[1]) * (i + .5) / 9; h = Hole(x, 6.18, .34, .92, "pointed"); K.sweep("trim", *K.around(h, fr, 0, 7), STRING, (.06, .06), PALE); K.fill("trim", fr, h, .012, BLACK * .55); (ruler(K, fr(x, 6.20, .02), .42, None, 0, .92, False) if i not in (4,) else None)
    g = slot("gate_crest", (cx, 5.75, z + .16), "城門紋章（金床と三つの火・幅1.3×高さ1.5×厚み0.3m・南が正面）"); crest(K, south(z + .02), cx, 6.55, 1.25, g)
    corbels(K, fr, L[1] + .1, Rr[0] - .1, top, .34, .62, .52, .19); zz = z + .34; f2 = south(zz); K.ledge("trim", [(L[1], zz), (Rr[0], zz)], top + .60, STRING, (.08, .14), PALE, caps=False); K.panel("ashlar", f2, L[1], Rr[0], top + .62, top + 1.15, 0, BLACK); merlons(K, f2, L[1] + .1, Rr[0] - .1, top + 1.15, h=.56); K.panel("ashlar", north(zz - .28), -Rr[0], -L[1], top + .62, top + 1.15, 0, BLACK); K.panel("ashlar", north(zb), -Rr[0], -L[1], 1.0, top + .62, 0, BLACK); K.box("pave", ((L[1] + Rr[0]) / 2, top + .60, (zz + zb) / 2), (Rr[0] - L[1], .12, zz - zb), .85)
    for s in (cx - 2.02, cx + 2.02): lancet(K, fr, s, 3.55, .34, 1.35, .75, depth=.05, d=.03, order=.09, light=.0)
    # towers
    ty = 9.0
    for i, (a, b) in enumerate((L, Rr)):
        ff, fw = south(zt), west(a); K.panel("block", ff, a, b, y0, -.10, 0, BLACK * .95, batter=.12); K.panel("block", fw, zb, zt, y0, -.10, 0, BLACK * .95, batter=.12); K.ledge("trim", rect(a, b, zb, zt), -.12, PLINTH, (.14, .30), PALE, closed=True)
        c = (a + b) / 2; w1 = lancet(K, ff, c, 6.15, .52, 1.75, .85, light=1.0, depth=.24); w2 = lancet(K, fw, (zb + zt) / 2, 6.35, .42, 1.40, .8, depth=.24); niche = Hole(c, 1.35, .98, 2.85, "pointed"); shaft(K, a, b, zb, zt, -.10, ty, holes=dict(S=[], W=[])) if False else None
        K.wall("ashlar", ff, a, b, -.10, 5.2, [niche], 0, BLACK, res=.25); K.wall("ashlar", ff, a, b, 5.2, ty, [w1], 0, BLACK, res=.25); K.wall("ashlar", fw, zb, zt, -.10, 5.2, (), 0, BLACK, res=.25); K.wall("ashlar", fw, zb, zt, 5.2, ty, [w2], 0, BLACK, res=.25); K.panel("ashlar", east(b), -zt, -zb, -.10, ty, 0, BLACK, res=.5); K.panel("ashlar", north(zb), -b, -a, 1.0, ty, 0, BLACK, res=.5)
        K.reveal("trim", ff, niche, 0, -.42, PALE * .85); K.fill("trim", ff, niche, -.42, BLACK * .7); K.sweep("trim", *K.around(niche, ff, 0, 9), ORDER, (.17, .11), PALE); K.box("trim", ff(c, 1.22, .10), (1.36, .22, .46), PALE, bevel=.03); corbels(K, ff, c - .52, c + .52, .82, .28, .30, .35, .14); ruler(K, ff(c, 1.36, -.17), 1.26, None, 0, .80, False)
        for x, sx in ((a, 1), (b, -1)): quoins(K, x, zt, sx, -1, .25, ty - .1)
        quoins(K, a, zb, 1, 1, .25, ty - .1); K.ledge("trim", rect(a, b, zb, zt), 5.12, STRING, (.10, .16), PALE, closed=True); K.ledge("trim", rect(a, b, zb, zt), ty - .20, CORNICE, (.16, .22), PALE, closed=True)
        slit(K, fw, (zb + zt) / 2, 3.1, .95, None, 0, .6); hoarding(K, a, b, zb, zt, ty + .02, 1.45, .40, None, 2.7)
    banner(K, south(zt), 5.665, 5.0, .30, 2.9, .17, crest=False, g="gatecloth"); banner(K, south(zt), 14.415, 5.0, .30, 2.9, .17, crest=False, g="gatecloth")
    for x in (cx - 1.98, cx + 1.98): lamp(K, fr, x, 2.55, d=.02)
    # chain holes with lion-mouth plates
    PIVOTS["chain_top"] = [[8.42, 4.55, z + .14], [11.58, 4.55, z + .14]]
    for x in (8.42, 11.58): K.box("iron", (x, 4.55, z + .05), (.34, .40, .12), 1.0, bevel=.03); K.lathe("iron", (x, 4.55, z + .10), [(0, .15), (.05, .13), (.06, .07)], 1.2, 14, rot=rx(90))
    # row 16: walls beside the stair behind the gate
    K.g = "world"
    for a, b in ((8.0, 8.80), (11.2, 12.0)):
        if a < 9: K.box("ashlar", ((a + b) / 2, 1.0, 16.5), (b - a, 2.0, 1.0), BLACK, bevel=.02, cut=.3); K.box("trim", ((a + b) / 2, 2.03, 16.5), (b - a + .10, .10, 1.08), PALE, bevel=.02, cut=.4)
    K.panel("ashlar", west(11.0), 16, 17, 0, 1.0, 0, BLACK)
    # what is seen when the gatehouse is opened: the cut through its walls
    K.g = "gatecap"
    for a, b, c, d in ((L[0], L[1], zb, zt), (Rr[0], Rr[1], zb, zt), (L[1], cx - 1.28, zb, z), (cx + 1.28, Rr[0], zb, z)): X, Z = np.meshgrid(np.linspace(a, b, 5), np.linspace(c, d, 4)); K.grid("rubble", np.stack([X, 0 * X + CUT - .004, Z], -1), np.stack([X, Z], -1), .50, 0, None, n=np.broadcast_to(UP, X.shape + (3,)))
    K.g = "world"; tall("gate", 5.05, CUT, 16.6, 15.0, 13.0, 18.9)


def drawbridge(K):
    PIVOTS["bridge"] = [10.0, -.05, 18.26]; g = "bridge"
    for z in np.arange(18.28, 21.02, .152): K.box("timber", (10.0, -.045 + R.uniform(-.005, .005), z + .07), (2.28, .09, .144), vary(1.0, .14), None, .009, g=g, ga=0, cut=.4)
    for x in (9.18, 10.82): K.beam("iron", (x, .004, 18.28), (x, .004, 21.02), .11, .016, 1.1, g=g); [K.lathe("iron", (x, .010, z), [(0, .022), (.010, .016), (.016, .003)], 1.6, 8, cap=(False, False), g=g) for z in np.arange(18.35, 21.0, .152)]
    for x in (8.84, 11.16): K.beam("timber", (x, .015, 18.28), (x, .015, 21.02), .12, .20, .72, g=g); [K.box("iron", (x, .02, z), (.15, .23, .10), 1.1, None, .008, g=g) for z in (18.5, 19.6, 20.75)]; K.lathe("iron", (x, .12, 20.75), [(-.02, .06), (.05, .05), (.09, .02)], 1.5, 10, g=g)
    for x in (9.2, 10.0, 10.8): K.beam("timber", (x, -.18, 18.3), (x, -.18, 20.95), .14, .16, .6, g=g)
    for z in (18.6, 19.7, 20.8): K.beam("iron", (8.8, -.13, z), (11.2, -.13, z), .09, .04, 1, g=g)
    PIVOTS["chain_low"] = [[8.84, .14, 20.75], [11.16, .14, 20.75]]
    for x0, x1 in ((8.3, 8.72), (11.28, 11.7)): K.box("trim", ((x0 + x1) / 2, .10, 21.22), (.42, .42, .42), PALE, bevel=.025); K.box("trim", ((x0 + x1) / 2, .33, 21.22), (.50, .08, .50), PALE, bevel=.02); f = brazier(K, ((x0 + x1) / 2, .36, 21.22), .42, None, .78); flame(f, .32, .62); fire(f + UP * .22, 2.0, 7.5)


def bank(K):
    """South bank of the moat."""
    for a, b in ((-1.7, 2.0), (3.0, 8.72), (11.28, 48)):
        n = max(1, int(round((b - a) / .62)))
        for i in range(n): p = (b - a) / n; K.box("trim", (a + p * (i + .5), -.02 + R.uniform(-.008, .008), 21.14), (p - .01, .13, .30), vary(PALE * .92, .08), None, .022)
    K.panel("rubble", north(21.0), -48, 1.7, WATER - 1.6, 0, 0, BLACK * .8, res=.8); K.box("rubble", (10, -.5, 21.15), (2.6, 1.0, .3), .8)


def spout(K, y=.86):
    """Where the iron leaves the wall: a cast mouth between gate and tower."""
    c = np.array([12.05, y, 18.22]); K.g = "world"; K.box("iron", c + [0, .12, .04], (.62, .72, .16), .95, bevel=.05); K.box("iron", c + [0, .52, .06], (.74, .12, .22), 1.1, bevel=.03)
    for s in (-1, 1): K.box("iron", c + [s * .24, .06, .30], (.08, .26, .62), 1.05, rx(8), .02); K.tube("iron", [c + [s * .24, .34, .16], c + [s * .34, .52, .26], c + [s * .30, .72, .20]], [.06, .045, .008], 1.2, 8); K.rock(c + [s * .17, .38, .15], (.10, .08, .07), HOT, "glow", 1, .02, mask=.35)
    K.box("iron", c + [0, -.07, .30], (.54, .08, .66), 1.0, rx(8), .02); K.box("glow", c + [0, .10, .13], (.34, .22, .02), HOT, mask=.22); PIVOTS["lip"] = [12.05, y - .04, 18.86]


# --- the west side: bastions, wall and gorge -----------------------------------------------------------------------------------------
def cliff_x(z, y): """East bank of the gorge: how far the rock stands out below the wall."""; return -1.0 - .16 * np.clip(-y - 3, 0, 12) - 1.3 * (fbm(np.stack([0 * z, y * .35, z * .30], -1), 4, 3) - .4)


def west_side(K):
    xw = -.50; fr = west(xw); K.g = "world"; spans = [(-46.0, -27.0, 3.0), (-27.0, -6.0, 3.0), (-6.0, 6.0, 3.0), (6.0, 12.0, 2.0), (12.0, 17.6, 1.0)]; low = -7.0
    for a, b, top in spans:
        n = max(1, int(round((b - a) / 3.0))); p = (b - a) / n; hs = [Hole(a + p * (i + .5), -4.6, p * .54, top + 3.4, "round") for i in range(n)]; K.wall("ashlar", fr, a, b, low, top, hs, 0, BLACK)
        for h in hs:
            K.reveal("trim", fr, h, 0, -.42, PALE * .8); K.fill("block", fr, h, -.42, BLACK * .75); K.sweep("trim", *K.around(h, fr, 0, 9), ORDER, (.24, .14), PALE * .95)
            fi = Frame(fr(0, 0, -.42), fr.r); lancet(K, fi, h.c, -2.6, .42, 1.3, .6, depth=.02, d=.03, order=.09); slit(K, fi, h.c, -.35, .7, None, .0, .5) if top > 1.5 else None
        for i in range(n + 1): s = a + p * i; buttress(K, fr, min(max(s, a + .36), b - .36), low, top - .7, .72, .85, None, 4)
        K.ledge("trim", [(xw, a), (xw, b)], top - .44, STRING, (.10, .16), PALE, caps=False); corbels(K, fr, a, b, top - .30, .20, .32, .42, .14); K.ledge("trim", [(xw - .20, a), (xw - .20, b)], top - .02, STRING, (.06, .10), PALE); K.panel("ashlar", fr, a, b, top, top + .26, .20, BLACK); merlons(K, fr, a + .05, b - .05, top + .26, .20, h=.36); K.panel("ashlar", east(xw + .06), -b, -a, top, top + .26, 0, BLACK); K.box("trim", (xw - .07, top + .27, (a + b) / 2), (.28, .04, b - a), PALE, cut=1); X, Z = np.meshgrid([xw + .06, -.2, .02], np.arange(a, b + .01, .5)); K.grid("pave", np.stack([X, 0 * X + top, Z], -1), np.stack([X, Z], -1), .85, 0, n=np.broadcast_to(UP, X.shape + (3,)))
    for z, y0, y1 in ((6.0, 2, 3), (12.0, 1, 2)): K.panel("ashlar", south(z), xw - .2, 0, y0, y1 + .26, 0, BLACK)
    K.ledge("trim", [(xw, -46), (xw, 17.6)], low + .1, PLINTH, (.45, .6), PALE * .9, caps=False)
    # rock under the wall
    Z, Y = np.meshgrid(np.arange(-46, 20.01, .55), np.linspace(-6.6, DEEP - 1.5, 17)); X = cliff_x(Z, Y); P = np.stack([X, Y, Z], -1); K.grid("rock", P, np.stack([Z, -Y], -1) * .8, .95, 0, flip=True)
    if True: Zt, Xt = np.meshgrid(np.arange(-46, 20.01, 1.1), np.linspace(0, 1, 3), indexing="ij"); a = cliff_x(Zt, 0 * Zt - 6.6); K.grid("moor", np.stack([a + (xw + .3 - a) * Xt, 0 * Zt - 6.6 + .25 * Xt, Zt], -1), np.stack([Xt * 2, Zt], -1), .9, 0, n=np.broadcast_to(UP, Zt.shape + (3,)))
    bastion(K, -2.15, 16.6, 2.0, 1.0); bastion(K, -2.0, 4.6, 1.85, 3.0); 
    for z, y in ((9.0, .4), (13.6, -.4), (1.6, .9)):                                     # drains that stain the wall and feed the gorge
        K.box("trim", (xw - .30, y, z), (.60, .16, .30), PALE, bevel=.03); K.box("iron", (xw - .62, y, z), (.10, .22, .26), .9, bevel=.02)
    # sentry box on tile H and the turret on tile T
    for x0, z0, y, h in ((.12, 6.12, 2.0, 1.15),): watch(K, x0, z0, y, h)
    K.box("ashlar", (.5, 3.17, 5.5), (.96, .34, .96), BLACK, bevel=.02, cut=.3); K.box("trim", (.5, 3.37, 5.5), (1.06, .08, 1.06), PALE, bevel=.02); f = brazier(K, (.5, 3.41, 5.5), .62, None, .8); flame(f, .34, .62); fire(f + UP * .25, 1.7, 6.5)


def watch(K, x0, z0, y, h):
    x1, z1 = x0 + .76, z0 + .76; o = [Hole((x0 + x1) / 2, y + .05, .34, .78, "round")]; w = [Hole((z0 + z1) / 2, y + .45, .20, .42, "round")]; shaft(K, x0, x1, z0, z1, y, y + h, holes=dict(S=o, W=w), res=.2); K.fill("slag", south(z1), o[0], -.12, .3); K.fill("glow", west(x0), w[0], -.06, AMBER, .7)
    for q, f in ((o[0], south(z1)), (w[0], west(x0))): K.reveal("trim", f, q, 0, -.12, PALE * .8); K.sweep("trim", *K.around(q, f, 0, 7), STRING, (.06, .05), PALE)
    K.ledge("trim", rect(x0, x1, z0, z1), y + h - .10, CORNICE, (.12, .12), PALE, closed=True); t = hip(K, x0, x1, z0, z1, y + h, .85, .16); finial(K, t[0], .5)


def bastion(K, x, z, r, top):
    drum(K, x, z, [(DEEP - 2, r + 1.7), (-6.0, r + .75), (-5.6, r + .55)], 28, "block", tint=BLACK * .92); K.lathe("trim", (x, -5.7, z), [(0, r + .56), (.08, r + .66), (.24, r + .66), (.36, r + .30)], PALE, 28, cap=(False, False)); drum(K, x, z, [(-5.5, r + .28), (-1.4, r), (top - .5, r)], 28); K.lathe("trim", (x, -1.5, z), [(0, r), (.05, r + .10), (.17, r + .10), (.24, r)], PALE, 28, cap=(False, False)); ringed(K, x, z, r, top - .56, .30, .56, .28, mer=.36)
    for k in range(5): a = np.radians(100 + 38 * k); o = np.array([np.cos(a), 0, np.sin(a)]); f = Frame(np.array([x, 0, z]) + o * (r + .0), np.cross(UP, o)); slit(K, f, 0, -.35, .8, None, .0, .55); f2 = Frame(np.array([x, 0, z]) + o * (r + .13), np.cross(UP, o)); lancet(K, f2, 0, -3.6, .36, 1.05, .6, depth=.03, d=.05, order=.08)
    f = brazier(K, (x, top + .10, z), 1.0, None, 1.25); flame(f, .50, .95); fire(f + UP * .3, 2.6, 8.0); post_banner(K, (x - .2, top + .1, z - r * .62), 3.6)


def post_banner(K, c, h=3.4, w=.62, L=1.7, g=None):
    c = np.asarray(c, float); K.lathe("timber", c, [(0, .05), (h, .03)], .7, 8); K.lathe("iron", c + UP * h, [(0, .05), (.06, .07), (.30, .003)], [1.8, 1.4, .7], 8); banner(K, south(c[2] + .02, c[0]), .0, c[1] + h - .16, w, L, .05)


# --- east wall, corner tower --------------------------------------------------------------------------------------------------------------
def east_side(K):
    fr = west(20.0); K.g = "world"
    for a, b, y, top in ((-6.0, 6.0, 3.0, 8.6), (6.0, 12.0, 2.0, 7.4), (12.0, 17.0, 1.0, 6.2)):
        n = max(1, int(round((b - a) / 2.0))); p = (b - a) / n; hs = [Hole(a + p * (i + .5), y + .55, p * .50, top - y - 2.0, "pointed") for i in range(n)]; K.wall("ashlar", fr, a, b, y, top, hs, 0, BLACK)
        for i, h in enumerate(hs):
            K.reveal("trim", fr, h, 0, -.34, PALE * .82); K.sweep("trim", *K.around(h, fr, 0, 9), ORDER, (.17, .11), PALE)
            if i % 2 == 0: K.fill("glow", fr, h, -.34, AMBER, .62); fire(fr(h.c, h.y + 1.6, .5), .9, 4.5, .3); [K.beam("trim", fr(h.c + e * h.w / 6, h.y, -.28), fr(h.c + e * h.w / 6, h.top(h.c + e * h.w / 6), -.28), .06, .06, .8, up=fr.out) for e in (-1, 1)]; [K.beam("iron", fr(h.c - h.w / 2, yy, -.30), fr(h.c + h.w / 2, yy, -.30), .02, .025, .8, up=fr.out) for yy in np.arange(h.y + .4, h.spring, .4)]
            else: K.fill("rubble", fr, h, -.34, BLACK * .7); banner(K, Frame(fr(0, 0, -.30), fr.r), h.c, h.y + h.h - .55, .62, 2.3)
        for i in range(n + 1): s = a + p * i; buttress(K, fr, min(max(s, a + .2), b - .2), y, top - .8, .36, .32, None, 3)
        K.ledge("trim", [(20.0, a), (20.0, b)], y, PLINTH, (.10, .22), PALE, caps=False); K.ledge("trim", [(20.0, a), (20.0, b)], top - .72, STRING, (.10, .15), PALE, caps=False); corbels(K, fr, a, b, top - .50, .28, .50, .50, .17); K.ledge("trim", [(19.72, a), (19.72, b)], top - .02, STRING, (.06, .12), PALE); K.panel("ashlar", fr, a, b, top, top + .4, .28, BLACK); merlons(K, fr, a + .05, b - .05, top + .4, .28); X, Z = np.meshgrid([19.75, 20.7, 21.6], np.arange(a, b + .1, 1.0)); K.grid("pave", np.stack([X, 0 * X + top, Z], -1), np.stack([X, Z], -1), .8, 0, n=np.broadcast_to(UP, X.shape + (3,))); K.panel("ashlar", east(21.6), -b, -a, 0, top + .4, 0, BLACK, res=1.2)
        K.panel("ashlar", south(b), 19.72, 21.6, y - .5, top + .8, 0, BLACK, res=.5)
    # corner tower over the moat
    x, z, r = 22.05, 17.5, 2.05; drum(K, x, z, [(WATER - 1.8, r + .75), (-.05, r + .28)], 28, "block", tint=BLACK * .95); K.lathe("trim", (x, -.10, z), [(0, r + .30), (.06, r + .42), (.24, r + .42), (.42, r + .05)], PALE, 28, cap=(False, False)); drum(K, x, z, [(.2, r + .05), (8.4, r)], 28); ringed(K, x, z, r, 8.4, .36, .70, .45, floor=True)
    for y in (3.0, 6.1): K.lathe("trim", (x, y, z), [(0, r + .02), (.05, r + .13), (.16, r + .13), (.24, r + .02)], PALE, 28, cap=(False, False))
    for k in range(5):
        a = np.radians(75 + 36 * k); o = np.array([np.cos(a), 0, np.sin(a)]); f = Frame(np.array([x, 0, z]) + o * (r + .04), np.cross(UP, o))
        if k % 2 == 0: lancet(K, f, 0, 6.7, .44, 1.2, .85, depth=.02, d=.03, order=.09); lancet(K, f, 0, 3.6, .42, 1.6, .8, depth=.02, d=.03, order=.09)
        else: slit(K, f, 0, 1.7, .9, None, 0, .6); slit(K, f, 0, 4.8, .8, None, 0, .6)
    drum(K, x, z, [(9.2, r * .72), (10.9, r * .72)], 20); K.lathe("slate", (x, 10.8, z), [(0, r * .72 + .34), (.5, r * .66), (1.8, r * .40), (3.9, .03)], 1.0, 20, cap=(True, False)); finial(K, (x, 14.6, z), 1.2, None, True)
    for a in (120, 200): o = np.array([np.cos(np.radians(a)), 0, np.sin(np.radians(a))]); f = Frame(np.array([x, 0, z]) + o * (r * .72), np.cross(UP, o)); lancet(K, f, 0, 9.75, .30, .75, .9, depth=.02, d=.03, order=.07)
    banner(K, Frame(np.array([x, 0, z]) + np.array([-.42, 0, .907]) * (r + .06), np.cross(UP, [-.42, 0, .907])), 0, 5.7, .85, 2.5, .22); K.box("ashlar", (19.5, 1.0, 17.5), (1.0, 2.0, 1.0), BLACK, cut=.3); K.box("trim", (19.5, 2.04, 17.5), (1.1, .10, 1.1), PALE)
    # tile T (19,5) and H (19,6): the tower that carries the great pipe
    x0, x1, z0, z1 = 19.04, 21.9, 4.2, 6.96; h1 = lancet(K, south(z1), 20.4, 6.0, .62, 2.0, .85, light=1.2, depth=.24); h2 = lancet(K, west(x0), 5.55, 6.2, .56, 1.9, .85, light=1.2, depth=.24); shaft(K, x0, x1, 5.02, z1, 2.0, 9.6, holes=dict(S=[h1], W=[h2])); K.ledge("trim", rect(x0, x1, 5.02, z1), 5.3, STRING, (.10, .16), PALE, closed=True)
    for a, b in ((x0, z1), (x0, 5.02)): quoins(K, a, b, 1, -1 if b == z1 else 1, 2.1, 9.5)
    hoarding(K, x0, x1, 5.02, z1, 9.62, 1.4, .40, None, 2.6, .8); tall("east", 19.0, 2, 4.9, 21.9, 12, 7.0)


# --- the citadel --------------------------------------------------------------------------------------------------------------------------
def citadel(K):
    K.g = "world"; z = .92; fr = south(z); top = 10.6
    for a, b, side in ((-.5, 5.6, 0), (14.4, 20.0, 1)):
        n = 3; p = (b - a) / n; hs = []
        for i in range(n): hs.append(lancet(K, fr, a + p * (i + .5), 4.55, .92, 3.7, .80, depth=.34, light=1.5, order=.18))
        K.wall("ashlar", fr, a, b, 3, top, hs, 0, BLACK)
        for i in range(n + 1): buttress(K, fr, min(max(a + p * i, a + .3), b - .3), 3, top - 1.0, .50, .52, None, 4)
        K.ledge("trim", [(a, z), (b, z)], 3, PLINTH, (.12, .30), PALE, caps=False); K.ledge("trim", [(a, z), (b, z)], top - .95, STRING, (.12, .18), PALE, caps=False); corbels(K, fr, a, b, top - .62, .34, .62, .52, .19); K.ledge("trim", [(a, z + .34), (b, z + .34)], top - .03, STRING, (.08, .14), PALE); K.panel("ashlar", fr, a, b, top, top + .5, .34, BLACK); merlons(K, fr, a + .05, b - .05, top + .5, .34, h=.56)
        for i in range(n): banner(K, fr, a + p * (i + .5) + p * .36, 7.6, .52, 2.9, .10) if i < n - 1 else None
        gable(K, a, b, z - 7.5, z - .5, top + .1, 3.4, "x", .0, tint=1.0)
    # gate towers of the keep
    for a, b in ((5.6, 7.7), (12.3, 14.4)):
        zt = 1.0 - .02; ty = 17.0; f = south(zt); c = (a + b) / 2; hs = [lancet(K, f, c, y, .50, h, .85, depth=.26, light=e) for y, h, e in ((5.0, 1.9, .8), (8.6, 2.2, 0), (12.6, 2.6, 0))]; w = [lancet(K, west(a), -.2, y, .44, h, .85, depth=.26) for y, h in ((12.4, 2.4),)]
        ys = [3, 7.6, 11.8, ty]
        for i in range(3): K.wall("ashlar", f, a, b, ys[i], ys[i + 1], [hs[i]], 0, BLACK); K.wall("ashlar", west(a), -1.6, zt, ys[i], ys[i + 1], w if i == 2 else (), 0, BLACK); K.panel("ashlar", east(b), -zt, 1.6, ys[i], ys[i + 1], 0, BLACK, res=.8); K.ledge("trim", rect(a, b, -1.6, zt), ys[i + 1] - .2, STRING, (.12, .18), PALE, closed=True)
        for x, sx in ((a, 1), (b, -1)): quoins(K, x, zt, sx, -1, 3.2, ty, h=.32)
        K.ledge("trim", rect(a, b, -1.6, zt), 3, PLINTH, (.12, .34), PALE, closed=True); crown(K, a, b, -1.6, zt, ty, .34, .7, floor=False); K.lathe("slate", (c, ty + 1.2, -.3), [(0, 1.5), (.5, 1.15), (2.4, .62), (6.0, .03)], 1.0, 8, flat=True, phase=np.pi / 8, cap=(True, False)); finial(K, (c, ty + 7.1, -.3), 1.6, None, True)
    # the porch
    zp = .06; f = south(zp); door = Hole(10, 3, 2.3, 4.6, "pointed"); K.wall("ashlar", f, 7.7, 12.3, 3, 8.4, [door], 0, BLACK, res=.25); rose = Hole(10, 9.3, 2.6, 2.6, "round"); K.wall("ashlar", f, 7.7, 12.3, 8.4, 14.6, [Hole(10, 8.95, 2.5, 4.6, "pointed")], 0, BLACK, res=.25); lancet(K, f, 10, 8.95, 2.5, 4.6, .85, depth=.36, order=.26, light=2.6)
    for i, (gr, d) in enumerate(((.62, 0), (.36, -.12), (.10, -.24))): K.sweep("trim", *K.around(door.grow(gr), f, d, 13), ORDER, (.24, .18), PALE)
    K.reveal("trim", f, door, 0, -.7, PALE * .8); K.fill("plate", f, door, -.7, .9); K.beam("iron", (10, 3, zp - .66), (10, 7.6, zp - .66), .10, .06, 1.2, up=(0, 0, 1)); K.ledge("trim", [(7.7, zp), (12.3, zp)], 8.25, CORNICE, (.22, .26), PALE, caps=False); K.ledge("trim", [(7.7, zp), (12.3, zp)], 14.4, CORNICE, (.26, .34), PALE, caps=False); K.plate("ashlar", f, [(7.5, 14.7), (12.5, 14.7), (10, 18.2)], .0, BLACK, .05); [K.beam("trim", (10 + s * 2.7, 14.6, zp + .10), (10, 18.4, zp + .10), .34, .22, PALE) for s in (-1, 1)]; crest(K, f, 10, 16.0, 1.5, None, .10); gable(K, 7.7, 12.3, -9, zp - .1, 14.7, 3.4, "z", .1, ends=False)
    for x in (8.35, 11.65): banner(K, f, x, 7.7, .60, 3.4, .10); lamp(K, f, x, 4.2, d=.03)
    g = slot("emperor_statue", (10, 3.0, .56), "皇帝の石像（顔は兜・幅1.2×奥行0.8×台座込み高さ3.0m・南向き）"); emperor(K, (10, 3.0, .56), g, 1.05)
    # keep behind, only its upper storeys are seen
    x0, x1, z0, z1 = 5.0, 15.0, -19, -10; f = south(z1); hs = [lancet(K, f, x, 17.0, 1.0, 4.4, .75, depth=.4, order=.2) for x in (6.6, 9, 11, 13.4)]; hw = [lancet(K, west(x0), s, 17.0, 1.0, 4.4, .75, depth=.4, order=.2) for s in (-16.5, -14, -11.6)]; shaft(K, x0, x1, z0, z1, 8, 25, holes=dict(S=hs, W=hw), res=.7)
    for x, s in ((x0, 1), (x1, -1)): quoins(K, x, z1, s, -1, 10, 25, h=.45, a=.7, b=.45)
    K.ledge("trim", rect(x0, x1, z0, z1), 23.4, CORNICE, (.4, .5), PALE, closed=True); crown(K, x0, x1, z0, z1, 25, .5, 1.0, None, .6, .7); hip(K, x0 + .8, x1 - .8, z0 + .8, z1 - .8, 26.2, 5.5, .2, None, 1.0, 4.5)
    for x, zz, r, h in ((3.8, -9.0, 1.7, 27), (16.2, -9.0, 1.7, 27), (-3.2, -6.5, 1.8, 15), (23, -7, 2.0, 18)):
        drum(K, x, zz, [(-15 if x < 0 else 3, r + .35), (6, r), (h, r)], 22); ringed(K, x, zz, r, h, .36, .8, .5, seg=22); K.lathe("slate", (x, h + 1.3, zz), [(0, r * .95), (.5, r * .82), (2.2, r * .42), (5.4, .03)], 1.0, 18, cap=(True, False)); finial(K, (x, h + 6.6, zz), 1.6, None, True)
        for y in np.arange(5, h - 1.5, 3.4):
            for a in (100, 150, 205): o = np.array([np.cos(np.radians(a + y * 9 % 40)), 0, np.sin(np.radians(a + y * 9 % 40))]); fq = Frame(np.array([x, 0, zz]) + o * (r + .06), np.cross(UP, o)); lancet(K, fq, 0, y, .40, 1.2, .8, depth=.02, d=.03, order=.09, bars=False) if R.random() < .65 else None
    tall("keep", 5.0, 3, -20, 15, 30, .9)


# --- furnace, runner, winch ---------------------------------------------------------------------------------------------------------------
def runner(K):
    """Cast-iron channel let into the paving along the tiles m, then the basin of tile (11,16) and the mouth in the wall."""
    y = 1.0; line = [(15.15, y + .08, 13.5), (14.7, y - .03, 13.5), (11.5, y - .055, 13.5), (11.5, y - .085, 16.05), (11.62, y - .10, 16.55), (12.05, y - .12, 17.1), (12.05, y - .13, 18.24), (12.05, y - .19, 18.80)]; POUR.extend(line)
    for x, z in ((11, 13), (12, 13), (13, 13), (14, 13), (11, 14), (11, 15)):
        q = [(x, x + 1, z, z + .16), (x, x + 1, z + .84, z + 1)] if z == 13 and x > 11 else ([(x, x + .16, z, z + 1), (x + .84, x + 1, z, z + 1)] if z > 13 else [(x, x + .16, z, z + 1), (x + .16, x + 1, z, z + .16), (x + .84, x + 1, z + .84, z + 1)])
        for a, b, c, d in q: flat(K, a, b, c, d, y, "pave", .80, 3)
    def bar(a, b, w=.10, h=.16, o=0.0): K.beam("iron", (a[0], y - .055 + o, a[1]), (b[0], y - .055 + o, b[1]), w, h, 1.15)
    bar((11.21, 13.21), (15.0, 13.21)); bar((11.79, 13.79), (15.0, 13.79)); bar((11.21, 13.16), (11.21, 16.1)); bar((11.79, 13.74), (11.79, 16.1))
    for x0, x1, z0, z1 in ((11.2, 15.05, 13.2, 13.8), (11.2, 11.8, 13.2, 16.1)): X, Z = np.meshgrid(np.linspace(x0, x1, max(2, int((x1 - x0) / .25))), np.linspace(z0, z1, max(2, int((z1 - z0) / .25)))); K.grid("slag", np.stack([X, 0 * X + y - .115, Z], -1), np.stack([X, Z], -1), .9, 0, n=np.broadcast_to(UP, X.shape + (3,)))
    for x in np.arange(12.1, 14.9, .55): K.beam("iron", (x, y + .035, 13.16), (x, y + .035, 13.84), .05, .03, 1.2)
    for z in np.arange(14.1, 16.0, .55): K.beam("iron", (11.16, y + .035, z), (11.84, y + .035, z), .05, .03, 1.2)
    for p in ((11.0, 16.0), (12.0, 16.0)): K.box("ashlar", (p[0] + (.09 if p[0] < 11.5 else -.09), 1.18, 16.5), (.18, 1.9, 1.0), BLACK, bevel=.02, cut=.3); K.box("trim", (p[0] + (.09 if p[0] < 11.5 else -.09), 2.16, 16.5), (.26, .09, 1.06), PALE, bevel=.02)
    K.box("iron", (11.5, 1.62, 16.92), (.66, 1.1, .12), 1.0, bevel=.02); K.box("slag", (11.5, .82, 16.5), (.66, .10, 1.0), .9); K.beam("iron", (11.15, 1.30, 16.05), (11.85, 1.30, 16.05), .07, .10, 1.2)


def furnace(K):
    """Tiles E: the blast furnace, eight metres of brick in iron hoops, with hoist, blast main and engine house."""
    x0, x1, z0, z1, y0 = 15.10, 17.20, 13.06, 14.94, 1.0; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; g = slot("furnace_core", (cx, y0, cz), "溶鉱炉コア（幅2.1×奥行1.9×高さ8.4m・湯口は西面の北寄り、床から0〜1.2m）"); K.g = g; P = [(y0, 0.0), (y0 + 2.4, .07), (y0 + 4.6, .30), (y0 + 6.6, .42)]; tap = lambda y: float(np.interp(y, [p[0] for p in P], [p[1] for p in P]))
    hx, hz = (x1 - x0) / 2, (z1 - z0) / 2; mouth = Hole(13.5, y0, .84, 1.08, "round"); stoke = Hole(cx, y0, .84, 1.05, "round")
    for (ya, ta), (yb, tb) in zip(P, P[1:]):
        for fr, half, hw, hl in ((west(x0, cz), hz, hx, mouth), (south(z1, cx), hx, hz, stoke), (east(x1, cz), hz, hx, None), (north(z0, cx), hx, hz, None)):
            if ya == y0 and hl is not None:
                o = 0 if fr.out[2] > .5 else cz; off = Hole(hl.c - (cx if fr.out[2] > .5 else cz), hl.y, hl.w, hl.h, "round"); K.wall("brick", fr, -half + .0, half - .0, ya, yb, [off], 0, .98, res=.22); K.reveal("trim", fr, off, .05, -.35, .6, None, True); K.sweep("trim", *K.around(off, fr, .0, 9), ORDER, (.17, .16), .72); K.fill("glow", fr, off, -.30, HOT, 1.0 if hl is mouth else .75); continue
            m, n = max(2, int((yb - ya) / .25)), 9; t = np.linspace(0, 1, m + 1)[:, None]; s = np.linspace(-1, 1, n)[None]; k = ta + (tb - ta) * t; G = fr(s * (half - k), ya + (yb - ya) * t, -k); K.grid("brick", G, np.stack([np.broadcast_to(s * half, G.shape[:2]), np.broadcast_to(-(ya + (yb - ya) * t), G.shape[:2])], -1), .98 - .05 * np.broadcast_to(t, G.shape[:2])[..., None] * np.ones(3), 0, n=np.broadcast_to(fr.out, G.shape))
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(22): y = y0 + 6.6 * (i + .5) / 22; k = tap(y); a, b = (.34, .22) if i % 2 else (.22, .34); K.box("block", (cx + sx * (hx - k - a / 2 + .05), y, cz + sz * (hz - k - b / 2 + .05)), (a, .288, b), vary(BLACK * .95, .08), None, .02)
    for y in (1.45, 2.35, 3.2, 4.0, 4.8, 5.6, 6.3):
        k = tap(y0 + y); a, b = hx - k + .07, hz - k + .07; q = [(-a, -b), (-a, b), (a, b), (a, -b)]
        for i in range(4): p, r = q[i], q[(i + 1) % 4]; K.beam("iron", (cx + p[0], y0 + y, cz + p[1]), (cx + r[0], y0 + y, cz + r[1]), .05, .13, 1.1)
        for s in np.linspace(-.8, .8, 6): K.lathe("iron", (cx - a - .02, y0 + y, cz + s * b), [(0, .035), (.02, .028), (.035, .003)], 1.5, 8, rot=rz(90), cap=(False, False)); K.lathe("iron", (cx + s * a, y0 + y, cz + b + .02), [(0, .035), (.02, .028), (.035, .003)], 1.5, 8, rot=rx(90), cap=(False, False))
    yt = y0 + 6.6; k = tap(yt); a, b = hx - k, hz - k; K.box("trim", (cx, yt + .06, cz), (a * 2 + .30, .20, b * 2 + .30), PALE * .7, bevel=.03); K.lathe("plate", (cx, yt + .15, cz), [(0, .66), (.12, .74), (.55, .74), (.62, .82), (.78, .82), (.80, .64), (.45, .58)], 1.0, 24, cap=(False, False)); K.lathe("glow", (cx, yt + .60, cz), [(0, .58), (.05, .3), (.06, .02)], HOT, 20, mask=.95, cap=(False, False)); f = np.array([cx, yt + .75, cz]); flame(f, .95, 1.5); fire(f + UP * .7, 6.0, 13, .3); SMOKES.append((f + UP * 1.2, 1.5, .9))
    # walkway round the throat
    yw = y0 + 5.25; k = tap(yw); a, b = hx - k + .55, hz - k + .55
    for x_, z_, w, d in ((cx - a + .25, cz, .5, 2 * b), (cx, cz + b - .25, 2 * a, .5)): K.box("plate", (x_, yw, z_), (w, .05, d), 1.0, bevel=.008)
    for q0, q1 in (((-a, -b), (-a, b)), ((-a, b), (a, b))):
        n = 6
        for i in range(n + 1): p = np.array([cx + q0[0] + (q1[0] - q0[0]) * i / n, yw, cz + q0[1] + (q1[1] - q0[1]) * i / n]); K.beam("iron", p, p + UP * .42, .022, .022, 1.1); K.beam("iron", p - UP * .02, np.array([cx + (p[0] - cx) * .62, yw - .5, cz + (p[2] - cz) * .62]), .035, .035, 1)
        for h in (.22, .42): K.beam("iron", (cx + q0[0], yw + h, cz + q0[1]), (cx + q1[0], yw + h, cz + q1[1]), .022, .022, 1.1)
    fm = west(x0); fire(fm(13.5, y0 + .5, .42), 4.6, 10, .22); fire(south(z1)(cx, y0 + .5, .35), 2.0, 6, .2); fire(np.array([cx - hx - .4, yw + 1.8, cz]), 1.2, 6, .2)
    K.g = "furn"; ex0, ex1, ez0, ez1 = 17.26, 18.98, 13.04, 14.96                             # engine house
    fr = south(ez1); d = Hole(18.35, y0, .74, 1.35, "round"); K.wall("ashlar", fr, ex0, ex1, y0, y0 + 2.7, [d], 0, BLACK, res=.25); K.reveal("trim", fr, d, 0, -.3, PALE * .7); K.sweep("trim", *K.around(d, fr), ORDER, (.13, .09), PALE); K.fill("glow", fr, d, -.3, HOT * [1, .8, .6], .40); fire(fr(18.35, y0 + .6, .3), 1.1, 3.5, .1); K.panel("ashlar", west(ex0), ez0, ez1, y0, y0 + 2.7, 0, BLACK); K.panel("ashlar", north(ez0), -ex1, -ex0, y0, y0 + 2.7, 0, BLACK, res=.6); K.ledge("trim", [(ex0, ez1), (ex1, ez1)], y0 + 2.55, CORNICE, (.14, .16), PALE); hip(K, ex0, ex1 + .9, ez0, ez1, y0 + 2.72, 1.25, .12, None, 1.0, 1.0)
    qx, qz = 18.35, 13.60; K.lathe("brick", (qx, 0, qz), [(y0 + 2.6, .58), (y0 + 3.4, .54), (y0 + 9.4, .40)], .92, 20, cap=(False, False)); [K.lathe("iron", (qx, y, qz), [(0, r + .02), (.08, r + .02)], 1.0, 20, cap=(False, False)) for y, r in ((y0 + 4.4, .54), (y0 + 5.9, .50), (y0 + 7.4, .46), (y0 + 8.7, .43))]; K.lathe("trim", (qx, y0 + 9.3, qz), [(0, .40), (.08, .54), (.24, .56), (.32, .50), (.42, .50), (.44, .34)], PALE * .7, 20, cap=(False, False)); SMOKES.append((np.array([qx, y0 + 9.8, qz]), 1.3, 1.0))
    K.pipe("plate", [(17.75, y0 + 2.9, 14.1), (17.75, y0 + 4.2, 14.1), (16.9, y0 + 4.2, 14.1)], .20, 1.0, 16, flange=.8); K.pipe("plate", [(17.9, y0 + 3.0, 13.4), (17.9, y0 + 6.4, 13.4), (20.6, y0 + 6.4, 13.4), (24, y0 + 6.4, 13.4)], .30, 1.0, 18); K.pipe("iron", [(17.55, y0 + 2.9, 14.6), (17.55, y0 + 3.6, 14.6), (20.2, y0 + 3.6, 14.6)], .11, 1.1, 12)
    PIVOTS["flywheel"] = [17.72, y0 + .80, ez1 + .14]; wheel(K, PIVOTS["flywheel"], .62, "flywheel", None, 8, 28); K.box("iron", (17.72, y0 + .80, ez1 + .04), (.22, .22, .16), 1); K.g = "world"
    K.g = "furncap"
    for a, b, c, d in ((x0 + .18, x1 - .18, z0 + .18, z1 - .18), (ex0, ex1, ez0, ez1)): X, Z = np.meshgrid(np.linspace(a, b, 5), np.linspace(c, d, 5)); r = np.hypot((X - (a + b) / 2) / (b - a), (Z - (c + d) / 2) / (d - c)); hot = a < 16; K.grid("glow" if hot else "rubble", np.stack([X, 0 * X + CUT_F - .004, Z], -1), np.stack([X, Z], -1), (HOT * [.8, .5, .3])[None, None] * np.ones(X.shape + (3,)) if hot else .5, np.clip(.85 - r * 1.5, .02, 1) if hot else 0.0, None, n=np.broadcast_to(UP, X.shape + (3,)))
    K.g = "world"; tall("furn", 15.1, CUT_F, 13.06, 19.0, 9.5, 14.95); tall("base", 15.1, 1, 13.06, 19.0, CUT_F, 14.95)


def winch(K):
    """Tile w: windlass of the drawbridge."""
    c = np.array([7.5, 1.0, 15.26])
    for s in (-1, 1): K.beam("timber", c + [s * .32, 0, -.15], c + [s * .32, .52, 0], .08, .08, .75); K.beam("timber", c + [s * .32, 0, .15], c + [s * .32, .52, 0], .08, .08, .75); K.beam("timber", c + [s * .32, .03, -.2], c + [s * .32, .03, .2], .09, .07, .7)
    p = c + UP * .45; PIVOTS["winch"] = [float(v) for v in p]; g = "winch"; K.lathe("timber", p, [(-.28, .10), (.28, .10)], .95, 14, rot=rz(90), g=g); K.lathe("iron", p, [(-.42, .028), (.42, .028)], 1.2, 8, rot=rz(90), g=g)
    for k in np.arange(-.22, .23, .044): K.lathe("iron", p + [k, 0, 0], [(-.018, .115), (0, .132), (.018, .115)], 1.2, 14, rot=rz(90), g=g, cap=(False, False))
    for s in (-1, 1): [K.beam("timber", p + [s * .40, 0, 0], p + [s * .40, 0, 0] + np.array([0, np.cos(b), np.sin(b)]) * .25, .028, .028, 1.1, g=g) for b in np.arange(4) * np.pi / 2 + .3]
    K.chain(c + [.14, .36, .08], (7.9, 1.5, 17.0), 1.2, .06)


# --- things in the wards ---------------------------------------------------------------------------------------------------------------------
def dress(K):
    for (x, z), n in {(3, 13): 0, (5, 14): 1, (7, 8): 2, (12, 8): 0, (6, 9): 3, (13, 9): 1, (16, 23): 4, (3, 24): 1}.items():
        y = lev(x, z)[0]; c = np.array([x + .5, y, z + .32])
        if n == 0: model(K, "crate_sack", c, 25, h=.72)
        elif n == 1: crate(K, c - [.18, 0, .05], .40, 8); crate(K, c + [.24, 0, .06], .32, -20); crate(K, c + [-.16, .40, -.03], .28, 32); ingots(K, c + [.24, .33, .06], (2, 2), 10)
        elif n == 2: model(K, "barrel_cluster", c, 10, w=.82)
        elif n == 3: model(K, "weapon_rack", c - [0, 0, .06], 0, h=.92)
        else: model(K, "barrel_cart", c, 60, w=1.15)
    for x, z in ((18, 3), (1, 13)): model(K, "treasure_chest", (x + .5, lev(x, z)[0], z + .36), 0, w=.52)
    for nm, x in (("west", 3.5), ("east", 16.5)): g = slot("ballista_" + nm, (x, 2, 8.36), "重弩砲台（幅1.5×奥行1.3×高さ0.8m・南向き）"); ballista(K, (x, 2.10, 8.36), g); K.box("trim", (x, 2.05, 8.42), (.98, .10, .92), PALE * .95, bevel=.02, cut=.3)
    # braziers: replaceable
    for nm, c in (("brazier_gate_west", (6.6, 1.0, 16.4)), ("brazier_gate_east", (13.5, 1.0, 16.4)), ("brazier_stair_west", (8.55, 2.0, 6.42)), ("brazier_stair_east", (11.45, 2.0, 6.42))):
        g = slot(nm, c, "鉄籠の篝火（直径0.55×高さ1.0m・炎は別に出る）"); f = brazier(K, c, .92, g, 1.0); flame(f, .40, .78); fire(f + UP * .28, 2.3, 7.0)
    # guard house F: open pavilion with a hearth
    x, z, y = 9.0, 8.0, 2.0; flat(K, 9, 10, 8, 9, 2.055, "trim", 1.0); K.box("trim", (9.5, 2.025, 8.5), (1.04, .05, 1.04), PALE)
    for a, b in ((9.07, 8.07), (9.93, 8.07)): K.lathe("trim", (a, 2.05, b), [(0, .07), (.05, .05), (1.05, .045), (1.15, .075)], PALE, 10)
    K.box("trim", (9.5, 3.24, 8.10), (1.1, .10, .22), PALE); banner(K, south(8.22), 9.5, 3.18, .55, .80, .02); model(K, "crate_sack", (9.28, 2.06, 8.22), 180, h=.42); lamp(K, south(8.21), 9.93, 3.05)
    # banner masts Q, valve n, lamps
    for x in (6, 13): K.box("trim", (x + .5, 3.10, 2.34), (.46, .20, .46), PALE, bevel=.025); K.box("trim", (x + .5, 3.25, 2.34), (.32, .12, .32), PALE, bevel=.02); K.lathe("timber", (x + .5, 3.3, 2.34), [(0, .045), (4.3, .028)], .7, 10); K.lathe("iron", (x + .5, 7.6, 2.34), [(0, .05), (.06, .08), (.40, .004)], [1.8, 1.4, .7], 8); banner(K, south(2.36), x + .5, 7.35, .74, 2.6, .05)
    K.box("trim", (12.5, 1.08, 15.32), (.30, .16, .30), PALE, bevel=.02); K.lathe("iron", (12.5, 1.1, 15.32), [(0, .07), (.40, .05), (.46, .07), (.52, .03)], 1.1, 12); a = np.linspace(0, 2 * np.pi, 25); K.tube("iron", np.stack([12.5 + .19 * np.cos(a), 0 * a + 1.60, 15.32 + .19 * np.sin(a)], 1), .020, [2.6, .7, .5], 8); [K.beam("iron", (12.5, 1.60, 15.32), (12.5 + .19 * np.cos(b), 1.60, 15.32 + .19 * np.sin(b)), .022, .022, [2.6, .7, .5]) for b in np.arange(5) * 1.2566]
    for c, yw in (((.35, 1, 14.7), 0), ((19.6, 1, 15.7), 180), ((.35, 2, 10.6), 0), ((.35, 3, 2.7), 0), ((7.1, 2, 11.55), 0), ((12.9, 2, 11.55), 180), ((19.6, 2, 9.6), 180), ((19.6, 3, 2.4), 180), ((3.2, 3, 5.6), 0), ((16.8, 3, 5.6), 180), ((8.0, 0, 21.55), 180), ((12.1, 0, 21.55), 0)): post(K, c, 1.25, yw)
    cart(K, (6.3, 1.03, 12.62), 0, "ore"); cart(K, (2.5, .03, 20.2), 90, "slag"); heap(K, (9.6, 1.0, 12.45), .42, .26, 30); heap(K, (19.45, 1.0, 13.0), .42, .42, 34); heap(K, (19.3, 1.0, 14.6), .5, .34, 34); ingots(K, (13.4, 1.0, 12.35), (4, 3), 0); ingots(K, (14.1, 1.0, 12.32), (3, 2), 12)
    model(K, "weapon_rack", (1.7, 1.0, 12.22), 0, h=.90); model(K, "barrel_cluster", (7.4, 1.0, 12.30), 0, w=.72); model(K, "weapon_rack", (15.4, 2.0, 6.24), 0, h=.90); model(K, "barrel_cluster", (4.4, 2.0, 6.28), 30, w=.72); model(K, "crate_sack", (17.5, 2, 6.36), -20, h=.62); model(K, "wooden_hoist", (19.35, 1, 12.5), 200, h=1.9)
    for p, s in (((18.2, 0, 21.6), 1), ((6.2, 0, 24.7), 2), ((14.6, 0, 24.6), 1.5), ((4.9, 0, 21.5), 1)): model(K, "battle_debris", np.array(p) + [0, .02, 0], R.uniform(0, 360), w=.75)
    for c, yw in (((5.6, 0, 22.4), 180), ((14.9, 0, 22.3), 170), ((13.2, 0, 26.6), 150), ((17.9, 0, 25.4), 200)): model(K, "wooden_barricade", c, yw, w=1.15)
    for _ in range(12): x, z = R.uniform(3, 18), R.uniform(21.3, 26); a = np.array([x, .0, z]); d = unit(np.array([R.uniform(-.5, .5), 1, R.uniform(.1, .7)])); K.tube("timber", [a, a + d * .34], .008, 1.1, 5); K.plate("cloth", Frame(a + d * .30, (1, 0, 0)), [(-.02, 0), (.02, 0), (.02, .08), (-.02, .08)], 0, .9, back=True)
    for x in (3.42, 18.35): banner(K, south(18.0), x, .82, .56, 1.45, .06)


# --- land --------------------------------------------------------------------------------------------------------------------------------------
def land(x, z):
    """Height of the plain outside the walls."""
    p = np.stack([x, 0 * x, z], -1); n = (fbm(p * .09, 4, 5) - .5) * 3.4 + (fbm(p * .5, 3, 6) - .5) * .5; d = np.maximum(np.maximum(-x - .0, x - 20), np.maximum(z - 26, 21 - z)); k = np.clip(d / 9, 0, 1); k = k * k * (3 - 2 * k); far = np.clip((z - 34) / 40, 0, 1) * 3 + np.clip((x - 34) / 40, 0, 1) * 2; return n * k + far * k + .10 * (fbm(p * 1.6, 2, 8) - .5) * np.clip(d, 0, 1)


def outland(K):
    K.g = "land"
    def sheet(x0, x1, z0, z1, st, f, keep=None, base="dirt"):
        X, Z = np.meshgrid(np.arange(x0, x1 + .01, st), np.arange(z0, z1 + .01, st)); Y = f(X, Z); c = lambda a: (a[1:, 1:] + a[:-1, :-1]) / 2; k = None if keep is None else keep(c(X), c(Z)); m = np.clip((fbm(np.stack([X, 0 * X, Z], -1) * .22, 3, 9) - .38) * 5, 0, 1) * np.clip(np.maximum(np.maximum(-X, X - 20), Z - 26) / 3 + .1, 0, 1); K.grid("dirt", np.stack([X, Y, Z], -1), np.stack([X, Z], -1), 1.0, 0, "land", flip=False, lock=True, keep=k, blend=("moor", m)); return X, Y, Z
    edge = lambda z: -1.7 - 1.5 * (fbm(np.stack([0 * z, 0 * z, z * .35], -1), 3, 21)) - np.clip(z - 26, 0, 40) * .10
    sheet(-8, 62, 21, 46, .5, land, lambda x, z: ~((x > 0) & (x < 20) & (z < 26)) & (x > 0)); sheet(-24, 80, 46, 90, 2.0, land)
    # paved road going south
    Z, S = np.meshgrid(np.arange(26, 60.1, .5), np.linspace(-1.9, 1.9, 9), indexing="ij"); c = 10 + .8 * np.sin(Z * .13 - 2.6) * np.clip((Z - 24) / 6, 0, 3); X = c + S; K.grid("cobble", np.stack([X, land(X, Z) + .03 - .05 * np.abs(S / 1.9) ** 6, Z], -1), np.stack([X, Z], -1), 1.0, 0, "land", flip=False, lock=True, blend=("dirt", road(X, Z)))
    # gorge: lip and wall south of the moat, floor, west bank
    Zs, Y = np.meshgrid(np.arange(20.9, 60, .55), np.linspace(0, 1, 18)); top = edge(Zs) ; ylo = DEEP - 1.5; P = np.stack([top + .5 - 2.6 * Y ** .8 - 1.5 * (fbm(np.stack([0 * Zs, Y * 5, Zs * .32], -1), 4, 4) - .45) * np.clip(Y * 8, 0, 1), land(top + .5, Zs) + .02 + (ylo - land(top + .5, Zs)) * Y, Zs], -1); K.grid("rock", P, np.stack([Zs, Y * 14], -1) * .8, .95, 0, "land", flip=True)
    bed = lambda x, z: DEEP - .9 + 1.6 * (fbm(np.stack([x, 0 * x, z], -1) * .35, 4, 12)) + .03 * (x + 8.5) ** 2; sheet(-19, 0, -60, 62, 1.0, bed); sheet(-60, 30, -120, -60, 3.0, lambda x, z: .5 + 3 * (fbm(np.stack([x, 0 * x, z], -1) * .06, 3, 77) - .5) - np.exp(-((x + 8) / 7) ** 4) * 14)
    Zt, T = np.meshgrid(np.r_[np.arange(20.9, 46, .55), 46.0], np.linspace(0, 1, 9), indexing="ij"); Xt = (edge(Zt) + .5) * (1 - T); K.grid("dirt", np.stack([Xt, land(Xt, Zt) + .02 * (1 - T), Zt], -1), np.stack([Xt, Zt], -1), 1.0, 0, "land", lock=True, n=np.broadcast_to(UP, Xt.shape + (3,)), blend=("moor", np.clip((fbm(np.stack([Xt, 0 * Xt, Zt], -1) * .22, 3, 9) - .38) * 5, 0, 1) * np.clip(-Xt / 3 + .1, 0, 1)))
    X, Z = np.meshgrid(np.arange(-1.0, 63, 2.0), np.arange(-46, -17.9, 2.0)); K.grid("moor", np.stack([X, 2.6 + 1.2 * (fbm(np.stack([X, 0 * X, Z], -1) * .08, 3, 78) - .5), Z], -1), np.stack([X, Z], -1), .9, 0, "land")
    wx = lambda z: -15.0 - 2.4 * (fbm(np.stack([0 * z, 0 * z, z * .16], -1), 3, 31) - .5) * 2 - np.clip(z - 22, 0, 40) * .10; wl = lambda x, z: .3 + 2.6 * (fbm(np.stack([x, 0 * x, z], -1) * .10, 4, 15) - .4) + np.clip((-x - 24) / 20, 0, 1) * 5
    Zs, Y = np.meshgrid(np.arange(-60, 62, .7), np.linspace(0, 1, 18)); P = np.stack([wx(Zs) + 3.4 * Y ** .8 + 1.9 * (fbm(np.stack([0 * Zs + 9, Y * 5, Zs * .28], -1), 4, 14) - .45) * np.clip(Y * 8, 0, 1), wl(wx(Zs), Zs) + (ylo - wl(wx(Zs), Zs)) * Y, Zs], -1); K.grid("rock", P, np.stack([Zs, Y * 14], -1) * .8, .95, 0, "land", flip=False); Zt, T = np.meshgrid(np.arange(-60, 62, .7), np.r_[np.linspace(0, .30, 14), np.linspace(.36, 1, 14)], indexing="ij"); Xt = wx(Zt) + (-60 - wx(Zt)) * T; K.grid("dirt", np.stack([Xt, wl(Xt, Zt), Zt], -1), np.stack([Xt, Zt], -1), 1.0, 0, "land", lock=True, blend=("moor", np.clip((fbm(np.stack([Xt, 0 * Xt, Zt], -1) * .22, 3, 9) - .38) * 5, 0, 1)))
    for _ in range(60): z = R.uniform(-30, 40); x = R.uniform(-13, -4); s = R.uniform(.5, 2.0); K.rock((x, float(bed(np.array(x), np.array(z))) + s * .15, z), (s * 1.3, s, s), vary(.9, .1), "rock", 2, .4, "land")
    for _ in range(46):
        z = R.uniform(21.5, 44); x = float(edge(np.array(z))) + R.uniform(.5, 1.6); s = R.uniform(.15, .6); K.rock((x, float(land(np.array(x), np.array(z))) + s * .2, z), (s * 1.4, s, s * 1.1), vary(.95, .1), "rock", 1, .4, "land")
    # litter of the plain
    for _ in range(150):
        x, z = R.uniform(-1, 50), R.uniform(26.5, 48)
        if abs(x - 10) < 2.6: continue
        s = R.uniform(.08, .5) ** 1.3; K.rock((x, float(land(np.array(x), np.array(z))) + s * .15, z), (s * 1.4, s, s), vary(.95, .1), "rock", 1, .4, "land")
    n = 0
    while n < 330:
        x, z = R.uniform(-2, 46), R.uniform(21.4, 44)
        if (z < 26 and 1.8 < x < 19.4 and R.random() < .85) or abs(x - 10) < 2.4 or x < float(edge(np.array(z))) + .5: continue
        n += 1; y = float(land(np.array(x), np.array(z))); [tuft(K, (x + R.normal(0, .14), y, z + R.normal(0, .14)), R.uniform(.14, .30), R.choice([.8, 1, 1.15]) * np.array([.60, .52, .33])) for _ in range(3)]
    for x, z in ((0, 23), (1, 23), (0, 24), (1, 24), (0, 25), (1, 25)):               # tiles f: scrub
        for _ in range(9): tuft(K, (x + R.uniform(.1, .9), .0, z + R.uniform(.05, .6)), R.uniform(.30, .50), R.choice([.8, 1, 1.1]) * np.array([.50, .47, .28]), 14)
        K.rock((x + R.uniform(.2, .8), .06, z + .3), (.3, .22, .26), .95, "rock", 1, .4, "land")
    for x, z, h in ((-.9, 27.4, 4.2), (22.8, 25.2, 4.6), (26.6, 31, 5.4), (3.2, 31.5, 4.8), (32, 24.2, 5.0), (17.8, 33.5, 4.4), (-20, 12, 5), (-22, 20, 5.5), (-19, 2, 5), (-24, -8, 5), (38, 28, 5)): y = float(land(np.array(x), np.array(z)) if x > -5 else wl(np.array(float(x)), np.array(float(z)))); tree(K, (x, y - .1, z), h, "land")
    model(K, "mossy_boulder", (21.6, -.05, 22.8), 20, w=1.5, tint=.8); model(K, "mossy_boulder", (19.0, -.1, 27.6), 120, w=1.2); model(K, "mossy_boulder", (1.0, -.1, 28.2), 200, w=1.6); model(K, "stone_rubble_pillar", (23.8, 0, 26.8), 30, w=1.9, tint=.62); model(K, "frame_ruin_corner", (6.0, -.05, 28.4), 210, w=1.8); model(K, "frame_dead_branch", (16.0, .02, 27.3), 70, w=1.5); model(K, "barrel_cart", (13.4, .0, 28.2), 200, w=1.6); model(K, "crate_sack", (15.2, .0, 28.9), 60, h=.75)
    camp(K)


def camp(K):
    """The besiegers' lines: palisade, tents, a trebuchet."""
    K.g = "land"; h = lambda x, z: float(land(np.array(float(x)), np.array(float(z))))
    for i in range(26): x = 17.5 + i * .30; z = 29.6 + .5 * np.sin(i * .3); K.tube("timber", [(x, h(x, z) - .1, z), (x + R.uniform(-.04, .04), h(x, z) + R.uniform(1.0, 1.25), z - .25), (x, h(x, z) + 1.42, z - .3)], [.085, .075, .006], vary(.85, .12), 7)
    K.beam("timber", (17.4, h(17, 29) + .7, 29.6), (25.2, h(25, 30) + .7, 29.9), .07, .07, .7)
    for x, z, s, t in ((20.2, 33.0, 1.5, (.62, .55, .44)), (24.4, 34.6, 1.7, (.30, .42, .34)), (6.2, 34.4, 1.6, (.60, .54, .44)), (29.4, 28.2, 1.6, (.60, .54, .44))): y = h(x, z); K.lathe("cloth", (x, y, z), [(0, s), (s * .55, s * .92), (s * .62, s * .95), (s * 1.5, .06)], np.array(t) * CLOTH, 12, lobes=12, deep=.05, g="land"); K.lathe("timber", (x, y + s * 1.45, z), [(0, .04), (.5, .02)], .7, 6)
    x, z = 27.8, 23.6; y = h(x, z)
    for s in (-1, 1): K.beam("timber", (x + s * .7, y, z - 1.4), (x + s * .7, y + .1, z + 1.6), .20, .22, .8); K.beam("timber", (x + s * .7, y + .1, z - 1.1), (x + s * .55, y + 2.7, z), .18, .18, .8); K.beam("timber", (x + s * .7, y + .1, z + 1.1), (x + s * .55, y + 2.7, z), .18, .18, .8); K.lathe("timber", (x + s * .98, y + .42, z + 1.2), [(-.07, .42), (.07, .42)], .8, 18, rot=rz(90)); K.lathe("timber", (x + s * .98, y + .42, z - 1.0), [(-.07, .42), (.07, .42)], .8, 18, rot=rz(90))
    K.beam("timber", (x - .7, y + 2.7, z), (x + .7, y + 2.7, z), .16, .16, .7); K.beam("timber", (x, y + 1.3, z + 1.5), (x, y + 5.4, z - 2.6), .20, .24, .85); K.box("timber", (x, y + 1.0, z + 1.7), (.9, .9, .8), .7); K.box("iron", (x, y + 1.0, z + 1.7), (.94, .10, .84), 1)
    for zz in (-1.3, 0, 1.4): K.beam("timber", (x - .8, y + .12, z + zz), (x + .8, y + .12, z + zz), .16, .16, .75)


def city(K):
    """East of the board: the outer wall runs on along the moat, behind it the foundries; north of them more roofs."""
    K.coarse = True; K.g = "city"; curtain(K, 24.0, 33.0, 4.6, 17.6, g=None, far=True); curtain(K, 36.2, 47.0, 4.6, 17.6, far=True)
    for x, r, h in ((34.6, 1.9, 9.2), (48.4, 2.1, 10)):
        z = 17.2; drum(K, x, z, [(WATER - 1.8, r + .7), (-.05, r + .25), (.2, r), (h, r)], 24); ringed(K, x, z, r, h, .36, .7, .45); K.lathe("slate", (x, h + 1.2, z), [(0, r * .95), (.5, r * .8), (2.0, r * .42), (4.4, .03)], 1.0, 18, cap=(True, False)); finial(K, (x, h + 5.5, z), 1.3, None, True)
        for k in range(4): a = np.radians(80 + 40 * k); o = np.array([np.cos(a), 0, np.sin(a)]); f = Frame(np.array([x, 0, z]) + o * (r + .05), np.cross(UP, o)); lancet(K, f, 0, h - 2.6, .44, 1.3, .85, depth=.02, d=.03, order=.09, bars=False); slit(K, f, 0, 2.6, .9, None, 0, .6)
    X, Z = np.meshgrid(np.arange(20.5, 62, 1.5), np.arange(-40, 18.1, 1.5)); K.grid("pave", np.stack([X, 1.0 + 0 * X, Z], -1), np.stack([X, Z], -1), .72, 0, n=np.broadcast_to(UP, X.shape + (3,)), lock=True); X, Z = np.meshgrid(np.arange(-.5, 21, 1.5), np.arange(-40, 1, 1.5)); K.grid("pave", np.stack([X, 3.0 + 0 * X, Z], -1), np.stack([X, Z], -1), .72, 0, n=np.broadcast_to(UP, X.shape + (3,)), lock=True)
    halls = [(23.4, 30.6, 6.2, 12.6, 6.2, 3.6, "x", "brick", 2), (32.4, 38.4, 3.0, 13.4, 7.4, 3.8, "z", "ashlar", 1), (24.0, 33.0, -4.6, 2.6, 7.6, 4.2, "x", "ashlar", 2), (40.4, 48.6, 6.0, 13.0, 6.4, 3.6, "x", "brick", 2), (35.2, 43.5, -8.0, .0, 8.6, 4.4, "x", "brick", 2), (22.0, 27.2, -15.4, -7.4, 8.0, 4.4, "z", "ashlar", 1), (30.0, 38.5, -20, -12, 9.2, 4.6, "x", "ashlar", 2), (45.5, 53, -8, 2, 8.4, 4.4, "z", "ashlar", 1), (41, 50, -22, -13, 10, 5, "x", "brick", 2), (16.5, 20.5, -16, -6, 11, 4.2, "z", "ashlar", 0), (-.4, 3.0, -18, -8.5, 10, 4.0, "z", "ashlar", 0), (18, 27, -32, -23, 13, 5, "x", "ashlar", 1), (28, 40, -36, -26, 12, 5, "x", "brick", 1), (2, 14, -36, -27, 15, 6, "x", "ashlar", 0)]
    for x0, x1, z0, z1, h, rf, ax, mat, chim in halls:
        y = 1.0 if x0 > 20.6 else 3.0; t = .86 if mat == "brick" else BLACK; far = z1 < -5 or x0 > 39; hs, hw = [], []; ns, nw = max(1, int((x1 - x0) / 1.9)), max(1, int((z1 - z0) / 1.9))
        for i in range(ns): hs.append(lancet(K, south(z1), x0 + (x1 - x0) * (i + .5) / ns, y + 1.2, .86, h - 2.6, R.choice([.35, .7, .85]), depth=.24, order=.12, head="round" if mat == "brick" else "pointed", bars=not far, light=.0 if far else .8))
        for i in range(nw): hw.append(lancet(K, west(x0), z0 + (z1 - z0) * (i + .5) / nw, y + 1.2, .86, h - 2.6, R.choice([.35, .7, .85]), depth=.24, order=.12, head="round" if mat == "brick" else "pointed", bars=not far))
        shaft(K, x0, x1, z0, z1, y, y + h, mat, None, t, dict(S=hs, W=hw), .6 if far else .4)
        for i in range(ns + 1): buttress(K, south(z1), min(max(x0 + (x1 - x0) * i / ns, x0 + .2), x1 - .2), y, y + h - .7, .36, .34, None, 2, mat, t)
        for i in range(nw + 1): buttress(K, west(x0), min(max(z0 + (z1 - z0) * i / nw, z0 + .2), z1 - .2), y, y + h - .7, .36, .34, None, 2, mat, t)
        K.ledge("trim", rect(x0, x1, z0, z1), y + h - .3, CORNICE, (.26, .30), PALE, closed=True); gable(K, x0, x1, z0, z1, y + h, rf, ax, .35, None, 1.0, mat, t); m = (z0 + z1) / 2 if ax == "x" else (x0 + x1) / 2
        lo, hi = (x0, x1) if ax == "x" else (z0, z1)                                       # glowing roof lanterns
        if mat == "brick": a, b = lo + (hi - lo) * .2, hi - (hi - lo) * .2; bx = (a, b, m - .5, m + .5) if ax == "x" else (m - .5, m + .5, a, b); yy = y + h + rf - .45; shaft(K, *bx, yy, yy + .8, "timber", None, .7); n = int((b - a) / .7); [K.box("glow", south(bx[3])(bx[0] + (bx[1] - bx[0]) * (i + .5) / n, yy + .48, .02), (.44, .36, .02), HOT * [1, .85, .7], None, .001, mask=.8) for i in range(n)] if ax == "x" else None; gable(K, *bx, yy + .8, .45, ax, .15, None, 1.0, "timber", .7)
        for c in range(chim): s = lo + (hi - lo) * ((c + .7) / (chim + .4)); cx, cz = (s, m - 1.6) if ax == "x" else (m + 1.4, s); r = R.uniform(.55, .75); top = y + h + rf + R.uniform(3.6, 6.4); K.lathe("brick", (cx, 0, cz), [(y + h, r), (top, r * .74)], .85, 18, cap=(False, False)); K.lathe("trim", (cx, top - .1, cz), [(0, r * .74), (.1, r * .95), (.3, r * .97), (.42, r * .88), (.55, r * .88), (.56, r * .6)], PALE * .7, 18, cap=(False, False)); [K.lathe("iron", (cx, q, cz), [(0, r * .92), (.1, r * .92)], 1, 18, cap=(False, False)) for q in np.arange(y + h + rf * .7, top - .8, 1.5)]; SMOKES.append((np.array([cx, top + .4, cz]), 2.0, 1.0))
    # second furnace, gantries and mains between the halls
    K.lathe("brick", (30.2, 0, 14.6), [(1, 1.7), (3.4, 1.6), (6.4, 1.15), (8.8, 1.0)], .9, 20, cap=(False, False)); [K.lathe("iron", (30.2, y, 14.6), [(0, r + .05), (.16, r + .05)], 1.1, 20, cap=(False, False)) for y, r in ((2.0, 1.66), (3.3, 1.60), (4.6, 1.42), (6.0, 1.21), (7.4, 1.09))]; K.lathe("plate", (30.2, 8.8, 14.6), [(0, 1.0), (.3, 1.25), (.9, 1.25), (1.0, .95), (.5, .85)], 1, 20, cap=(False, False)); K.lathe("glow", (30.2, 9.4, 14.6), [(0, .86), (.05, .02)], HOT, 16, mask=.9, cap=(False, False)); p = np.array([30.2, 9.6, 14.6]); flame(p, 1.3, 2.0); fire(p + UP * .9, 7, 14, .4); SMOKES.append((p + UP * 1.6, 2.0, .9))
    K.pipe("plate", [(24, 7.4, 13.4), (24, 7.4, 14.6), (29, 7.4, 14.6)], .30, 1, 14); K.pipe("plate", [(31, 6.8, 14.4), (35.5, 6.8, 14.4), (35.5, 6.8, 13.0)], .34, 1, 14); K.pipe("plate", [(30.4, 8.8, 9), (32.6, 8.8, 9)], .4, 1, 14); K.pipe("iron", [(22.0, 5.4, 12.8), (22.0, 5.4, 4), (26, 5.4, 4), (26, 5.4, 2.4)], .2, 1.1, 12)
    for x in (25.5, 27.5): [K.beam("iron", (x, 1, 14.6 + s * .5), (x, 7.1, 14.6 + s * .12), .12, .12, 1) for s in (-1, 1)]; [K.beam("iron", (x, y, 14.6 - .5 * (1 - y / 9)), (x, y + 1.2, 14.6 + .4 * (1 - y / 9)), .06, .06, 1) for y in (1.4, 2.8, 4.2, 5.6)]
    for x in (22.8, 26.4, 33.5): heap(K, (x, 1, 14.9 + R.uniform(-.4, .6)), R.uniform(1.0, 1.6), R.uniform(.7, 1.2), 24)
    for c in ((23.4, 1, 16.0), (28.6, 1, 16.6), (24.6, 1, 13.4), (36.2, 1, 15.2)): post(K, c, 1.6)
    # bridge and road over the gorge in the north-west, with an outer tower
    z = -13.0
    for s, f in ((z + 1.1, south), (z - 1.1, north)):
        fr = f(s); sg = 1 if f is south else -1; hs = [Hole(sg * x, -10.8, 3.3, 11.4, "round") for x in ((-12.4, -8.2, -4.0) if sg > 0 else (-4.0, -8.2, -12.4))]; K.wall("ashlar", fr, *((-16.5, -.5) if sg > 0 else (.5, 16.5)), DEEP - 1, 1.9, hs, 0, BLACK, None, .6); [K.sweep("trim", *K.around(h, fr, 0, 11), ORDER, (.35, .2), PALE) for h in hs]; [K.reveal("block", fr, h, 0, -2.2, BLACK * .85, None, False) for h in hs] if sg > 0 else None
        K.ledge("trim", [(-16.5, s), (-.5, s)] if sg > 0 else [(-.5, s), (-16.5, s)], 1.75, CORNICE, (.24, .28), PALE); merlons(K, fr, *((-16.4, -.6) if sg > 0 else (.6, 16.4)), 2.02, .14, h=.5)
    X, Z = np.meshgrid(np.arange(-22, .1, .8), np.linspace(z - 1.1, z + 1.1, 4)); K.grid("pave", np.stack([X, 1.95 + 0 * X, Z], -1), np.stack([X, Z], -1), .85, 0, n=np.broadcast_to(UP, X.shape + (3,)))
    for x, zz, r, h in ((-19.2, -13, 2.3, 9.0), (-21.5, 6.5, 1.9, 7.0)): drum(K, x, zz, [(-3, r + .7), (1.0, r + .2), (h, r)], 22); ringed(K, x, zz, r, h, .36, .7, .45); K.lathe("slate", (x, h + 1.2, zz), [(0, r * .95), (.5, r * .8), (2.0, r * .42), (4.0, .03)], 1, 18, cap=(True, False)); finial(K, (x, h + 5.1, zz), 1.3, None, True); [lancet(K, Frame(np.array([x, 0, zz]) + o * (r + .05), np.cross(UP, o)), 0, h - 2.4, .44, 1.2, .85, depth=.02, d=.03, order=.09, bars=False) for o in (np.array([np.cos(a), 0, np.sin(a)]) for a in np.radians([60, 110, 170]))]
    w0 = [(-21.5, 8.2), (-22.5, 14), (-25, 22), (-29, 32)]                                # the ruined outwork on the far bank
    for (a, b), (c, d) in zip(w0, w0[1:]): o = np.array([a, 0, b], float); q = np.array([c, 0, d], float); L = np.linalg.norm(q - o); fr = Frame(o, q - o); fr = Frame(q, o - q); K.panel("rubble", fr, 0, L, -2, 3.4, .5, BLACK, None, .6); K.panel("rubble", Frame(o, q - o), 0, L, -2, 3.4, .5, BLACK, None, .6); merlons(K, fr, 0, L, 3.4, .5, tint=BLACK); K.box("pave", (o + q) / 2 + UP * 3.35, (L, .1, 1.0), .8, np.stack([fr.r, UP, fr.out], 1))
    K.g = "world"; K.coarse = False


def mountains(K):
    """Ranges behind everything, coarse and sunk in haze by the shader."""
    K.g = "far"; a, r = np.meshgrid(np.radians(np.linspace(-172, 28, 201)), np.array([58, 64, 70, 77, 84, 92, 100, 110, 121, 133, 146, 160, 176, 194, 215, 240])); X, Z = 8 + r * np.cos(a), 0 + r * np.sin(a); p = np.stack([X, 0 * X, Z], -1); h = 0; w = 1.0
    for k in range(5): n = 1 - np.abs(fbm(p * .017 * 2 ** k + 3.1 * k, 2, 40 + k) * 2 - 1) ** .8; h = h + w * n; w *= .5
    h = (h - .62) * 46 * np.clip((r - 60) / 90, 0, 1) ** .9 + (fbm(p * .06, 3, 50) - .5) * 6 * np.clip((r - 58) / 14, 0, 1); gorge = np.exp(-((X + 8 + .1 * Z) / 9) ** 2) * (Z < 0) * np.clip(1.4 - (r - 58) / 60, 0, 1); K.grid("rock", np.stack([X, h - 1.0 - gorge * 14, Z], -1), np.stack([X, Z], -1) * .25, 1.0, 0, "far", flip=True)
    X, Z = np.meshgrid(np.arange(-62, 80, 2.0), np.arange(-70, -37, 2.0)); q = np.stack([X, 0 * X, Z], -1); Y = 1.0 + 5 * (fbm(q * .06, 4, 51) - .5) * np.clip((-Z - 38) / 10, 0, 1); K.grid("moor", np.stack([X, Y - np.exp(-((X + 8) / 7) ** 4) * 15, Z], -1), np.stack([X, Z], -1), .95, 0, "far"); X, Z = np.meshgrid(np.arange(60, 122, 2.0), np.arange(-70, 92, 2.0)); q = np.stack([X, 0 * X, Z], -1); K.grid("moor", np.stack([X, .8 + 6 * (fbm(q * .05, 4, 52) - .45) * np.clip((X - 60) / 12, 0, 1), Z], -1), np.stack([X, Z], -1), .95, 0, "far")
    for _ in range(90): t = np.radians(R.uniform(-150, 10)); q = R.uniform(52, 90); x, z = 8 + q * np.cos(t), q * np.sin(t); s = R.uniform(1.5, 5); K.rock((x, .2, z), (s * 1.3, s, s), .9, "rock", 2, .45, "far")


def weather(K, parts):
    """Age: broad stains, streaks under ledges, moss at the water, soot at the furnaces."""
    for k, p in parts.items():
        if k == "props": continue
        V, T, M, L = p[0], p[3], p[4], p[5]; s = np.isin(L, STONE); v = V[s]
        if not len(v): continue
        a = .84 + .32 * fbm(v * .42 + 3, 3, 60); b = fbm(v * [2.6, .22, 2.6] + 9, 3, 61); up = p[1][s][:, 1]; a = a * np.where(up < .5, 1 - .34 * np.clip((b - .52) * 4, 0, 1), 1.0); t = T[s] * a[:, None]; t *= 1 + (fbm(v * .30 + 20, 2, 62)[:, None] - .5) * np.array([.16, .02, -.16])
        wet = np.clip((WATER + 1.0 - v[:, 1]) / 1.0 + (fbm(v * 1.4, 3, 63) - .5) * 1.4, 0, 1) * (v[:, 1] > -4) * (v[:, 2] > 15); wet = np.maximum(wet, np.clip((-2.0 - v[:, 1]) / 4 + (fbm(v * .8, 3, 64) - .5) * 2.0, 0, .75) * (v[:, 0] < 2)); t = t * (1 - wet[:, None]) + t * np.array([.62, .78, .46]) * wet[:, None]; M[s] = np.maximum(M[s], wet * .8)
        so = np.exp(-(((v[:, 0] - 16.2) / 3.4) ** 2 + ((v[:, 2] - 13.8) / 3.0) ** 2)) * np.clip((v[:, 1] - .9) / 6 + .25, 0, .75); t *= 1 - .55 * so[:, None]; T[s] = np.clip(t, .02, 1.98)


def build():
    K = Kit(); floors(K); stairs(K); retaining(K, 12.0, 1, 2, [(0, 3.86), (6.14, 13.86), (16.14, 18), (19, 20)]); retaining(K, 6.0, 2, 3, [(0, 1.0), (2, 8.74), (11.26, 19.0)])
    curtain(K, -.5, 2.0, 1.0); curtain(K, 3.0, 5.45, 1.0); curtain(K, 14.63, 20.0, 1.0); ore_ramp(K); gatehouse(K); drawbridge(K); bank(K); spout(K); runner(K); furnace(K); winch(K); west_side(K); east_side(K); citadel(K); dress(K); outland(K); city(K); mountains(K); return K


if __name__ == "__main__":
    import time; t = time.time(); K = build(); P = K.merged(); print({k: (len(v[0]), len(v[8])) for k, v in P.items()}, time.time() - t)
