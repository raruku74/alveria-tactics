"""What the harbour town is built of: white houses with clay roofs of real tiles, warehouses with big gates, quay walls with rounded
copings, stairs to the water, ships, the drawbridge, the winch, the crane (after the parts of biome_03_riverna_hd2d_duet)."""
from kit import *
import props
from flora import plant, GREEN, OLIVE, LUSH

WHITE = np.array([1.0, .99, .965])
C = lambda h: rgb(h) / .78                                                           # tint on the cloth texture
RED, SAND, SEA, NAVY, LINEN, OCHRE, MOSS = C("#a8493c"), C("#d6b98a"), C("#4f948c"), C("#36507a"), C("#ece4d2"), C("#c08a4a"), C("#5d7f4e")
DOOR = {k: rgb(v) / rgb("#a18766") for k, v in dict(green="#3f7a5c", blue="#3f6b8e", teal="#2f7f80", wood="#8a6646", red="#94493a").items()}
frS, frN, frW, frE = south, north, west, east                                         # the side a wall looks to
BODIES = []                                                                           # plain boxes that can hide a figure
PRISMS = []                                                                           # and roofs: x0, x1, z0, z1, eave, ridge, axis
DARK = np.array([.30, .30, .32])


def door(K, fr, s, w, h, color, g, y=0.0, d=0.0, head="round"):
    """Boarded door in a stone frame, two steps of a hand high in front of it."""
    a = Hole(s, y, w, h, head); K.reveal("trim", fr, a, d, d - .09, .9, g, sill=False); K.fill("timber", fr, a, d - .08, np.asarray(DOOR[color]) * .92, g=g); P, A, B = K.around(a, fr, d); K.sweep("trim", P, A, B, ROLL, (.085, .035), 1.02, g)
    for t in (.20, .66): K.beam("iron", fr(s - w * .42, y + h * t, d - .072), fr(s + w * .42, y + h * t, d - .072), .030, .014, 1.0, g=g)
    K.beam("timber", fr(s, y, d - .07), fr(s, y + h - .05, d - .07), .014, .016, .45, up=fr.out, g=g); K.rock(fr(s + w * .11, y + h * .44, d - .05), (.035, .035, .035), props.BRASS, "iron", 0, .02, g); K.box("trim", fr(s, y + .022, d + .06), (w + .20, .055, .15), .95, fr.m, .014, g=g); return a


def gate(K, fr, s, w, h, color, g, y=0.0, d=0.0):
    """The double gate of a warehouse, wide enough for a cart."""
    a = Hole(s, y, w, h, "round"); K.reveal("quay", fr, a, d, d - .13, .95, g, sill=False); K.fill("timber", fr, a, d - .12, np.asarray(DOOR[color]) * .85, g=g); P, A, B = K.around(a, fr, d); K.sweep("quay", P, A, B, ROLL, (.13, .045), 1.08, g)
    K.beam("timber", fr(s, y, d - .10), fr(s, y + h - .04, d - .10), .030, .030, .5, up=fr.out, g=g)
    for q in (-1, 1):
        for t in (.16, .64): K.beam("iron", fr(s + q * .03, y + h * t, d - .105), fr(s + q * w * .47, y + h * t, d - .105), .045, .018, .9, g=g)
        K.beam("timber", fr(s + q * w * .06, y + h * .18, d - .108), fr(s + q * w * .44, y + h * .62, d - .108), .050, .020, np.asarray(DOOR[color]) * .7, up=fr.out, g=g)
    return a


def window(K, fr, s, y, w, h, g, d=0.0, color="green", shutter=True, seg="square", box=False):
    a = Hole(s, y, w, h, seg); K.reveal("trim", fr, a, d, d - .07, .85, g); K.fill("iron", fr, a, d - .066, np.array([.42, .52, .62]), g=g)
    K.beam("timber", fr(s, y, d - .05), fr(s, y + h, d - .05), .022, .02, 1.3, g=g); K.beam("timber", fr(s - w / 2, y + h * .60, d - .05), fr(s + w / 2, y + h * .60, d - .05), .02, .02, 1.3, g=g)
    P, A, B = K.around(a, fr, d); K.sweep("trim", P, A, B, ROLL, (.045, .020), 1.03, g); K.box("trim", fr(s, y - .02, d + .03), (w + .12, .045, .09), 1.0, fr.m, .010, g=g)
    if shutter:
        for q in (-1, 1):
            c = s + q * (w * .5 + w * .30); K.box("timber", fr(c, y + h * .48, d + .022), (w * .50, h * 1.0, .026), np.asarray(DOOR[color]), fr.m, .006, g=g, ga=1)
            for t in (.18, .80): K.box("timber", fr(c, y + h * t, d + .040), (w * .46, .030, .014), np.asarray(DOOR[color]) * .8, fr.m, .004, g=g, ga=0)
    if box:
        K.box("timber", fr(s, y - .07, d + .10), (w + .10, .09, .11), .8, fr.m, .01, g=g)
        for t in np.linspace(-.36, .36, 3): plant(K, fr(s + t * w, y - .03, d + .10), "flower" if t else "sprig", .42, C(["#e2705c", "#f0d27a", "#f4e8ea"][int(R.integers(3))]) if t else GREEN, g="sprig")
    return a


def blind(K, fr, s, y, w, h, color, g, d=0.0):
    """A small shuttered window under the roof."""
    K.box("trim", fr(s, y + h / 2, d + .010), (w + .09, h + .09, .035), 1.0, fr.m, .010, g=g)
    for q in (-1, 1): K.box("timber", fr(s + q * w * .25, y + h / 2, d + .028), (w * .48, h, .022), np.asarray(DOOR[color]), fr.m, .005, g=g, ga=1)


