"""What the villagers have built: mud-brick houses with flat roofs, awnings, foot bridges, sluices, wells (after the parts of
biome_05_zaharia_hd2d_duet: soft corners, beam ends that stick out, teal doors under round arches, stains, jars on the roof)."""
from kit import *
import props
from flora import ivy, bush, GREEN, OLIVE, LUSH

CREAM, MUD, HONEY = np.array([1.0, .99, .95]), np.array([1.0, .98, .94]), np.array([1.05, 1.0, .92])
C = lambda h: rgb(h) / .78                                                           # tint on the cloth texture
TEAL, SEA, INDIGO, MADDER, SAFFRON, LINEN, OCHRE = C("#2a9ba6"), C("#4fb3a4"), C("#33509c"), C("#b5443a"), C("#d9a03e"), C("#efe3c8"), C("#c07a3e")
DOOR = {k: rgb(v) / rgb("#a18766") for k, v in dict(teal="#2f8f96", indigo="#39559a", madder="#9c4a38", wood="#8a6646").items()}
frS, frN, frW, frE = south, north, west, east                                         # the side a wall looks to
BODIES = []                                                                           # plain boxes that can hide a figure


def flat(K, mat, x0, x1, z0, z1, y, tint=1.0, g="house", st=.25, blend=None, mask=0.0):
    X, Z = np.meshgrid(np.linspace(x0, x1, max(1, int((x1 - x0) / st + .5)) + 1), np.linspace(z0, z1, max(1, int((z1 - z0) / st + .5)) + 1)); K.grid(mat, np.stack([X, 0 * X + y, Z], -1), np.stack([X, Z], -1), tint, mask, g, n=np.broadcast_to(UP, X.shape + (3,)), lock=True, blend=blend)


def door(K, fr, s, w, h, color, g, y=0.0, d=0.0):
    a = Hole(s, y, w, h, "round"); K.reveal("mudwall", fr, a, d, d - .07, .9, g, sill=False); K.fill("timber", fr, a, d - .06, np.asarray(DOOR[color]) * .92, g=g); P, A, B = K.around(a, fr, d); K.sweep("trim", P, A, B, ROLL, (.055, .022), 1.0, g)
    for t in (.28, .66): K.beam("iron", fr(s - w * .44, y + h * t, d - .052), fr(s + w * .44, y + h * t, d - .052), .025, .012, [1.3, 1.1, .8], g=g)
    K.beam("timber", fr(s, y, d - .05), fr(s, y + h - .04, d - .05), .012, .014, .45, up=fr.out, g=g); K.rock(fr(s + w * .10, y + h * .45, d - .035), (.03, .03, .03), props.BRASS, "iron", 0, .02, g); K.box("trim", fr(s, y + .02, d + .05), (w + .14, .05, .12), .95, fr.m, .012, g=g); return a


def window(K, fr, s, y, w, h, g, d=0.0, color="teal", shutter=True, seg="round"):
    a = Hole(s, y, w, h, seg); K.reveal("mudwall", fr, a, d, d - .06, .85, g); K.fill("timber", fr, a, d - .058, .20, g=g)
    for k in np.linspace(-.5, .5, 5)[1:-1]: K.beam("timber", fr(s + k * w, y, d - .035), fr(s + k * w, y + h, d - .035), .012, .012, .8, g=g)
    for k in (.33, .64): K.beam("timber", fr(s - w / 2, y + h * k, d - .03), fr(s + w / 2, y + h * k, d - .03), .012, .012, .8, g=g)
    K.box("timber", fr(s, y - .012, d + .016), (w + .07, .026, .05), .95, fr.m, .006, g=g)
    if shutter:
        for q in (-1, 1): K.box("timber", fr(s + q * (w * .5 + w * .27), y + h * .46, d + .014), (w * .48, h * .94, .018), np.asarray(DOOR[color]), fr.m, .004, g=g, ga=1)
    return a


