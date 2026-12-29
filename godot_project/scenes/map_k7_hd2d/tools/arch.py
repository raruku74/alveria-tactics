"""Building parts of the fort, taken over from scenes/biome_02_valgant_hd2d_claude/tools/world.py: battlements, brackets, windows, buttresses,
roofs, turrets, stairs. The fort itself stands in world.py."""
from props import *

BLACK, WARM, PALE = np.array([.98, .955, .90]), np.array([1.0, .96, .88]), np.array([1.0, .965, .90])      # tints of wall and dressed stone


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
    K.box("trim", fr(s, y, d + .012), (.26, h + .22, .05), PALE, fr.m, .015, g=g); K.box("glow" if lit else "iron", fr(s, y, d + .035), (.055, h, .012), AMBER * [1, 1, .4] if lit else .1, fr.m, .001, mask=lit, g=g); K.box("glow" if lit else "iron", fr(s, y + h * .08, d + .034), (.18, .05, .012), AMBER * [1, 1, .4] if lit else .1, fr.m, .001, mask=lit, g=g)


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


def cheek(K, x, z0, z1, y, w=.16, big=False):
    """Low wall beside a stair with a stone at its foot."""
    for s in (-1, 1): K.plate("trim", Frame((x + s * w / 2, 0, 0), (0, 0, -s)), np.array([(-z1 * 1.0, y), (-z0 * 1.0, y), (-z0, y + 1.16), (-z1, y + .22)]) * [s, 1], 0, PALE)
    K.beam("trim", (x, y + .22, z1 + .02), (x, y + 1.18, z0), w + .08, .07, PALE); h = .50 if big else .34; K.box("trim", (x, y + h / 2, z1 + .10), (w + .14, h, w + .14), PALE, bevel=.02); K.box("trim", (x, y + h + .03, z1 + .10), (w + .22, .07, w + .22), PALE, bevel=.022)
    if not big: K.rock((x, y + h + .14, z1 + .10), (.19, .19, .19), PALE, "trim", 2, .02)