def awning(K, fr, s0, s1, y, depth, color, stripe=LINEN, poles=True, drop=.16, d=0.0, g="cloth", sag=.05):
    """Cloth from a wall to two thin poles; mask = how freely it hangs."""
    n, m = max(6, int((s1 - s0) / .09)), 7; S, T = np.meshgrid(np.linspace(s0, s1, n + 1), np.linspace(0, 1, m)); u = (S - s0) / (s1 - s0); Y = y - drop * T - sag * np.sin(np.pi * T) * (.6 + .4 * np.sin(np.pi * u)); band = ((S - s0) / .13).astype(int) % 2 == 1; col = np.where(band[..., None], stripe * .96, color); K.grid("cloth", fr(S, Y, d + .01 + depth * T), np.stack([S, T * depth], -1), col, .30 * np.sin(np.pi * T), g, double=True, flip=True)
    e = np.linspace(0, 1, 3); S2, E2 = np.meshgrid(np.linspace(s0, s1, n * 2 + 1), e); scal = .5 + .5 * np.abs(np.sin((S2 - s0) / .13 * np.pi)); K.grid("cloth", fr(S2, y - drop - .085 * E2 * scal, d + .01 + depth + .006), np.stack([S2, E2 * .08], -1), np.where((((S2 - s0) / .13).astype(int) % 2 == 1)[..., None], stripe * .96, color) * .95, .25 + .25 * E2, g, double=True)
    K.beam("timber", fr(s0 - .03, y + .012, d + .012), fr(s1 + .03, y + .012, d + .012), .022, .022, .8, g="house"); K.beam("timber", fr(s0 - .03, y - drop + .008, d + depth), fr(s1 + .03, y - drop + .008, d + depth), .018, .018, .8, g="house")
    if poles:
        for s in (s0 + .015, s1 - .015): K.beam("timber", fr(s, 0, d + depth), fr(s, y - drop, d + depth), .024, .024, .85, g="house")
    else:
        for s in (s0 + .03, s1 - .03): K.beam("timber", fr(s, y - drop - .20, d), fr(s, y - drop, d + depth * .92), .02, .02, .85, g="house")


def garment(K, fr, s, y, w, h, col, g="cloth", d=0.0):
    """Washing over a line."""
    S, T = np.meshgrid(np.linspace(s - w / 2, s + w / 2, 6), np.linspace(0, 1, 7)); K.grid("cloth", fr(S, y - h * T, d + .012 * np.sin(S * 40) * T), np.stack([S, T * h], -1), np.where((T > .82)[..., None], col * .8, col), T * .8, g, double=True, flip=True)


def line(K, a, b, sag=.06, hang=(), g="house"):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 9); K.tube("timber", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), .006, 1.4, 4, 0, g); fr = Frame(a * [1, 0, 1], b - a); L = np.linalg.norm((b - a)[[0, 2]])
    for s, w, h, col in hang: q = s / L; garment(K, fr, s, a[1] + (b[1] - a[1]) * q - np.sin(np.pi * q) * sag, w, h, col)


def jar(K, c, h=.24, tint=(1.0, .86, .72), g="house", mat="tile"): K.lathe("plaster", c, [(0, .30 * h), (.10 * h, .40 * h), (.42 * h, .50 * h), (.72 * h, .34 * h), (.84 * h, .20 * h), (.93 * h, .22 * h), (1.0 * h, .28 * h), (1.0 * h, .20 * h), (.90 * h, .15 * h)], np.array([.80, .50, .38]) * np.asarray(tint), 14, g=g, cap=(True, True))


def slope(K, a, b, up, g, coarse=False, tint=1.0):
    """One side of a roof: a, b = the eave from left to right as one looks at it, up = from the eave to the ridge. Hollow tiles every .2 m, rows of a third of a metre, all of it real."""
    a, b, up = (np.asarray(x, float) for x in (a, b, up)); L, U = np.linalg.norm(b - a), np.linalg.norm(up); r, u = (b - a) / L, up / U; n = unit(np.cross(r, u)); n = n * np.sign(n[1])
    if coarse:
        S, T = np.meshgrid(np.linspace(0, L, max(2, int(L / 1.2) + 1)), np.linspace(0, U, max(2, int(U / .9) + 1))); K.grid("tile", a + S[..., None] * r + T[..., None] * u, np.stack([S, -T], -1), tint, 0, g, n=np.broadcast_to(n, S.shape + (3,)), lock=True); return
    m = max(2, int(round(L / .2))); w = L / m; s = (np.arange(m)[:, None] * w + np.array([.02, .19, .30, .5, .70, .81, .98])[None] * w).ravel(); f = (s / w) % 1; q = np.abs(f - .5) * 2; bump = .052 * np.sqrt(np.clip(1 - (q / .64) ** 2, 0, 1)); k = max(1, int(round(U / .333))); e = U / k; t, st = [], []
    for i in range(k): t += [i * e + 1e-3, (i + 1) * e]; st += [.026, .0]
    S, T = np.meshgrid(s, t); H = bump[None] + np.array(st)[:, None] + .010; P = a + S[..., None] * r + T[..., None] * u + H[..., None] * n + (UP * (R.normal(0, .004, (len(t), m)).repeat(7, 1))[..., None]); c = np.repeat(R.uniform(.90, 1.10, (k, m)), 7, 1).repeat(2, 0)[..., None] * (1 + np.repeat(R.normal(0, .03, (k, m)), 7, 1).repeat(2, 0)[..., None] * np.array([1, 0, -1])) * tint
    g1 = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); g1 = g1 * np.sign((g1 * n).sum(-1, keepdims=True)); K.grid("tile", P, np.stack([S / w * .2, -T / e * .33333], -1), np.clip(c, .02, 1.98), 0, g, n=unit(g1 * .75 + n * .25), lock=True)