def awning(K, fr, s0, s1, y, depth, color, stripe=LINEN, poles=True, drop=.16, d=0.0, g="cloth", sag=.05):
    """Cloth from a wall to two thin poles; mask = how freely it hangs."""
    n, m = max(6, int((s1 - s0) / .09)), 7; S, T = np.meshgrid(np.linspace(s0, s1, n + 1), np.linspace(0, 1, m)); u = (S - s0) / (s1 - s0); Y = y - drop * T - sag * np.sin(np.pi * T) * (.6 + .4 * np.sin(np.pi * u)); band = ((S - s0) / .13).astype(int) % 2 == 1; col = np.where(band[..., None], stripe * .96, color); K.grid("cloth", fr(S, Y, d + .01 + depth * T), np.stack([S, T * depth], -1), col, .30 * np.sin(np.pi * T), g, double=True, flip=True)
    e = np.linspace(0, 1, 3); S2, E2 = np.meshgrid(np.linspace(s0, s1, n * 2 + 1), e); scal = .5 + .5 * np.abs(np.sin((S2 - s0) / .13 * np.pi)); K.grid("cloth", fr(S2, y - drop - .085 * E2 * scal, d + .01 + depth + .006), np.stack([S2, E2 * .08], -1), np.where((((S2 - s0) / .13).astype(int) % 2 == 1)[..., None], stripe * .96, color) * .95, .25 + .25 * E2, g, double=True)
    K.beam("timber", fr(s0 - .03, y + .012, d + .012), fr(s1 + .03, y + .012, d + .012), .022, .022, .8, g="house"); K.beam("timber", fr(s0 - .03, y - drop + .008, d + depth), fr(s1 + .03, y - drop + .008, d + depth), .018, .018, .8, g="house")
    if poles:
        for s in (s0 + .015, s1 - .015): K.beam("timber", fr(s, 0, d + depth), fr(s, y - drop, d + depth), .024, .024, .85, g="house")
    else:
        for s in (s0 + .03, s1 - .03): K.beam("timber", fr(s, y - drop - .20, d), fr(s, y - drop, d + depth * .92), .02, .02, .85, g="house")


def canopy_cloth(K, x0, x1, z0, z1, y, color, stripe=None, g="cloth", poles=True):
    """A shade on four poles."""
    n, m = max(6, int((x1 - x0) / .12)), max(6, int((z1 - z0) / .12)); X, Z = np.meshgrid(np.linspace(x0, x1, n + 1), np.linspace(z0, z1, m + 1)); u, v = (X - x0) / (x1 - x0), (Z - z0) / (z1 - z0); sg = np.sin(np.pi * u) * np.sin(np.pi * v); Y = y - .16 * sg + .05 * np.abs(2 * u - 1) * np.abs(2 * v - 1); band = ((Z - z0) / .16).astype(int) % 3 == 1; col = np.where(band[..., None], (LINEN if stripe is None else stripe), color); K.grid("cloth", np.stack([X, Y, Z], -1), np.stack([X, Z], -1), col, .35 * sg, g, double=True)
    for x in (x0, x1):
        for z in (z0, z1): K.beam("timber", (x, 0, z), (x, y + .10, z), .036, .036, .85, g="wood") if poles else None; K.beam("timber", (x, y + .05, z), (x + (.22 if x == x1 else -.22), 0, z + (.16 if z == z1 else -.16)), .010, .010, 1.3, g="wood") if poles else None


def garment(K, fr, s, y, w, h, col, g="cloth", d=0.0):
    """Washing over a line."""
    S, T = np.meshgrid(np.linspace(s - w / 2, s + w / 2, 6), np.linspace(0, 1, 7)); K.grid("cloth", fr(S, y - h * T, d + .012 * np.sin(S * 40) * T), np.stack([S, T * h], -1), np.where((T > .82)[..., None], col * .8, col), T * .8, g, double=True, flip=True)


def line(K, a, b, sag=.06, hang=(), g="house"):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 9); K.tube("timber", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), .006, 1.4, 4, 0, g); fr = Frame(a * [1, 0, 1], b - a); L = np.linalg.norm((b - a)[[0, 2]])
    for s, w, h, col in hang: q = s / L; garment(K, fr, s, a[1] + (b[1] - a[1]) * q - np.sin(np.pi * q) * sag, w, h, col)


def jar(K, c, h=.24, tint=(1.0, .86, .72), g="house", mat="mudwall"): K.lathe(mat, c, [(0, .30 * h), (.10 * h, .40 * h), (.42 * h, .50 * h), (.72 * h, .34 * h), (.84 * h, .20 * h), (.93 * h, .22 * h), (1.0 * h, .28 * h), (1.0 * h, .20 * h), (.90 * h, .15 * h)], np.asarray(tint), 14, g=g, cap=(True, True))