def roof(K, x0, x1, z0, z1, y, rise, axis, g, over=.13, coarse=False, ends=(True, True), tint=1.0, wood=True):
    """A gable roof; axis = the way the ridge runs. Boards under the eaves, rafters that look out, a row of ridge tiles."""
    if axis == "x": A, Bq = np.array([1.0, 0, 0]), np.array([0, 0, 1.0]); l0, l1, w0, w1 = x0, x1, z0, z1
    else: A, Bq = np.array([0, 0, 1.0]), np.array([1.0, 0, 0]); l0, l1, w0, w1 = z0, z1, x0, x1
    l0, l1 = l0 - (over * .7 if ends[0] else 0), l1 + (over * .7 if ends[1] else 0); mid = (w0 + w1) / 2; half = (w1 - w0) / 2; k = rise / half; yo = y - k * over; top = y + rise; t = np.asarray(tint, float) * R.uniform(.95, 1.05)
    for s, w in ((-1, w0 - over), (1, w1 + over)):
        a, b = A * l0 + Bq * w + UP * yo, A * l1 + Bq * w + UP * yo; up = Bq * (mid - w) + UP * (top - yo); slope(K, a, b, up, g, coarse, t)
        if not coarse:
            nrm = unit(np.array([0, half, 0]) + Bq * s * rise); K.beam("timber", a - nrm * .035 + Bq * s * -.02, b - nrm * .035 + Bq * s * -.02, .035, .075, .62, g=g)
            if wood: n = max(2, int((l1 - l0) / .34)); [K.beam("timber", A * (l0 + (l1 - l0) * (i + .5) / n) + Bq * (w - s * .02) + UP * (yo - .055), A * (l0 + (l1 - l0) * (i + .5) / n) + Bq * (w - s * .22) + UP * (yo + k * .20 - .055), .045, .06, .72, g=g) for i in range(n)]
            for e, on in ((l0, ends[0]), (l1, ends[1])):
                if on: K.beam("timber", A * e + Bq * w + UP * (yo - .02), A * e + Bq * mid + UP * (top - .02), .035, .10, .66, g=g); K.tube("tile", [A * e + Bq * w + UP * (yo + .035), A * e + Bq * mid + UP * (top + .035)], .055, .95 * t, 8, g=g)
    if coarse: K.beam("tile", A * l0 + Bq * mid + UP * (top + .02), A * l1 + Bq * mid + UP * (top + .02), .16, .10, .9 * t, g=g)
    else:
        n = max(2, int((l1 - l0) / .30))
        for i in range(n): p, q = l0 + (l1 - l0) * i / n, l0 + (l1 - l0) * (i + 1) / n + .03; K.tube("tile", [A * p + Bq * mid + UP * (top + .022), A * q + Bq * mid + UP * (top + .034)], [.070, .082], vary(t, .08), 9, g=g)