def house(K, x0, x1, z0, z1, h, skin="plaster", S=(), W=(), E=(), N=(), color="teal", awnS=None, awnW=None, y=0.0, g="house", body=True, inset=.035, hatch=True, viga=True, foot="adobe"):
    """S, W, E, N: lists of ("door", s, w, h) or ("win", s, y, w, h); s counts from the left corner of that wall as one looks at it."""
    x0, x1, z0, z1 = x0 + inset, x1 - inset, z0 + inset, z1 - inset; t = CREAM if skin == "plaster" else MUD if skin == "mudwall" else HONEY; t = t * R.uniform(.95, 1.04); top = y + h; pr = .15; rim = .075
    for name, fr, a, L, items in (("S", frS(z1), x0, x1 - x0, S), ("W", frW(x0), z0, z1 - z0, W), ("E", frE(x1), -z1, z1 - z0, E), ("N", frN(z0), -x1, x1 - x0, N)):
        holes = []
        for it in items: holes.append(door(K, fr, a + it[1] * L, it[2], it[3], color, g, y) if it[0] == "door" else window(K, fr, a + it[1] * L, y + it[2], it[3], it[4], g, color=color, shutter=len(it) < 6))
        K.wall(skin, fr, a, a + L, y - .06, top + pr, holes, 0, t, g); K.panel(foot, fr, a - .012, a + L + .012, y - .06, y + .07, .014, .95, g) if not any(i[0] == "door" for i in items) else [K.panel(foot, fr, p, q, y - .06, y + .07, .014, .95, g) for p, q in ((a - .012, holes[0].c - holes[0].w / 2 - .05), (holes[-1].c + holes[-1].w / 2 + .05, a + L + .012))]
        K.panel(skin, Frame(fr(a, 0, -rim), fr.r * -1), -L, 0, top, top + pr, 0, t * .96, g)
        if viga and name in "SW":
            m = max(2, int(L / .21)); [K.beam("timber", fr(a + L * (i + .5) / m, top - .085, -.02), fr(a + L * (i + .5) / m, top - .085, .085 + R.uniform(0, .03)), .042, .042, np.array([.62, .56, .50]) * R.uniform(.85, 1.15), bevel=.012, g=g) for i in range(m)]
    P = [(x0, z0), (x0, z1), (x1, z1), (x1, z0)]; cap = np.array([(-.02, 0), (.022, .012), (.026, .05), (.0, .075), (-rim - .0, .075), (-rim - .02, .05), (-rim - .016, .0)]); K.ledge("mudwall" if skin != "plaster" else "plaster", P, top + pr - .03, cap, 1.0, t * 1.03, g, closed=True)
    for x, z in P: K.lathe(skin, (x + (.016 if x == x0 else -.016), y - .05, z + (.016 if z == z0 else -.016)), [(0, .026), (h + pr + .04, .026)], t, 10, g=g, cap=(False, True))
    flat(K, "mudwall", x0 + rim, x1 - rim, z0 + rim, z1 - rim, top, MUD * 1.05, g, .2); sp = frS(z1); K.beam("timber", sp(x0 + (x1 - x0) * .9, top + .02, -.05), sp(x0 + (x1 - x0) * .9, top - .01, .16), .05, .035, .8, g=g) if len(S) else None
    if awnS: a0, a1, yy, dp, col = awnS; awning(K, frS(z1), x0 + a0 * (x1 - x0), x0 + a1 * (x1 - x0), y + yy, dp, col, poles=False)
    if awnW: a0, a1, yy, dp, col = awnW; awning(K, frW(x0), z0 + a0 * (z1 - z0), z0 + a1 * (z1 - z0), y + yy, dp, col, poles=False)
    if body: BODIES.append(["house_%d" % len(BODIES), x0, x1, y, top + pr, z0, z1])
    return top


def dome(K, c, r, g="house", tint=None): K.lathe("plaster", c, [(0, r * 1.04), (.06, r * 1.04), (.06, r)] + [(.06 + r * .95 * np.sin(a), r * np.cos(a)) for a in np.linspace(.12, 1.45, 8)] + [(.06 + r * 1.0, .02), (.06 + r * 1.28, .012)], CREAM if tint is None else tint, 24, g=g)