def gable(K, mat, fr, s0, s1, y, rise, tint, g, d=0.0, coarse=False):
    m = 3 if coarse else max(6, int((s1 - s0) / .22) // 2 * 2); s = np.linspace(s0, s1, m if m % 2 else m + 1); top = rise * (1 - np.abs(s - (s0 + s1) / 2) / ((s1 - s0) / 2)); t = np.linspace(0, 1, 2 if coarse else 5)[:, None]; Y = y + top[None] * t; S = np.broadcast_to(s, Y.shape); K.grid(mat, fr(S, Y, d), np.stack([S, -Y], -1), tint, 0, g, n=np.broadcast_to(fr.out, S.shape + (3,)))


def chimney(K, x, z, y, h=.55, g="house", pots=1):
    K.box("plaster", (x, y + h / 2 - .2, z), (.24, h + .4, .24), WHITE * .98, bevel=.012, g=g); K.box("brick", (x, y + h - .02, z), (.31, .07, .31), 1.0, bevel=.01, g=g)
    K.lathe("tile", (x, y + h, z), [(0, .06), (.13, .05), (.13, .035)], .9, 9, g=g)


def house(K, x0, x1, z0, z1, h, rise, axis="x", S=(), W=(), E=(), N=(), color="green", g="house", skin="plaster", tint=1.0, inset=.05, y=0.0, loft=True, stack=None, awnS=None, awnW=None, string=None, body=True, ends=(True, True), sides="SWEN", coarse=False, over=.13, foot="quay", run=0.0):
    """S, W, E, N: lists of ("door", s, w, h[, colour]), ("gate", s, w, h[, colour]) or ("win", s, y, w, h[, "box"]); s = share of that wall from its left corner."""
    x0, x1, z0, z1 = x0 + inset, x1 - inset, z0 + inset, z1 - inset; t = WHITE * R.uniform(.96, 1.03) * np.asarray(tint, float); top = y + h
    for name, fr, a, L, items in (("S", frS(z1), x0, x1 - x0, S), ("W", frW(x0), z0, z1 - z0, W), ("E", frE(x1), -z1, z1 - z0, E), ("N", frN(z0), -x1, x1 - x0, N)):
        if name not in sides: continue
        holes = []
        for it in items:
            if it[0] == "win": holes.append(window(K, fr, a + it[1] * L, y + it[2], it[3], it[4], g, color=color, box=len(it) > 5))
            else: holes.append((gate if it[0] == "gate" else door)(K, fr, a + it[1] * L, it[2], it[3], it[4] if len(it) > 4 else color, g, y))
        lower = [q for q in holes if not any(o is not q and o.y > q.y and abs(o.c - q.c) < (o.w + q.w) / 2 + .02 for o in holes)]; under = [q for q in holes if any(o is not q and o.y > q.y and abs(o.c - q.c) < (o.w + q.w) / 2 + .02 for o in holes)]
        if under:                                                                   # two rows of openings: the wall is built in two storeys
            cut = max(q.y + q.h for q in under) + .04; K.wall(skin, fr, a, a + L, y - .06, cut, [q for q in holes if q.y < cut], 0, t, g); K.wall(skin, fr, a, a + L, cut, top, [q for q in holes if q.y >= cut], 0, t, g)
        else: K.wall(skin, fr, a, a + L, y - .06, top, holes, 0, t, g)
        low = sorted([q for q in holes if q.y < y + .2], key=lambda q: q.c); p = a - .02
        for q in low + [None]:
            e = a + L + .02 if q is None else q.c - q.w / 2 - .10
            if e - p > .03: K.panel(foot, fr, p, e, y - .06, y + .24, .030, .92, g); K.panel("trim", Frame(fr(p, y + .24, .030), fr.r), 0, 0, 0, 0); K.box("trim", fr((p + e) / 2, y + .25, .016), (e - p, .035, .045), .98, fr.m, .008, g=g)
            p = 0 if q is None else q.c + q.w / 2 + .10
        if string: K.box("trim", fr(a + L / 2, y + string, .012), (L + .05, .055, .05), 1.0, fr.m, .010, g=g)
        if (axis == "x") == (name in "WE") and rise > 0:
            gable(K, skin, fr, a, a + L, top, rise, t, g)
            if loft: blind(K, fr, a + L / 2, top + rise * .12, min(.34, L * .16), min(.34, rise * .46), color, g)
    if not coarse:
        for x in (x0, x1):
            for z in (z0, z1):
                n = max(2, int(h / .30)); q = [(1 if x == x1 else -1), (1 if z == z1 else -1)]
                for i in range(n): w = .15 if i % 2 else .22; v = .22 if i % 2 else .15; K.box("trim", (x - q[0] * (w / 2 - .018), y + h * (i + .5) / n, z - q[1] * (v / 2 - .018)), (w, h / n - .012, v), vary(1.0, .05), bevel=.012, g=g)
    n0 = len(K.parts.get(g, [])); roof(K, x0 - run, x1, z0, z1, top, rise, axis, g, over, coarse, ends)
    if run:                                                                         # a wing: its roof ends in the valley where it meets the other one
        for i in range(n0, len(K.parts[g])): p = K.parts[g][i]; c = p[0][p[8]].mean(1); K.parts[g][i] = p[:8] + (p[8][~((c[:, 0] < x0 + .16) & (np.abs(c[:, 2] - (z0 + z1) / 2) > c[:, 0] - (x0 - run) + .10))],)
    if stack: chimney(K, stack[0], stack[1], top + rise * (.6 if len(stack) < 3 else stack[2]), g=g)
    if awnS: a0, a1, yy, dp, col = awnS; awning(K, frS(z1), x0 + a0 * (x1 - x0), x0 + a1 * (x1 - x0), y + yy, dp, col, poles=False)
    if awnW: a0, a1, yy, dp, col = awnW; awning(K, frW(x0), z0 + a0 * (z1 - z0), z0 + a1 * (z1 - z0), y + yy, dp, col, poles=False)
    if body: BODIES.append(["house_%d" % len(BODIES), x0, x1, y, top, z0, z1]); PRISMS.append([x0 - over, x1 + over, z0 - over, z1 + over, top - .05, top + rise, axis])
    return top + rise


def far_house(K, x0, x1, z0, z1, h, rise, axis, color, y=0.0, tint=1.0, g="land", door_=True):
    """A house across the water: true size, few corners. Only what looks south and west is worked out."""
    K.coarse = True; t = WHITE * R.uniform(.90, 1.03) * np.asarray(tint, float); top = y + h
    for name, fr, a, L in (("S", frS(z1), x0, x1 - x0), ("W", frW(x0), z0, z1 - z0), ("E", frE(x1), -z1, z1 - z0), ("N", frN(z0), -x1, x1 - x0)):
        K.panel("plaster", fr, a, a + L, y - 1.2, top, 0, t, g, 1.1)
        if (axis == "x") == (name in "WE"): gable(K, "plaster", fr, a, a + L, top, rise, t, g, coarse=True)
        if name in "SW":
            K.panel("quay", fr, a - .02, a + L + .02, y - 1.2, y + .28, .03, .95, g, 1.4); n = max(1, int(L / 1.05)); rows = max(1, int(h / 1.25))
            for i in range(n):
                s = a + L * (i + .5) / n
                for j in range(rows):
                    if j == 0 and door_ and i == n // 2: K.box("timber", fr(s, y + .72, .01), (.62, 1.44, .05), np.asarray(DOOR[color]) * .9, fr.m, 0, g=g); K.box("trim", fr(s, y + 1.47, .02), (.78, .09, .07), 1.0, fr.m, 0, g=g); continue
                    yy = y + .62 + j * 1.22
                    if yy + .62 > top: continue
                    K.box("iron", fr(s, yy + .28, .004), (.34, .56, .03), np.array([.40, .50, .60]), fr.m, 0, g=g, drop="B"); K.box("trim", fr(s, yy - .03, .02), (.50, .06, .08), 1.0, fr.m, 0, g=g, drop="B")
                    for q in (-1, 1): K.box("timber", fr(s + q * .275, yy + .28, .014), (.18, .56, .03), np.asarray(DOOR[color]), fr.m, 0, g=g, drop="B")
    roof(K, x0, x1, z0, z1, top, rise, axis, g, .18, True)
    if R.random() < .7: K.box("plaster", (x0 + (x1 - x0) * R.uniform(.25, .75), top + rise * .8, z0 + (z1 - z0) * .5), (.30, rise * .9 + .5, .30), t, bevel=0, g=g)
    K.coarse = False


def tower(K, x, z, w, h, y=0.0, g="land"):
    """The bell tower of the town."""
    for fr, a in ((frS(z + w), x), (frW(x), z), (frE(x + w), -z - w), (frN(z), -x - w)):
        K.panel("plaster", fr, a, a + w, y - 1, y + h, 0, WHITE, g, .8); K.panel("quay", fr, a - .04, a + w + .04, y - 1, y + .8, .04, 1, g, .8)
        for q in (.62, .80): K.box("trim", fr(a + w / 2, y + h * q, .05), (w + .16, .14, .14), 1, fr.m, .02, g=g)
        K.fill("iron", fr, Hole(a + w / 2, y + h * .84, w * .42, h * .13, "round"), .02, np.array([.18, .19, .22]), g=g); K.fill("iron", fr, Hole(a + w / 2, y + h * .40, w * .16, h * .08, "round"), .02, np.array([.25, .28, .34]), g=g)
    K.box("trim", (x + w / 2, y + h, z + w / 2), (w + .34, .20, w + .34), 1, bevel=.03, g=g); c = (x + w / 2, y + h + .1, z + w / 2); K.lathe("tile", c, [(0, w * .66), (w * 1.05, .04)], 1.0, 4, g=g, flat=True, phase=np.pi / 4); K.tube("iron", [(c[0], c[1] + w * 1.0, c[2]), (c[0], c[1] + w * 1.0 + .8, c[2])], .03, 1, 5, g=g)


# --- at the water ----------------------------------------------------------------------------------------------------------------------------------
def quay_wall(K, fr, s0, s1, low=-1.9, top=0.0, g="world", res=.30, coping=True, batter=.05):
    """Harbour wall: big blocks, leaning a hand's breadth, under a coping of long stones with a rounded nose."""
    K.panel("quay", fr, s0, s1, low, top - (.10 if coping else 0), .0, 1.0, g, res, batter)
    if coping:
        x = s0
        while x < s1 - .02:
            w = min(R.uniform(.72, 1.05), s1 - x); w = s1 - x if s1 - x - w < .35 else w; K.box("trim", fr(x + w / 2, top - .058, -.135), (w - .012, .150, .37), vary(.96, .06), fr.m, .030, .004, g=g, cut=.34); x += w


def stairs(K, fr, s0, s1, n=4, g="world", low=-.8, wide=.42, back=False):
    """Steps along a wall down to the water; they stand out into the water, so no tile is lost."""
    for i in range(n):
        a = s0 + (s1 - s0) * i / n; b = s0 + (s1 - s0) * (i + 1) / n; y = low + .14 + (-.10 - low - .14) * (i if back else n - 1 - i) / max(1, n - 1); K.box("quay", fr((a + b) / 2, (y - 1.7) / 2, wide / 2), (b - a + .006, y + 1.7, wide), vary(1.0, .06), fr.m, .024, g=g, cut=.3)


def ring(K, fr, s, y, g="world"): K.box("iron", fr(s, y, .02), (.09, .09, .03), .9, fr.m, .01, g=g); a = np.linspace(0, 2 * np.pi, 13); K.tube("iron", fr(s + .075 * np.sin(a), y - .08 + .075 * np.cos(a), .05), .012, 1.0, 5, g=g)


def bollard(K, c, g="world", h=.26): K.lathe("iron", c, [(0, .095), (.03, .090), (.05, .062), (h * .62, .055), (h * .74, .088), (h * .90, .092), (h, .060)], np.array([.80, .84, .90]), 14, g=g)


def rope(K, a, b, sag=.25, r=.016, g="world", tint=(1.25, 1.1, .82)):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 11)[:, None]; K.tube("timber", a + (b - a) * t - UP * sag * 4 * t * (1 - t), r, np.asarray(tint), 5, g=g)


def coil(K, c, r=.13, g="world"):
    a = np.linspace(0, 2 * np.pi * 4.6, 70); q = r * (1 - .10 * (a / a[-1])); K.tube("timber", np.asarray(c, float) + np.stack([q * np.cos(a), .016 + .10 * a / a[-1], q * np.sin(a)], 1), .017, np.array([1.25, 1.1, .82]), 5, g=g)


def hull(K, L, W, H, g, paint, plank=(.62, .52, .44), draft=.35, sheer=.16, full=.62, deck=None):
    """A wooden hull along x (bow at +x) round the origin, water line at y = 0. Returns the height of its rim at a place along x."""
    n, m = max(14, int(L / .22)), 9; t = np.linspace(-1, 1, n); w = W / 2 * np.where(t > 0, np.clip(1 - np.abs(t) ** 2.6, 0, 1) ** .62, full + (1 - full) * np.clip(1 - np.abs(t) ** 3, 0, 1)); rim = H + sheer * (np.abs(t) ** 2.4) * np.where(t > 0, 1.35, 1.0); k = np.linspace(0, 1, m); out = lambda s: s * np.sqrt(np.clip(k, 0, 1)) ** .75
    for s in (-1, 1):
        Y = -draft + (rim[None] + draft) * k[:, None]; Z = s * w[None] * (k[:, None] ** .42) * (1 - .06 * k[:, None] ** 4); X = L / 2 * t[None] * (.90 + .10 * k[:, None]); P = np.stack([X, Y, Z], -1); nn = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); nn = nn * np.sign(nn[..., 2:] * s + 1e-9); c = np.clip(np.where(((k[:, None] > .72) & (k[:, None] < .97))[..., None], np.asarray(paint) * 1.45, np.asarray(plank) * 1.35) * np.ones(P.shape), .02, 1.98); K.grid("timber", P, np.stack([X, -Y * 1.0], -1), c, 0, g, n=nn, lock=True)
        q = np.stack([L / 2 * t, rim, s * w * .94], 1); K.sweep("timber", q, np.tile([0, 0, float(s)], (n, 1)), np.tile(UP, (n, 1)), np.array([(-.05, -.02), (.035, -.02), (.045, .03), (-.06, .03), (-.05, -.02)]), 1.0, np.asarray(plank) * 1.35, g)
        K.grid("timber", np.stack([P[-1] * [1, 1, .93], P[-1] * [1, 0, .90] + [0, (deck if deck is not None else H * .35), 0]]), None, np.asarray(plank) * 1.5, 0, g, n=np.broadcast_to([0, 0, -float(s)], (2, n, 3)))
    K.grid("timber", np.stack([np.array([[-L / 2 * .995, y, z * w[0] * ((y + draft) / (rim[0] + draft)) ** .42] for z in (-1, -.5, 0, .5, 1)]) for y in -draft + (rim[0] + draft) * np.linspace(0, 1, 8) ** 1.6]), None, np.asarray(paint) * 1.0, 0, g, n=np.broadcast_to([-1.0, 0, 0], (8, 5, 3)))
    d = deck if deck is not None else H * .30; S, T = np.meshgrid(L / 2 * t[1:-1] * .985, np.linspace(-1, 1, 5)); K.grid("timber", np.stack([S, 0 * S + d, T * np.broadcast_to(w[1:-1], S.shape) * .92], -1), np.stack([S, T * W / 2], -1), np.asarray(plank) * 1.55, 0, g, n=np.broadcast_to(UP, S.shape + (3,)))
    return lambda x: np.interp(x, L / 2 * t, rim)