def bridge(K, x, z, along, g="world", y=.028, n=6):
    """Planks over one tile of water; along = the way people walk ("x" or "z")."""
    c = np.array([x + .5, 0, z + .5]); m = np.eye(3) if along == "z" else ry(90); K.at = (m, c)
    for s in (-.40, .40): K.beam("timber", (s, y - .075, -.62), (s, y - .075, .62), .10, .09, np.array([.62, .56, .52]), g=g)
    for i in range(n * 2): q = -.56 + 1.12 * (i + .5) / (n * 2); K.box("timber", (R.uniform(-.012, .012), y - .012 + R.uniform(-.004, .004), q), (.96 + R.uniform(-.03, .03), .032, .083), vary(np.array([1.06, 1.0, .92]), .12), ry(R.uniform(-1.2, 1.2)), .008, g=g, ga=0)
    for s in (-.455, .455):
        K.beam("timber", (s, y + .025, -.55), (s, y + .025, .55), .045, .040, np.array([.80, .72, .64]), g=g)
        for q in (-.60, .60): K.lathe("timber", (s, -.05, q), [(0, .036), (.24, .032), (.26, .015)], np.array([.74, .66, .58]), 8, g=g); K.tube("cloth", [(s - .03, .13, q), (s, .135, q + .034), (s + .03, .13, q)], .010, LINEN * .8, 5, g=g)
    K.at = None


def sluice(K, a, b, g, lift, closed_y=.06):
    """A lifting board between a and b (x, z) in a wooden frame. The board is its own body (group g) and is moved by the stage; lift = its height in the
    laid-out position (0 = shut)."""
    a, b = np.array([a[0], 0, a[1]], float), np.array([b[0], 0, b[1]], float); d = unit(b - a); L = np.linalg.norm(b - a); fr = Frame(a, d)
    for s in (.035, L - .035): K.box("trim", fr(s, .02, 0), (.13, .14, .20), .98, fr.m, .014); K.box("timber", fr(s, .20, 0), (.065, .56, .075), np.array([.72, .62, .54]), fr.m, .010, ga=1)
    K.beam("timber", fr(-.03, .485, 0), fr(L + .03, .485, 0), .075, .055, np.array([.78, .68, .58])); K.lathe("timber", fr(L / 2, .445, .05), [(0, .028), (.09, .028)], .9, 8, rot=rx(90))
    for i in range(3): K.box("timber", fr(L / 2, closed_y + lift - .055 - i * .135, 0), (L - .10, .130, .034), np.array([.40, .74, .74]) * 1.5 if i == 0 else np.array([.86, .78, .68]) * R.uniform(.9, 1.1), fr.m, .007, g=g, ga=0)
    for s in (L * .32, L * .68): K.box("iron", fr(s, closed_y + lift - .19, .020), (.026, .38, .010), 1.0, fr.m, .003, g=g)
    K.box("timber", fr(L / 2, closed_y + lift + .14, 0), (.036, .30, .026), .85, fr.m, .006, g=g, ga=1)


def wind_tower(K, x, z, w, h, g="house"):
    house(K, x, x + w, z, z + w, h, "mudwall", S=(("win", .5, h * .30, .2, .3),), W=(("win", .5, h * .5, .2, .3),), body=False, color="teal")
    for fr, a in ((frS(z + w - .03), x), (frW(x + .03), z)):
        for k in range(3): s = a + w * (k + .5) / 3; K.box("timber", fr(s, h * .86, .004), (w * .15, h * .16, .01), .22, fr.m, .001, g=g)


def well(K, c, r=.34, g="world"):
    c = np.asarray(c, float); K.lathe("trim", c, [(-.05, r * 1.25), (.05, r * 1.25), (.05, r), (.30, r), (.33, r * 1.06), (.36, r * 1.02), (.36, r * .76), (.02, r * .76)], .98, 18, g=g, cap=(False, True))
    for s in (-1, 1): K.beam("timber", c + [s * r * 1.05, 0, 0], c + [s * r * 1.05, .92, 0], .05, .05, .8, g=g)
    K.beam("timber", c + [-r * 1.3, .90, 0], c + [r * 1.3, .90, 0], .05, .05, .8, g=g); K.tube("timber", [c + [0, .88, 0], c + [0, .48, 0]], .008, 1.5, 4, g=g); K.lathe("timber", c + [0, .36, 0], [(0, .055), (.12, .07), (.12, .055)], .9, 10, g=g)