def boat(K, c, yaw, L=2.4, W=.86, paint=(.45, .80, .78), g="wood", mast=0.0, sail=None, oars=True):
    K.at = (ry(yaw), np.asarray(c, float)); hull(K, L, W, .30, g, paint, deck=.02, draft=.18, sheer=.14)
    for x in (-.28, .10, .42) if L < 3 else (-.34, -.10, .14, .36): K.box("timber", (x * L, .19, 0), (.17, .030, W * .86), 1.05, bevel=.008, g=g, ga=2)
    if oars: K.beam("timber", (-L * .34, .25, -W * .20), (L * .30, .26, -W * .10), .028, .028, 1.2, g=g); K.beam("timber", (-L * .30, .25, W * .16), (L * .34, .27, W * .12), .028, .028, 1.15, g=g)
    if mast:
        K.tube("timber", [(L * .12, 0, 0), (L * .12, mast, 0)], [.036, .022], .95, 8, g=g); K.tube("timber", [(-L * .30, mast * .36, .03), (L * .34, mast * .98, .03)], [.020, .014], 1.0, 6, g=g)
        if sail is not None: furled(K, (-L * .28, mast * .37, .03), (L * .32, mast * .96, .03), .055, sail)
        rope(K, (L * .12, mast * .97, 0), (L * .47, .42, 0), .02, .007, g); rope(K, (L * .12, mast * .97, 0), (-L * .47, .36, 0), .02, .007, g)
    K.at = None


def furled(K, a, b, r, col, g="cloth"):
    """A sail rolled up on its yard."""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 15); q = r * (.55 + .75 * np.sin(np.pi * t) ** .6) * (1 + .16 * np.cos(t * 44)); K.tube("cloth", a + (b - a) * t[:, None] - UP * r * .7, q, np.asarray(col), 9, 0.02, g)
    for k in np.linspace(.1, .9, 6): p = a + (b - a) * k - UP * r * .7; d = unit(b - a); s = unit(np.cross(d, UP)); u = np.cross(s, d); an = np.linspace(0, 2 * np.pi, 9); K.tube("timber", p + (np.cos(an)[:, None] * s + np.sin(an)[:, None] * u) * r * 1.33, .007, 1.3, 4, g="house")


def lateen(K, a, b, c, col, g="cloth", stripe=None, belly=.16):
    """A set three-cornered sail: a, b = ends of its yard, c = the loose corner."""
    a, b, c = (np.asarray(x, float) for x in (a, b, c)); n = 12; S, T = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n)); e = a + (b - a) * S[..., None]; P = e + (c - e) * T[..., None]; nn = unit(np.cross(b - a, c - a)); P = P + nn * (np.sin(np.pi * np.clip(T, 0, 1)) * np.sin(np.pi * np.clip(S * .8 + .1, 0, 1)) * belly * np.linalg.norm(b - a))[..., None]; band = ((T * 9).astype(int) % 3 == 1)[..., None]; K.grid("cloth", P, np.stack([S * 2, T * 2], -1), np.where(band & (stripe is not None), LINEN if stripe is None else stripe, col), .20 * np.sin(np.pi * T) * (1 - .4 * S), g, double=True)


def ship(K, c, yaw, L=8.0, W=2.3, g="wood", paint=(.48, .72, .74), sails=True, masts=((.18, 5.6), (-.24, 4.6))):
    """A trader of two masts lying at the quay: cabin aft, hatch, cargo, furled sails, stays and flags."""
    K.at = (ry(yaw), np.asarray(c, float)); K.coarse = False; rim = hull(K, L, W, .92, g, paint, (.56, .47, .40), .55, .42, .74, .52)
    for y in (.36, .62): q = np.linspace(-.47, .40, 12) * L; [K.tube("timber", np.stack([q, 0 * q + y + .02 * (q / L) ** 2, s * (.012 + W / 2 * np.where(q > 0, np.clip(1 - np.abs(2 * q / L / .985) ** 2.6, 0, 1) ** .62, .74 + .26 * np.clip(1 - np.abs(2 * q / L / .985) ** 3, 0, 1)) * ((y + .55) / (.92 + .42 * np.abs(2 * q / L) ** 2.4 + .55)) ** .42)], 1), .026, np.array([.92, .80, .62]), 6, g=g) for s in (-1, 1)]
    K.box("timber", (-L * .375, .92, 0), (L * .20, .84, W * .70), np.array([.86, .76, .64]), bevel=.03, g=g); K.box("timber", (-L * .375, 1.37, 0), (L * .235, .07, W * .82), np.array([1.0, .90, .76]), bevel=.02, g=g)
    for s in (-1, 1): [K.box("iron", (-L * .375 + q, 1.02, s * W * .352), (.24, .28, .02), np.array([.5, .62, .72]), bevel=.0, g=g) for q in (-.34, .28)]
    for q in np.linspace(-.48, -.275, 5): [K.beam("timber", (L * q, 1.40, s * W * .37), (L * q, 1.72, s * W * .37), .035, .035, 1.0, g=g) for s in (-1, 1)]
    [K.beam("timber", (-L * .485, 1.73, s * W * .37), (-L * .27, 1.73, s * W * .37), .045, .04, 1.1, g=g) for s in (-1, 1)]
    K.box("timber", (L * .02, .60, 0), (1.05, .16, .92), np.array([.80, .70, .60]), bevel=.02, g=g)
    for i in range(4): K.box("iron", (L * .02 - .39 + i * .26, .69, 0), (.03, .02, .90), .9, bevel=0, g=g)
    K.tube("timber", [(L * .44, .98, 0), (L * .66, 1.42, 0)], [.060, .030], 1.0, 8, g=g)
    for i, (x, h) in enumerate(masts):
        x = x * L; K.tube("timber", [(x, .4, 0), (x, h * .6, 0), (x, h, 0)], [.085, .070, .032], np.array([.98, .86, .70]), 10, g=g); K.lathe("timber", (x, h * .80, 0), [(0, .07), (.05, .19), (.22, .21), (.22, .18)], .9, 12, g=g)
        l = h * .47; a, b = np.array([x - l * .62, h * .50, .10]), np.array([x + l * .66, h * .93, .10]); K.tube("timber", [a, (a + b) / 2, b], [.022, .042, .018], 1.0, 7, g=g); furled(K, a + (b - a) * .06, b - (b - a) * .10, .11, LINEN * (.76 if i else .80))
        for s in (-1, 1):
            for q in (-.38, 0, .38): K.tube("timber", [(x, h * .80, 0), (x + q, rim(x) - .02, s * W * .46)], .009, .55, 4, g=g)
            for r in np.linspace(.18, .82, 7): p0, p1 = np.array([x - .38 * (1 - r), rim(x) + (h * .80 - rim(x)) * r, s * W * .46 * (1 - r)]), np.array([x + .38 * (1 - r), rim(x) + (h * .80 - rim(x)) * r, s * W * .46 * (1 - r)]); K.tube("timber", [p0, p1], .006, .6, 3, g=g)
        n = 7; S, T = np.meshgrid(np.linspace(0, .75, 9), np.linspace(0, 1, 4)); K.grid("cloth", np.stack([x - S, h + .02 - .22 * T * (1 - S * .55) - .05 * S, .02 * np.sin(S * 9)], -1), np.stack([S, T * .2], -1), RED if i == 0 else SAND, .25 + .9 * S, "cloth", double=True)
    K.tube("timber", [(masts[0][0] * L, masts[0][1] * .96, 0), (L * .65, 1.42, 0)], .009, .55, 4, g=g); K.tube("timber", [(masts[-1][0] * L, masts[-1][1] * .96, 0), (-L * .49, 1.72, 0)], .009, .55, 4, g=g); K.tube("timber", [(masts[0][0] * L, masts[0][1] * .93, 0), (masts[-1][0] * L, masts[-1][1] * .95, 0)], .008, .55, 4, g=g)
    K.at = None


def leaf(K, g, along, x, z0, z1):
    """Half of the drawbridge, laid flat: hinge at x, along = +1 when it reaches to the east."""
    t = np.array([.98, .90, .80]); n = 7; L = 1.0; Y = .05
    for i in range(n): a = x + along * (L * (i + .5) / n); K.box("timber", (a, Y - .022, (z0 + z1) / 2), (L / n - .010, .044, z1 - z0 - .05), vary(t, .09, .012), bevel=.008, g=g, ga=2, cut=.4)
    for z in (z0 + .07, z1 - .07, (z0 + z1) / 2): K.beam("timber", (x, Y - .095, z), (x + along * (L - .02), Y - .095, z), .09, .10, np.array([.66, .58, .50]), g=g)
    for z in (z0 + .035, z1 - .035): K.beam("timber", (x + along * .02, Y + .028, z), (x + along * (L - .02), Y + .028, z), .070, .056, np.array([.80, .70, .60]), g=g)
    for q in (.10, .90): K.beam("iron", (x + along * q, Y + .004, z0 + .10), (x + along * q, Y + .004, z1 - .10), .050, .010, 1.1, up=(1.0, 0, 0) if False else UP, g=g)
    K.beam("iron", (x + along * .985, Y - .03, z0 + .03), (x + along * .985, Y - .03, z1 - .03), .022, .075, .95, g=g)


def bridge_post(K, c, g="world", h=.74):
    """Corner post of the bridge: stone foot, oak, iron cap."""
    c = np.asarray(c, float); K.box("trim", c + UP * .09, (.23, .20, .23), 1.0, bevel=.025, g=g); K.box("timber", c + UP * (h / 2 + .1), (.125, h - .1, .125), np.array([.74, .64, .54]), bevel=.016, g=g, ga=1); K.box("iron", c + UP * (h + .06), (.17, .05, .17), 1.0, bevel=.014, g=g); K.box("iron", c + UP * .32, (.142, .04, .142), 1.0, bevel=.006, g=g)


def winch(K, c, g="world"):
    """The capstan of the bridge beside its lever; both stand on the edge of the tile."""
    c = np.asarray(c, float); K.box("trim", c + [0, .05, 0], (.38, .12, .30), 1.0, bevel=.022, g=g)
    for s in (-1, 1): K.box("timber", c + [s * .155, .25, 0], (.045, .34, .15), np.array([.80, .70, .58]), bevel=.010, g=g, ga=1)
    K.lathe("timber", c + [-.15, .30, 0], [(0, .072), (.30, .072)], 1.0, 12, rot=rz(-90), g=g)
    for x in np.linspace(-.10, .10, 9): K.lathe("timber", c + [x, .30, 0], [(-.011, .082), (.0, .090), (.011, .082)], np.array([1.3, 1.12, .82]), 12, rot=rz(-90), g=g)
    q = c + [-.20, .30, 0]; a = np.linspace(0, 2 * np.pi, 21); K.tube("iron", q + np.stack([0 * a, .150 * np.cos(a), .150 * np.sin(a)], 1), .014, 1.25, 6, g=g)
    for k in range(3): v = np.array([0, np.cos(k * np.pi / 3), np.sin(k * np.pi / 3)]) * .185; K.tube("iron", [q - v, q + v], .010, 1.25, 5, g=g)


def lever(K, c, g="lever"):
    """Its place is the foot; upright it leans to the west."""
    c = np.asarray(c, float); d = np.array([-.42, .90, 0.0]); d = d / np.linalg.norm(d); K.beam("iron", c, c + d * .52, .040, .030, np.array([1.2, 1.1, 1.0]), up=(0, 0, 1), g=g); K.lathe("timber", c + d * .44, [(0, .030), (.03, .036), (.15, .036), (.18, .026)], np.array([1.55, .62, .40]), 10, rot=np.stack([np.cross(d, [0, 0, 1.0]), d, [0, 0, 1.0]], 1), g=g)


def crane(K, c, g="house"):
    """The unloading crane beside the quay: a stout post on a stone pier in the water, a jib over the ships, a load in its slings."""
    c = np.asarray(c, float); K.box("quay", c + [0, -.86, 0], (.92, 1.86, .92), 1.0, bevel=.04, g="world", cut=.3); K.box("trim", c + [0, .04, 0], (1.0, .12, 1.0), 1.0, bevel=.03, g="world"); o = np.array([.84, .75, .64])
    K.box("timber", c + [0, 1.12, 0], (.19, 2.1, .19), o, bevel=.02, g=g, ga=1); f = unit(np.array([.86, 0, -.5]))
    for v in (f, -f, np.cross(f, UP), -np.cross(f, UP)): K.beam("timber", c + v * .40 + UP * .10, c + v * .06 + UP * .82, .08, .08, o * .92, g=g)
    tip = c + f * 1.75 + UP * 2.75; K.beam("timber", c - f * .34 + UP * 1.62, tip, .13, .15, o * 1.05, g=g); K.beam("timber", c + UP * 2.12, c - f * .02 + UP * 2.62, .12, .12, o, g=g); K.beam("timber", c + f * .10 + UP * .98, c + f * .92 + UP * 2.12, .09, .09, o * .9, g=g); K.tube("timber", [c + UP * 2.62, tip], .013, np.array([1.2, 1.05, .8]), 5, g=g); K.tube("timber", [c + UP * 2.62, c - f * .30 + UP * 1.66], .013, np.array([1.2, 1.05, .8]), 5, g=g)
    s = np.cross(f, UP); K.lathe("iron", tip - s * .05 + UP * .02, [(0, .10), (.03, .08), (.07, .08), (.10, .10)], 1.1, 14, rot=np.stack([f, s, np.cross(f, s)], 1), g=g); h = tip - UP * 1.45; K.tube("timber", [tip + f * .08, h + UP * .34], .014, np.array([1.2, 1.05, .8]), 5, g=g)
    for a in (-1, 1): [K.tube("timber", [h + UP * .36, h + f * a * .19 + s * b * .19 + UP * .02], .010, np.array([1.2, 1.05, .8]), 4, g=g) for b in (-1, 1)]
    props.crate(K, h - UP * .38, .40, np.degrees(np.arctan2(-f[2], f[0]))); w = c - f * .05 + UP * .52; a = np.linspace(0, 2 * np.pi, 25); K.tube("timber", w + s * .20 + np.stack([.27 * np.cos(a) * f[0], .27 * np.sin(a), .27 * np.cos(a) * f[2]], 1), .024, 1.05, 6, g=g)
    for k in range(4): v = (np.cos(k * np.pi / 4) * f + np.sin(k * np.pi / 4) * UP) * .30; K.tube("timber", [w + s * .20 - v, w + s * .20 + v], .014, 1.0, 5, g=g)


def flagpole(K, c, h=2.7, g="house"):
    c = np.asarray(c, float); K.box("trim", c + UP * .06, (.17, .14, .17), 1.0, bevel=.02, g=g); K.tube("timber", [c, c + UP * h], [.032, .020], np.array([1.2, 1.12, 1.0]), 9, g=g); K.rock(c + UP * (h + .03), (.075, .075, .075), props.BRASS, "iron", 1, .02, g=g); S, T = np.meshgrid(np.linspace(0, .86, 14), np.linspace(0, 1, 9)); u = S / .86; Y = h - .06 - .54 * T - .10 * u ** 1.4; band = (np.abs(T - .5) < .17)[..., None]; f = np.array([.80, 0, -.60]); P = c + S[..., None] * f + Y[..., None] * UP + np.cross(f, UP) * (.05 * np.sin(u * 7) * u)[..., None]; K.grid("cloth", P, np.stack([S, T * .54], -1), np.where(band, LINEN, SEA), .10 + .75 * u, "cloth", double=True)


def pier(K, x0, x1, z0, z1, y=.02, g="world"):
    """The wooden pier: planks across the way, bearers, piles that stand out a little at the rims."""
    n = int(round((x1 - x0) / .1667)); m = 2
    for i in range(n):
        for j in range(m): a, b = z0 + (z1 - z0) * j / m, z0 + (z1 - z0) * (j + 1) / m; K.box("timber", (x0 + (x1 - x0) * (i + .5) / n, y - .025 + R.uniform(-.003, .003), (a + b) / 2), ((x1 - x0) / n - .011, .050, b - a - .008), vary(np.array([.92, .88, .82]), .085, .012), bevel=.008, g=g, ga=2, cut=.34)
    for z in (z0 + .10, (z0 + z1) / 2, z1 - .10): K.beam("timber", (x0 - .1, y - .13, z), (x1 - .02, y - .13, z), .12, .15, np.array([.56, .50, .44]), g=g)
    for x in np.arange(x0 + .5, x1 + .01, .98):
        for z, o in ((z0 - .055, -1), (z1 + .055, 1)): K.lathe("timber", (x, -2.0, z), [(0, .085), (2.0 + y + .16, .075), (2.0 + y + .19, .045)], np.array([.62, .56, .50]), 10, g=g); K.lathe("timber", (x, y + .02, z), [(0, .086), (.012, .094), (.036, .094), (.048, .086)], np.array([1.3, 1.12, .82]), 10, g=g, cap=(False, False))
    for z in (z0 + .03, z1 - .03): K.beam("timber", (x0, y + .022, z), (x1, y + .022, z), .055, .050, np.array([.74, .66, .58]), g=g)
