"""What the forest people have built and what they found: the crescent hall with its curved roofs, round houses, covered walks whose pillars branch like
trees, the ring of moon-white stones (older than anybody knows: it carries no writing), steps, walls, gates, look-outs in the trees, the root that
serves as a bridge. Only the sides the fixed camera can see are worked out (it looks north-north-east): south, west and top."""
from goods import *

JETS, POOLS, STREAMS = [], [], []            # falling water, round basins, pieces of the brook


class Bow(Drum):
    """The hollow side of a round wall, seen from its middle: s runs from the left (west) to the right, a0 degrees east of north at s = 0."""
    def __init__(self, c, r, a0): self.c, self.rad, self.taper, self.a0 = np.asarray(c, float), r, 0.0, np.radians(a0)
    def ang(self, s): return self.a0 + np.asarray(s, float) / self.rad
    def nrm(self, s): a = self.ang(s); return np.stack([-np.sin(a), 0 * a, np.cos(a)], -1)
    def __call__(self, s, y, d=0.0): s, y, d = np.broadcast_arrays(np.asarray(s, float), np.asarray(y, float), np.asarray(d, float)); a = self.ang(s); r = self.rad - d; return self.c + np.stack([np.sin(a) * r, y, -np.cos(a) * r], -1)


def polar(c, r, a, y=0.0): a = np.radians(a); return np.array([c[0] + np.sin(a) * r, c[1] + y, c[2] - np.cos(a) * r])


def wedge(M, c, r0, r1, a0, a1, y0, y1, g="shade", n=6):
    """A plain curved body between two radii and two headings."""
    a = np.radians(np.linspace(a0, a1, n + 1)); V = np.concatenate([np.stack([c[0] + np.sin(a) * r, 0 * a + c[1] + y, c[2] - np.cos(a) * r], 1) for r, y in ((r0, y0), (r1, y0), (r1, y1), (r0, y1))]); m = n + 1; F = []
    for i in range(n):
        for p, q in ((0, 1), (1, 2), (2, 3), (3, 0)): F += [[p * m + i, p * m + i + 1, q * m + i + 1], [p * m + i, q * m + i + 1, q * m + i]]
    F += [[0, m, 2 * m], [0, 2 * m, 3 * m], [n, 2 * m + n, m + n], [n, 3 * m + n, 2 * m + n]]; M.cast(V, F, g)


def sector(M, kind, c, r0, r1, a0, a1, y, tint, n=14, k=4, g="flat"): a = np.radians(np.linspace(a0, a1, n + 1)); r = np.linspace(r0, r1, k); P = np.stack([c[0] + np.sin(a)[None] * r[:, None], np.full((k, n + 1), c[1] + y), c[2] - np.cos(a)[None] * r[:, None]], -1); M.sheet(kind, P, tint, g=g, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] > 0, uv=P[..., [0, 2]], shadow=False)


# --- roofs that curve ----------------------------------------------------------------------------------------------------------------------------------
def scales(M, fn, rows, across, seed=0, g="world", base=CLAY, under=True, lift=.022):
    """Shingles cut like leaves on any curved surface. fn(u, v) -> points, u 0..1 along the eave, v 0 ridge .. 1 eave. across(v) = shingles in a row there."""
    r = np.random.default_rng(seed + 900); far = g != "world"; rows = max(3, rows // 2) if far else rows; S = []
    for j in range(rows):
        v1 = (j + 1) / rows; v0 = max(v1 - 1.55 / rows, 0); m = max(2, int(round(across(v1) / (2 if far else 1)))); o = .5 * (j % 2); e = np.clip((np.arange(m + 1) - o + (1 if o else 0) * 0) / m, 0, 1); e = np.unique(np.concatenate([e, [1.0]])); S += [(a, b, v0, v1 + r.uniform(-.012, .012) / rows * 8 * .1) for a, b in zip(e[:-1], e[1:]) if b - a > .15 / m]
    S = np.array(S); K = len(S); a, b, v0, v1 = S.T; w = b - a; m = (a + b) / 2; e = 1e-3; nrm_ = lambda u, v: (lambda n: n * np.sign(n[..., 1:2] + 1e-6))(unit(np.cross(fn(np.minimum(u + e, 1), v) - fn(np.maximum(u - e, 0), v), fn(u, np.minimum(v + e, 1)) - fn(u, np.maximum(v - e, 0)))))
    vs = v0 + (v1 - v0) * .68; U = np.stack([a + w * .02, b - w * .02, b - w * .02, m, a + w * .02], 1); V_ = np.stack([v0, v0, vs, v1, vs], 1); D = np.stack([0 * a, 0 * a, 0 * a + lift, 0 * a + lift * 1.25, 0 * a + lift], 1) + r.uniform(0, .008, K)[:, None]; N0 = nrm_(m, (v0 + v1) / 2); P = fn(U, V_) + N0[:, None] * D[..., None]; dn = unit(fn(m, np.minimum(v1, 1)) - fn(m, v0)); sd = unit(np.cross(N0, dn)); bow = np.array([-.22, .22, .26, 0, -.26])
    nn = unit(N0[:, None] + .10 * dn[:, None] + bow[None, :, None] * sd[:, None] * np.sign((sd * (fn(b, v0) - fn(a, v0))).sum(-1))[:, None, None]); q = r.random(K)[:, None]; patch = fbm(P[:, 3] * .55, 2, 61)[:, None]; hue = np.where(q < .46, base, np.where(q < .66, base * [.86, .98, 1.06], np.where(q < .84, base * [1.18, 1.08, .92], np.where(q < .95, base * [1.10, 1.18, 1.14], base * [1.30, 1.22, .96])))); T = hue * r.uniform(.86, 1.12, (K, 1)) * (.86 + .30 * patch); mo = np.clip((patch - .60) * 5, 0, .6); T = T * (1 - mo) + MOSSY * 1.05 * mo
    i = np.arange(K)[:, None] * 5; F = np.concatenate([i + f for f in ([0, 1, 2], [0, 2, 4], [4, 2, 3])]); ru = np.round(r.random((K, 1, 2)) * 200) / 54; L = np.stack([U * 3.0, V_ * 2.0], -1) + ru; M.add("tile", P.reshape(-1, 3), nn.reshape(-1, 3), L.reshape(-1, 2), F, np.repeat(np.clip(T, 0, 1), 5, 0), 0.0, g, shadow=False)
    if under: u, v = np.linspace(0, 1, 15), np.linspace(0, 1, 9); G = fn(u[None], v[:, None]) - .012 * UP; n = np.cross(G[4, 5] - G[4, 4], G[5, 4] - G[4, 4]); M.sheet("tile", G, base * .42, g=g, flip=n[1] > 0, shadow=False)


def swoop(v, up=.10): v = np.clip(np.asarray(v, float), 0, 1); return (1 - v) ** 1.75 + up * np.clip((v - .72) / .28, 0, 1) ** 2      # the hollow line of the roofs: steep above, lying flat below, the eave turned up


# --- pillars that branch ----------------------------------------------------------------------------------------------------------------------------------
def branches(M, fr, s0, s1, n, y0, top, d=0.0, seed=0, g="world", tint=MOON, w=.075, ends=(True, True), fork=.52):
    """木立の柱: n bays between pillars like young trees; each sends two boughs up, which meet in points between them."""
    p = (s1 - s0) / n; t = np.linspace(0, 1, 9); h = top - y0; q = tone(tint, .03)
    for i in range(n + 1):
        s = s0 + i * p + (.09 if i == 0 else -.09 if i == n else 0); M.lathe("trim", fr(np.array(s), np.array(y0), np.array(d)), [(0, w * 2.0), (.07, w * 1.9), (.13, w * 1.15), (h * fork * .6, w * .92), (h * fork, w * 1.0)], q, 9, g=g)
        for sg in (-1, 1):
            if i == 0 and sg < 0 or i == n and sg > 0: continue
            x = s + sg * (p / 2) * t ** 1.55 * (1 + .0 * t); y = y0 + h * fork * .92 + (h * (1 - fork * .92)) * np.sin(t * np.pi / 2) ** .92; M.tube("trim", fr(x, y, d + 0 * t), np.interp(t, [0, 1], [w * .92, w * .46]), q, 7, g=g)
        k = np.linspace(0, 1, 5); M.tube("trim", fr(s + 0 * k, y0 + h * (fork + (1 - fork) * k), d + 0 * k), np.interp(k, [0, 1], [w * .66, w * .40]), q, 6, g=g, shadow=False)


def moon_window(M, fr, s, y, w=.40, h=.86, g="world", glow=.9, d=0.0, ribs=True):
    """A pointed window of small panes between two boughs."""
    f = fr if not isinstance(fr, Drum) else tangent(fr, s); s_ = s if f is fr else 0.0; A = Arch(s_, w / 2, y + h * .56, y + h, y); L = A.line(6); M.plate("lattice", f, L, 0, rgb("#e6dfc4"), d + .012, mask=glow, g=g, exact=True, shadow=False); O = A.line(6, .045); P = f(np.append(O[:, 0], O[0, 0]), np.append(O[:, 1], O[0, 1]), d + .03 + 0 * np.append(O[:, 0], 0)); M.tube("trim", P, .030, tone(MOON, .03), 5, g=g, shadow=False)
    if ribs: M.tube("trim", f(np.full(4, s_), np.linspace(y, y + h * .95, 4), np.full(4, d + .028)), .012, MOON * .95, 4, g=g, shadow=False)
    return f(np.array(s_), np.array(y + h * .5), np.array(d + .30))


def moon_door(M, fr, s, w=.86, h=1.62, tint=JADE, g="world", d=0.0, y0=0.0):
    """A pointed door taller than a man: green boards, a leaf of gold for a handle, boughs of white stone round it."""
    f = fr if not isinstance(fr, Drum) else tangent(fr, s); s_ = s if f is fr else 0.0; A = Arch(s_, w / 2, y0 + h * .58, y0 + h, y0); M.plate("paint", f, A.line(7), 0, tone(tint, .04), d + .014, g=g, shadow=False); [M.plate("paint", f, np.array([(q - .012, y0 + .04), (q + .012, y0 + .04), (q + .012, y0 + h * .74), (q - .012, y0 + h * .74)]), .008, tint * .62, d + .016, g=g, shadow=False) for q in s_ + w * np.array([-.26, 0, .26])]; [M.plate("gold", f, P * [1, 1] + [s_ + w * .20, y0 + h * .44], .012, GOLD, d + .02, g=g, shadow=False) for P in leaves3(.17)]
    for k, r_ in ((.055, .050), (.13, .030)): O = A.line(7, k); M.tube("trim", f(O[:, 0], O[:, 1], np.full(len(O), d + .045 - k * .1)), r_, tone(MOON, .03), 6, g=g, shadow=False)
    return Arch(s, w / 2, y0 + h * .58, y0 + h, y0)


# --- the crescent hall ---------------------------------------------------------------------------------------------------------------------------------
def wing(M, c, r0, r1, a0, a1, y0, foot, h=2.25, rise=1.55, bays=4, seed=0, tag="", doors=(1,), g="world", walk=.92, ends="wr", over=.40, windows=True, lit=1.0):
    """弧の翼: a part of a ring under one curved roof. Its hollow side is an open walk behind branching pillars, warm windows and doors in its shade."""
    M.tag = tag; near_ = g == "world"; L = np.radians(a1 - a0) * r0; f = Bow((c[0], c[1], c[2]), r0, a0); b = Bow(c, r0 + walk, a0); Lb = np.radians(a1 - a0) * (r0 + walk); p = L / bays; sg = "shade" if near_ else "shadefar"; top = y0 + h
    if y0 - foot > .12: wall(M, f, 0, L, foot - .15, y0 - .10, STONE * .98, course=.24, brick=.46, seed=seed, spread=.09, bulge=.028, g=g); ledge(M, f, 0, L, y0 - .10, .07, .12, MOON, .62, g=g, back=.32, seed=seed, shadow=False, bevel=.025)
    sector(M, "pave", c, r0 + .02, r0 + walk + .04, a0, a1, y0 - .005, PAVE * 1.03, g="flat" if near_ else g); branches(M, f, 0, L, bays, y0, top - .06, -.14, seed, g)
    HS = []; plaster(M, b, 0, Lb, y0, top + .02, HS, g, tint=PLASTER * .97, seed=seed)
    for i in range(bays):
        s = (i + .5) * Lb / bays
        if i in doors: moon_door(M, b, s, tint=JADE if i % 2 else rgb("#4d6b78"), g=g, y0=y0)
        elif windows: moon_window(M, b, s, y0 + .52, .46, 1.05, g, 1.0)
        if i % 2 == seed % 2: q = glass_lantern(M, f(np.array((i + .5) * p), np.array(top - .10), np.array(-walk * .52)), .24, g, i, .10); lamp(q, .95 * lit, 3.6, .07)
        else: lamp(here(M, b(np.array(s), np.array(y0 + 1.1), np.array(.35))), .45 * lit, 2.6, .12, halo=False)
    sector(M, "board", c, r0 - .02, r0 + walk, a0, a1, top - .02, OLDWOOD * .7, g="flat" if near_ else g); n = 24; s = np.linspace(-.03, L + .03, n); M.bar("trim", f(s, np.full(n, top + .03), np.full(n, -.12)), .17, .17, tone(MOON, .03), up=UP, bevel=.02, g=g)
    rm = (r0 + r1) / 2 + .18; e = np.degrees(.30 / r0); y1 = top + .06; eave = r0 - over
    def sheet_(u, v, inner=True): u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); a = np.radians(a0 - e + (a1 - a0 + 2 * e) * u); r = rm + ((eave if inner else r1 + .30) - rm) * v; return np.stack([c[0] + np.sin(a) * r, c[1] + y1 + rise * swoop(v), c[2] - np.cos(a) * r], -1)
    arc_ = np.radians(a1 - a0 + 2 * e); scales(M, sheet_, 12, lambda v: arc_ * (rm + (eave - rm) * v) / .235, seed, g); u = np.linspace(0, 1, 13); v = np.linspace(0, 1, 7); G = sheet_(u[None], v[:, None], False); M.sheet("tile", G, CLAY * .8, g=g, flip=np.cross(G[2, 5] - G[2, 4], G[3, 4] - G[2, 4])[1] > 0, shadow=False)
    M.tube("gold", sheet_(np.linspace(0, 1, 26), 0.0) + UP * .03, .055, GOLD * .94, 7, g=g, shadow=False); M.tube("trim", sheet_(np.linspace(0, 1, 26), 1.0) - UP * .025, .042, tone(MOON, .02), 6, g=g, shadow=False)
    for k, u_ in ((0, 0.0), (1, 1.0)):                                                             # verges and what stands at their upper end: a leaf that uncurls
        V_ = np.linspace(0, 1, 12); T = sheet_(u_, V_); M.tube("trim", T, .050, tone(MOON, .02), 6, g=g, shadow=False); tp = sheet_(u_, 0.0); d = unit((sheet_(0.0, 0.0) - sheet_(.02, 0.0)) if k == 0 else (sheet_(1.0, 0.0) - sheet_(.98, 0.0))); w_ = np.linspace(0, 1, 9); M.tube("gold", tp + np.outer(.30 * np.sin(w_ * 2.7), d) + np.outer(.42 * w_ ** .8 - .06 * w_ ** 4, UP), .045 * (1.1 - .85 * w_), GOLD, 6, g=g, shadow=False)
    for k, a_ in ((0, a0), (1, a1)):                                                              # the ends: lime under the curve of the roof, a tall window
        if ("w" if k == 0 else "r") not in ends: continue
        o = polar(c, r1 if k == 0 else r0 + walk * .0, a_, 0); rad = unit(np.array([np.sin(np.radians(a_)), 0, -np.cos(np.radians(a_))])); fe = Frame(o, -rad if k == 0 else rad); D = r1 - r0; q = np.linspace(0, D, 11); rr = (r1 - q) if k == 0 else (r0 + q); prof = np.where(rr < rm, rise * swoop(np.clip((rm - rr) / (rm - eave), 0, 1)), rise * swoop(np.clip((rr - rm) / (r1 + .30 - rm), 0, 1))); poly = np.concatenate([[(0, foot - .15)], np.stack([q, y1 - .02 + prof], 1), [(D, foot - .15)]]); M.plate("plaster", fe, poly, 0, PLASTER * .985, g=g, shadow=False)
        if y0 - foot > .12: wall(M, fe, 0, D, foot - .15, y0 - .02, STONE * .98, course=.24, brick=.46, seed=seed + 3, spread=.09, bulge=.028, g=g, back=False)
        moon_window(M, fe, D * .5, y0 + .55, .56, 1.25, g, 1.0); moon_window(M, fe, D * .5, top + .16, .30, .52, g, .8, ribs=False); lamp(here(M, fe(np.array(D * .5), np.array(y0 + 1.1), np.array(.4))), .55 * lit, 2.8, .12, halo=False); [M.tube("trim", fe(np.array([x, x]), np.array([y0, y1 + .1]), np.array([.02, .02])), .055, tone(MOON, .03), 6, g=g, shadow=False) for x in (.06, D - .06)]; ledge(M, fe, 0, D, y0 - .02, .05, .10, MOON, .8, g=g, seed=seed, shadow=False)
    wedge(M, c, r0 + walk, r1, a0, a1, foot - .1, top, sg); wedge(M, c, r0 - .05, r0 + walk, a0, a1, top - .1, top, sg, 4); [M.solid(q[0] - .09, c[1] + y0, q[2] - .09, q[0] + .09, c[1] + y0 + h * .55, q[2] + .09, sg) for q in (f(np.array(i * p), np.array(0.), np.array(-.14)) for i in range(bays + 1))]
    if foot < y0 - .1: wedge(M, c, r0 + .02, r0 + walk, a0, a1, foot - .1, y0 - .02, sg, 4)
    m = 7; U_, V_ = np.meshgrid(np.linspace(0, 1, m), [0, .45, 1.0]); A, B = sheet_(U_, V_), sheet_(U_, V_, False); [M.cast(Q.reshape(-1, 3), [t for i in range(2) for j in range(m - 1) for t in ([i * m + j, i * m + j + 1, i * m + m + j + 1], [i * m + j, i * m + m + j + 1, i * m + m + j])], sg) for Q in (A, B)]; M.tag = ""


def spire(M, c, r, y0, foot=None, h=3.4, rise=2.6, seed=0, tag="", g="world", door_=False, over=.42, wins=2, face=-30.0, span=230.0, lit=1.0, gem=True):
    """円塔、丸い家: a round room under a pointed hollow roof. c = middle on the ground (x, z are the middle, y the level y0 counts from)."""
    M.tag = tag; foot = y0 if foot is None else foot; near_ = g == "world"; sg = "shade" if near_ else "shadefar"; dr = Drum(c, r); a0, a1 = np.radians(face - span / 2), np.radians(face + span / 2); s0, s1 = a0 * r, a1 * r; top = y0 + h
    if y0 > foot + .1: wall(M, dr, s0, s1, foot - .15, y0, STONE, course=.24, brick=.42, seed=seed, spread=.09, bulge=.028, g=g)
    wall(M, dr, s0, s1, y0, y0 + .42, STONE * 1.02, course=.21, brick=.40, seed=seed + 1, spread=.07, bulge=.022, g=g); ledge(M, dr, s0, s1, y0 + .42, .04, .07, MOON, .46, g=g, seed=seed, shadow=False); m = max(5, int(span / 40)); q = np.linspace(s0, s1, m + 1); at = np.radians(face + np.arange(-2, 3) * 52.0) * r; plaster(M, dr, s0, s1, y0 + .49, top, (), g, tint=PLASTER, seed=seed)
    t = np.linspace(0, 1, 8); lv = [.62] if h < 2.9 else [.62, h * .56]
    for k in range(m + 1):                                                                         # boughs of white stone climb the wall and part under the eave
        s = q[k]; M.tube("trim", dr(s + 0 * t, y0 + .45 + (h - .75) * t, .025 + 0 * t), .045, tone(MOON, .03), 6, g=g, shadow=False); [M.tube("trim", dr(s + sg_ * (q[1] - q[0]) / 2 * t ** 1.5, y0 + h - .78 + .74 * np.sin(t * 1.57), .025 + 0 * t), .034, tone(MOON, .03), 5, g=g, shadow=False) for sg_ in (-1, 1) if (k > 0 or sg_ > 0) and (k < m or sg_ < 0)]
    for k in range(m):
        s = (q[k] + q[k + 1]) / 2; mid_ = abs(np.degrees(s / r) - face) < 180 / m
        if door_ and mid_: moon_door(M, dr, s, .82, 1.60, g=g, y0=y0, d=.01); continue
        for j, y in enumerate(lv[:wins]): lamp(here(M, moon_window(M, dr, s, y0 + y, .36, .84, g, .95, .01)), .32 * lit, 2.3, .14, halo=False) if (k + j) % 2 == 0 or h < 2.9 else None
    n = 40 if near_ else 16; aa = np.linspace(a0 - .1, a1 + .1, n); M.tube("trim", np.stack([c[0] + np.sin(aa) * (r + .02), 0 * aa + c[1] + top - .02, c[2] + np.cos(aa) * (r + .02)], 1), .075, tone(MOON, .02), 6, g=g, shadow=False)
    def fn(u, v): u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); a = a0 - .2 + (a1 - a0 + .4) * u; w = (r + over) * np.clip(v, .012, 1); return np.stack([c[0] + np.sin(a) * w, c[1] + top + .02 + rise * swoop(v, .07), c[2] + np.cos(a) * w], -1)
    scales(M, fn, 15 if rise > 2 else 12, lambda v: (a1 - a0 + .4) * (r + over) * v / .235 + 2, seed, g); M.tube("trim", fn(np.linspace(0, 1, n), 1.0) - UP * .02, .038, tone(MOON, .02), 6, g=g, shadow=False); y1 = c[1] + top + rise; [M.tube("gold", fn(u, np.linspace(.03, 1, 9)) + UP * .035, np.linspace(.028, .034, 9), GOLD * .95, 5, g=g, shadow=False) for u in np.linspace(.10, .90, 5)]
    M.lathe("gold", (c[0], y1 - .12, c[2]), [(0, .13), (.10, .10), (.22, .045), (.52, .025)], GOLD, 8, g=g, shadow=False)
    if gem: crystal(M, (c[0], y1 + .56, c[2]), .34, .085, CRYSTAL, 1.0, g=g); lamp(here(M, (c[0], y1 + .56, c[2])), .7 * lit, 3.0, .09)
    M.cast(*cone(np.array([c[0], c[1], c[2]]), [(foot - .1, r), (top, r), (top + .02, r + over), (top + rise * .34, (r + over) * .46), (top + rise, .05)], 12), sg); M.tag = ""


def hall(M, c=(15.5, 0.0, 11.0), tag="hall."):
    """三日月の館: two wings of a ring, the lower one on the terrace, the upper one on the level of the sanctuary, a round tower where they meet."""
    wing(M, c, 6.98, 9.15, 12.9, 28.6, 2.02, 1.0, 2.15, 1.45, 2, 2, tag, (1,), ends="w"); wing(M, c, 6.98, 9.25, 34.5, 71.0, 1.02, .95, 2.15, 1.65, 5, 5, tag, (0, 3), ends="r"); t = polar(c, 7.92, 31.0); spire(M, (t[0], 0.0, t[2]), 1.18, 2.0, .95, 3.05, 2.5, 7, tag, wins=2, span=250)


# --- the ring of stones -----------------------------------------------------------------------------------------------------------------------------------
def stele(M, c, h=2.4, w=.66, d=.26, yaw=0.0, seed=0, vein=True, g="world", tint=MOON, sink=.15):
    """月白の石碑: a slab like a tall leaf, smooth as if water had passed over it for an age. A thin vein in it keeps the moon. It bears no sign of any kind."""
    r = np.random.default_rng(seed + 21)
    with Put(M, c, yaw):
        t = np.linspace(0, 1, 9); hw = w / 2 * np.interp(t, [0, .35, .75, .92, 1], [.92, 1.0, .86, .52, .10]); y = -sink + (h + sink) * t; sk = .05 * np.sin(t * 3 + seed); P = np.concatenate([np.stack([hw + sk, y], 1), np.stack([-hw + sk, y], 1)[::-1]]); f = south(0, 0, -d / 2); M.plate("trim", f, P, d, tone(tint, .025, .008), bevel=.045, g=g)
        if vein: k = np.linspace(.16, .86, 9); x = .05 * np.sin(k * 3 + seed) + .035 * np.sin(k * 11 + seed * 2); q = np.concatenate([np.stack([x + .014, -sink + (h + sink) * k], 1), np.stack([x - .014, -sink + (h + sink) * k], 1)[::-1]]); M.plate("glow", f, q, .008, CRYSTAL, d - .002, mask=.75, g=g, shadow=False)
        M.solid(-w * .46, -.1, -d / 2, w * .46, h * .86, d / 2); [M.rock((x, .02, d / 2 + .02), (r.uniform(.24, .4), .20, .24), tone(MOSSY * .95, .07), sub=2, cuts=2, shadow=False) for x in (-w * .42, w * .36)]


def ring_at(q, c=(12.0, 2.45), rx_=2.58, rz_=2.02, p=3.2):
    """Points on the horseshoe round the sanctuary: q = degrees east of north."""
    a = np.radians(np.asarray(q, float)); s, k = np.sin(a), np.cos(a); n = (np.abs(s) ** p + np.abs(k) ** p) ** (-1 / p); return np.stack([c[0] + rx_ * s * n, c[1] - rz_ * k * n], -1)


def moonring(M, y=2.0, tag="ring."):
    """月白の石環: seven tall stones and the bands of stone that join them, open to the south. In the middle of the floor lies a disc of the same stone."""
    M.tag = tag; A = np.array([-106, -62, -31, 0, 31, 62, 106.0]); H_ = [1.75, 2.35, 2.75, 3.2, 2.75, 2.35, 1.75]
    for i, (a, h) in enumerate(zip(A, H_)): p = ring_at(a); yaw = [90, 58, 14, 0, -14, -58, -90][i]; stele(M, (p[0], y, p[1]), h, .74 if i == 3 else .64, .26, yaw * .72, i)
    q = np.linspace(-118, 118, 46); P = ring_at(q); d = np.full(len(q), .0); M.bar("trim", np.stack([P[:, 0], d + y + .15, P[:, 1]], 1), .34, .34, tone(PALE * 1.02, .02), bevel=.05); [M.solid(P[i][0] - .17, y, P[i][1] - .17, P[i][0] + .17, y + .32, P[i][1] + .17) for i in range(0, 46, 3)]
    for a, b, h in ((-62, -31, 2.05), (-31, 0, 2.42), (0, 31, 2.42), (31, 62, 2.05)): s = np.linspace(a, b, 9); e = ring_at(s); u = np.linspace(-1, 1, 9); M.bar("trim", np.stack([e[:, 0], y + h - .30 * u ** 2, e[:, 1]], 1), .20, .17, tone(MOON, .02), bevel=.035); body_line(M, np.stack([e[::2, 0], y + h - .30 * u[::2] ** 2, e[::2, 1]], 1), .10, n=4)
    M.tag = ""; p = ring_at(0); lamp((p[0], y + 1.7, p[1] + .5), .9, 4.4, .10, halo=False); [lamp((ring_at(a)[0] * .92 + 12 * .08, y + 1.3, ring_at(a)[1] * .9 + .25), .5, 3.2, .10, halo=False) for a in (-62, 62)]


# --- walls, steps, gates, walks -----------------------------------------------------------------------------------------------------------------------------------
def bankwall(M, fr, s0, s1, top, foot=-.9, seed=0, g="world"):
    """銀白の石垣: courses of silver stone with moss in every joint, cap stones worn round."""
    wall(M, fr, s0, s1, foot, top - .14, STONE, course=.25 if g == "world" else .5, brick=.52 if g == "world" else 1.1, seed=seed, spread=.10, bulge=.045, bevel=.024, g=g); ledge(M, fr, s0, s1, top - .14, .07, .15, PALE, .74, g=g, back=.34, seed=seed, shadow=False, bevel=.032, chip=.10)


def flight(M, x0, x1, z0, z1, lo, hi, seed=1, n=5, cheeks=True):
    """石段: steps between low cheeks whose heads are worn round like river stones."""
    stairs(M, x0, x1, z0, z1, lo, hi, n, seed=seed)
    for x in ((x0 - .10, x1 + .10) if cheeks else ()): t = np.linspace(0, 1, 7); M.bar("trim", np.stack([0 * t + x, hi + .10 - (hi - lo) * np.clip(t * 1.1 - .02, 0, 1) + .05 * np.sin(t * np.pi), z0 - .02 + (z1 - z0 + .10) * t], 1), .20, .30, tone(PALE, .03), bevel=.05); M.lathe("trim", (x, lo - .15, z1 + .06), [(0, .14), (.34, .14), (.44, .11), (.50, .03)], tone(PALE, .03), 10)


def slope_wall(M, fr, s0, s1, y0, y1, seed=0): wall(M, fr, s0, s1, y0 - .1, y1 - .10, course=.24, brick=.50, seed=seed, spread=.10, bulge=.035, bevel=.022, back=True); coping(M, fr, s0, s1, y1 + .03, seed, out=.06, back=.32)


def gallery(M, L=4.0, n=3, depth=1.1, h=2.1, seed=0, tag="walk."):
    """木立の回廊: a covered walk, straight; pieces join side by side."""
    M.tag = tag; f = south(-L / 2, 0, depth / 2); branches(M, f, 0, L, n, 0, h, -.10, seed, w=.066); b = south(-L / 2, 0, -depth / 2 + .10); plaster(M, b, 0, L, 0, h + .3, (), tint=PLASTER * .97, seed=seed); wall(M, b, 0, L, 0, .40, STONE, course=.20, brick=.4, seed=seed, spread=.08, bulge=.02, back=False); [moon_window(M, b, (i + .5) * L / n, .60, .42, .95, "world", .9) for i in range(n)]; M.box("pave", (0, -.03, 0), (L, .08, depth), PAVE * 1.03, bevel=.01, shadow=False)
    def fn(u, v): u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); return np.stack([-L / 2 + L * u, h + .06 + .85 * swoop(v, .09), -depth / 2 - .05 + (depth + .42) * v], -1)
    scales(M, fn, 9, lambda v: L / .235, seed); M.tube("trim", fn(np.linspace(0, 1, 9), 1.0) - UP * .02, .036, MOON, 6, shadow=False); M.tube("gold", fn(np.linspace(0, 1, 9), 0.0) + UP * .03, .045, GOLD * .95, 6, shadow=False); M.bar("trim", [(-L / 2, h + .02, depth / 2 - .10), (L / 2, h + .02, depth / 2 - .10)], .14, .14, tone(MOON, .03)); q = glass_lantern(M, (0, h - .06, .1), .24); lamp(q, 1.0, 3.8, .07)
    M.solid(-L / 2, 0, -depth / 2, L / 2, h + .8, -depth / 2 + .10); G = fn(np.array([0, 1, 1, 0]), np.array([0, 0, 1, 1])); M.cast(G, [[0, 1, 2], [0, 2, 3]]); M.tag = ""


def gate(M, w=2.0, h=3.0, seed=0, tag="gate.", overgrown=True):
    """森の古門: two stones that lean together over the way, held by the roots that have grown round them."""
    M.tag = tag
    for sg in (-1, 1):
        t = np.linspace(0, 1, 9); x = sg * (w / 2 + .32 - .02 * t - (w / 2 + .25) * np.clip((t - .55) / .45, 0, 1) ** 1.9); y = -.15 + (h + .10) * np.sin(t * np.pi / 2) ** .94; M.bar("trim", np.stack([x, y, 0 * t], 1), np.interp(t, [0, .5, 1], [.62, .54, .38]), np.interp(t, [0, 1], [.50, .34]), tone(MOON, .03), up=(0, 0, 1), bevel=.07); body_line(M, np.stack([x, y, 0 * t], 1), np.interp(t, [0, 1], [.27, .18]), n=5); M.rock((sg * (w / 2 + .34), .06, .06), (.95, .42, .82), tone(STONE * .95, .05), sub=2)
        if overgrown:
            for k in range(3): a = np.linspace(0, 1, 11); gnarl(M, np.stack([np.interp(a * (.80 - .17 * k), t, x) + sg * .08 + .16 * np.sin(a * 6 + k * 2), np.interp(a * (.80 - .17 * k), t, y), .37 * np.cos(a * 5 + k * 2.1 + sg)], 1), np.interp(a, [0, .2, 1], [.17, .11, .035]) * (1 - .15 * k), 7, seed + k + (sg > 0) * 7, moss=.7)
            [root(M, (sg * (w / 2 + .35), 0, 0), a, .95, .13, seed + i * 3 + (sg > 0), None, moss=.7) for i, a in enumerate((.4, 1.7, 2.8, 4.3, 5.5))]
    M.lathe("gold", (0, h - .12, .19), [(-.02, .02), (0, .10), (.03, .02)], GOLD, 10, rot=rx(90), shadow=False); M.tag = ""
    if overgrown: P = np.stack([np.linspace(-w * .5, w * .5, 7), h * .93 - .10 * np.linspace(-1, 1, 7) ** 2, 0 * np.linspace(0, 1, 7) + .16], 1); beards(M, P, 7, np.random.default_rng(seed), (.30, .62))


def root_arch(M, span=4.4, h=3.35, seed=0, tag="arch.", feet=(None, None), strands=3, leaves=True, thick=1.0):
    """古樹の根のアーチ: roots that met over the way long ago and grew together. The way passes below; its feet stand x = -span/2 and span/2."""
    M.tag = tag; t = np.linspace(0, 1, 19); r = np.random.default_rng(seed + 55)
    for k in range(strands):
        a = np.pi * t; b = 5.2 * t + k * 6.283 / strands; q = .20 * thick * (1 - .3 * np.sin(a)); x = -np.cos(a) * (span / 2 + .05 * np.sin(a * 3)); x = np.sign(x) * np.abs(x / (span / 2)) ** .82 * span / 2; y = np.sin(a) ** .72 * h - .18; P = np.stack([x + np.cos(b) * q * np.sin(a) + (k - 1) * .10 * np.abs(np.cos(a)), y + np.sin(b) * q * .8 * np.sin(a), np.sin(b + .8) * q * 1.25 + (k - 1) * .14 * np.abs(np.cos(a))], 1); R0 = thick * np.interp(t, [0, .12, .5, .88, 1], [.36, .27, .19, .27, .36]) * (1 - .10 * k); gnarl(M, P, R0, 10, seed + k, .16, 1.2, .62); body_line(M, P[::2], R0[::2] * .95, n=5)
    for sg in (-1, 1): [root(M, (sg * span / 2, 0, 0), a, r.uniform(.62, .95), .19 * thick, seed + 7 * i + (3 if sg > 0 else 0), None, lift=.8, moss=.7) for i, a in enumerate(np.array([-1.9, -.7, .5, 1.5, 2.4]) + (0 if sg > 0 else np.pi))]
    M.tag = ""; top = np.stack([np.linspace(-span * .32, span * .32, 9), h * .97 - .16 - .10 * np.linspace(-1, 1, 9) ** 2 * h * .5, 0 * np.linspace(0, 1, 9) + .12], 1); beards(M, top, 11, r, (.16, .34))
    if leaves: [cushion(M, (x, h * y - .05, -.05), (s, s * .62, s * .9), r, None, body_=True, cards=9) for x, y, s in ((-span * .24, .98, .80), (-.10, 1.08, .95), (span * .20, 1.02, .78), (span * .40, .78, .52))]


def basin(M, c=(0, 0, 0), s=1.0, seed=0):
    """月の泉: a round basin fed by a thread of water from a leaf of stone."""
    c = np.asarray(c, float); M.lathe("trim", c, np.array([(-.05, .86), (.10, .90), (.30, .84), (.40, .88), (.44, .84), (.44, .72), (.26, .66)]) * s, tone(PALE, .03), 22, cap=(False, False)); M.lathe("stone", c + UP * .25 * s, [(0, .70 * s)] * 2, STONE * .6, 18, cap=(True, True), shadow=False); POOLS.append((here(M, c + UP * .35 * s), .72 * s, 18, 0)); t = np.linspace(0, 1, 9); M.tube("trim", c + np.stack([0 * t, .30 + 1.0 * np.sin(t * 1.9), -.60 + .52 * t ** 1.4], 1) * s, np.interp(t, [0, 1], [.13, .05]) * s, tone(MOON, .03), 8); M.plate("trim", Frame(c + np.array([0, 1.18, -.12]) * s, (1, 0, 0)), leaf_shape(.44, .8) * s @ np.array([[1, 0], [0, 1.0]]), .03, tone(MOON, .03), -.02, shadow=False); JETS.append((here(M, c + np.array([0, 1.22, -.06]) * s), here(M, c + np.array([0, .36, .12]) * s), .035 * s)); [M.rock(c + np.array([np.cos(a) * .92, .02, np.sin(a) * .92]) * s, (.34, .2, .3), tone(MOSSY, .08), sub=2, cuts=2, shadow=False) for a in (.6, 2.0, 2.8, 4.4)]


# --- in the trees ------------------------------------------------------------------------------------------------------------------------------------------
def lookout(M, x0=0.0, z0=1.0, w=3.0, d=2.0, y=2.0, ground=1.0, tag="", gap=(2.0, 3.0), post=None, seed=0):
    """弓兵の樹上見張り台: a deck on boughs, rails with shields cut like leaves. gap = where the steps come up on the south side."""
    M.tag = tag; x1, z1 = x0 + w, z0 + d; deck(M, x0 + .02, x1 - .02, z0, z1, y + .05, "x", .205, seed=seed, thick=.06)
    for z in (z0 + .10, z1 - .10): M.tube("wood", [(x0 - .05, y - .07, z), ((x0 + x1) / 2, y - .09, z), (x1 + .05, y - .07, z)], .075, tone(OAK, .05), 7)
    for x, z in ((x0 + .16, z1 - .12), (x1 - .14, z1 - .12), (x0 + .16, z0 + .2), (x1 - .14, z0 + .2)): M.tube("bark", [(x, ground - .15, z), (x + .03, (y + ground) / 2, z - .02), (x, y - .04, z)], [.105, .080, .090], tone(BARK, .05), 8); [M.tube("bark", [(x, ground + .45 * (y - ground), z), (x + q * .34, y - .10, z)], [.045, .055], tone(BARK, .05), 6, shadow=False) for q in (-1, 1) if x0 < x + q * .3 < x1]
    rail(M, [(x0 + .05, y + .05, z0 + .05), (x0 + .05, y + .05, z1 - .05), (gap[0] - .06, y + .05, z1 - .05)], h=.56, seed=seed, posts=.92)
    f, g_ = south(x0, y + .05, z1 + .0), west(x0 + .0, y + .05, z0); [M.plate("paint", f, leaf_shape(.60, .70) + [q, .05], .022, tone(JADE * (1.0 if i % 2 else 1.18), .05), .02, bevel=.006) for i, q in enumerate(np.arange(.34, gap[0] - x0 - .15, .56))]; [M.plate("paint", g_, leaf_shape(.60, .70) + [q, .05], .022, tone(JADE * (1.18 if i % 2 else 1.0), .05), .02, bevel=.006) for i, q in enumerate(np.arange(.36, d - .2, .60))]; M.tag = ""


def wood_steps(M, x0, x1, z0, z1, lo, hi, n=5, seed=0):
    """Steps of split logs that climb towards z0 between two stringers."""
    dz, dy = (z1 - z0) / n, (hi - lo) / n; [M.tube("wood", [(x, lo - .06, z1 + .05), (x, hi - .04, z0 + .02)], .055, tone(OAK, .05), 6) for x in (x0 + .07, x1 - .07)]
    for i in range(n): M.box("wood", ((x0 + x1) / 2, lo + dy * (i + 1) - .03, z1 - dz * (i + .5)), (x1 - x0 - .04, .07, dz + .05), tone(DECK, .08), bevel=.018, jit=.004, shadow=False)
    M.cast(np.array([(x0, lo, z1), (x1, lo, z1), (x1, hi, z0), (x0, hi, z0), (x0, lo - .1, z0), (x1, lo - .1, z0)]), [[0, 1, 2], [0, 2, 3], [0, 3, 4], [1, 2, 5], [3, 2, 5], [3, 5, 4]])


# --- the root that is a bridge -------------------------------------------------------------------------------------------------------------------------------
def root_bridge(M, x0=4.0, x1=7.0, z=3.5, y0=1.0, y1=2.0, gear="lamp", names=("root_w", "root_e"), droop=74.0, w=.92):
    """根の隠し橋: two living roots hang down in the mist; when the lamp burns they lift themselves and lock into each other. Its back is worn flat."""
    line = lambda x: y0 + .03 + (y1 - y0) * (lambda q: q * q * (3 - 2 * q))(np.clip((np.asarray(x, float) - x0 - .55) / (x1 - x0 - 1.1), 0, 1)); xm = (x0 + x1) / 2
    for k, (a, b, name) in enumerate(((x0 - .12, xm + .22, names[0]), (x1 + .12, xm - .22, names[1]))):
        piv = (x0 if k == 0 else x1, (y0 if k == 0 else y1) - .10, z)
        with Loose(M, name, piv, (0, 0, 1), "swing", turn=0.0, start=-droop if k == 0 else droop, gear=gear):
            t = np.linspace(0, 1, 11); x = a + (b - a) * t; q = np.linspace(-1, 1, 7); X, Q = np.meshgrid(x, q); wide = w / 2 * np.interp(t, [0, .7, 1], [1.10, .98, .55]); Y = line(X) - .10 * np.abs(Q) ** 3 - .012 * np.abs(np.sin(Q * 5 + X * 2)); Z = z + Q * wide[None] + .03 * np.sin(X * 4); P = np.stack([X, Y, Z], -1); mo = fbm(P * 1.6, 2, 5)[..., None]; T = BARK * 2.0 * (.80 + .4 * fbm(P * 4, 2, 6)[..., None]); T = np.where(np.abs(Q)[..., None] > .55, T * .4 + MOSSY * .75 * mo * 1.5, T); M.sheet("bark", P, T, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] > 0, shadow=False)
            for j, (e, s) in enumerate(((-.86, .13), (.86, .14), (-.30, .16), (.34, .15))): tt = np.linspace(0, 1.06 if j < 2 else .96, 11); xx = a + (b - a) * tt; gnarl(M, np.stack([xx, line(xx) - (.10 if j < 2 else .20) + .02 * np.sin(tt * 8 + j), z + e * w / 2 * np.interp(tt, [0, .7, 1.06], [1.1, .98, .45])], 1), s * np.interp(tt, [0, .5, 1.06], [1.35, 1.0, .35]), 7, 40 + j + 10 * k, moss=.65)
            V = np.array([(a, line(a) - .3, z - w / 2), (a, line(a) - .3, z + w / 2), (b, line(b) - .2, z + w / 3), (b, line(b) - .2, z - w / 3), (a, line(a), z - w / 2), (a, line(a), z + w / 2), (b, line(b), z + w / 3), (b, line(b), z - w / 3)]); M.cast(V, [[0, 1, 2], [0, 2, 3], [4, 5, 6], [4, 6, 7], [0, 4, 5], [0, 5, 1], [1, 5, 6], [1, 6, 2], [3, 7, 4], [3, 4, 0]])


def fog_lamp(M, c=(0, 0, 0), yaw=0, name="glow_w", gear="lamp", h=1.55):
    """霧払いの結晶灯: a great crystal held by two horns of white stone. Dark while the mist lies, bright once it is lit."""
    with Put(M, c, yaw):
        M.lathe("trim", (0, -.05, 0), [(0, .30), (.12, .30), (.18, .22), (.34, .18), (.42, .22), (.48, .20)], tone(PALE, .03), 12, sharp=True)
        for sg in (-1, 1): t = np.linspace(0, 1, 11); M.tube("trim", np.stack([sg * (.10 + .24 * np.sin(t * 2.5)), .40 + (h - .40) * t, 0 * t], 1), np.interp(t, [0, .5, 1], [.070, .060, .018]), tone(MOON, .03), 7)
        k = (0, .98, 0); crystal(M, k, .52, .135, rgb("#5f7f86"), .06)
        with Loose(M, name, k, (0, 1, 0), "show", gear=gear): crystal(M, k, .535, .140, CRYSTAL, 1.7)
        M.solid(-.2, 0, -.2, .2, .45, .2); return here(M, k)


# --- the brook ----------------------------------------------------------------------------------------------------------------------------------------------------
def fall(M, x0, x1, z, top, foot, n=7, seed=0, out=.30):
    """滝: threads of water side by side over a lip of stone."""
    r = np.random.default_rng(seed + 2); e = np.linspace(x0, x1, n + 1); [JETS.append((here(M, ((a + b) / 2, top + r.uniform(-.02, .02), z + r.uniform(-.05, .03))), here(M, ((a + b) / 2 + r.uniform(-.05, .05), foot, z + out + r.uniform(-.05, .10))), (b - a) * r.uniform(.55, .80))) for a, b in zip(e[:-1], e[1:])]


def boulders(M, spots, seed=0, tint=None, g="world", sink=.10, ground=None):
    """苔岩: boulders of grey stone under caps of moss."""
    r = np.random.default_rng(seed + 12)
    for x, y, z, s in spots: c = np.array([x, y + s * (.22 - sink), z]); sz = np.array([s * r.uniform(1.0, 1.35), s * r.uniform(.72, .95), s * r.uniform(.9, 1.15)]); yaw = r.uniform(0, 360); M.rock(c, sz, tone(rgb('#737b70') if tint is None else tint, .08), sub=3 if s > .8 and g == "world" else 2, cuts=8, rough=.26, rot=ry(yaw), g=g); M.rock(c + UP * sz[1] * .16, sz * [.90, .80, .90], tone(MOSSY * .92, .08), kind="soil", sub=2, cuts=2, rough=.26, rot=ry(yaw), g=g, shadow=False) if r.random() < .8 else None


def log(M, a, b, r0=.24, seed=0, ferns_=True, tag=""):
    """倒木: a stem that fell long ago, hollow at its end, soft with moss."""
    M.tag = tag; a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 9); P = a + (b - a) * t[:, None] + np.outer(.04 * np.sin(t * 7), UP); gnarl(M, P, r0 * np.interp(t, [0, .1, 1], [1.15, 1.0, .72]), 12, seed, .12, .5, 1.0); body_line(M, P[::2], r0, n=5); d = unit(a - b); s = unit(np.cross(d, UP)); u = np.cross(s, d); q = np.linspace(0, 2 * np.pi, 13)[:-1]; V = P[0] + d * .012 + (np.outer(np.cos(q), s) + np.outer(np.sin(q), u)) * r0 * .92; M.add("wood", np.concatenate([V, P[:1] + d * .012]), np.repeat(d[None], 13, 0), np.stack([np.append(np.cos(q), 0), np.append(np.sin(q), 0)], 1) * r0, [[i, (i + 1) % 12, 12] for i in range(12)], np.concatenate([np.repeat([BOARD * .8], 12, 0), [[.06, .05, .04]]]), 0.0, shadow=False); M.tag = ""
    if ferns_: r = np.random.default_rng(seed); [blades(M, a + (b - a) * k + UP * r0 * .7, r.uniform(.26, .40), "fern", n=1, g="leaf", sway=.3) for k in r.uniform(.15, .9, 5)]


def stump(M, c=(0, 0, 0), s=1.0, seed=0):
    """切り株: roots, rings on top, a seat of moss."""
    c = np.asarray(c, float); gnarl(M, [c - UP * .1, c + UP * .16 * s, c + UP * .40 * s], np.array([.46, .33, .30]) * s, 14, seed, .16, .6, .7, folds=6); q = np.linspace(0, 2 * np.pi, 15)[:-1]; V = c + UP * .395 * s + np.stack([np.cos(q), 0 * q, np.sin(q)], 1) * .30 * s; M.add("wood", np.concatenate([V, c[None] + UP * .41 * s]), np.repeat(UP[None], 15, 0), np.concatenate([V, c[None]])[:, [0, 2]], [[i, (i + 1) % 14, 14] for i in range(14)], tone(BOARD * .95, .03), 0.0, shadow=False); [root(M, c, i * 1.05 + seed, .75 * s, .15 * s, seed + i, None, moss=.8, lift=.4, seg=7, n=6) for i in range(6)]; M.cast(*cone(c, [(0, .4 * s), (.4 * s, .3 * s)], 7))


def mushrooms(M, c, s=.16, seed=0, glow=0.0):
    r = np.random.default_rng(seed + 4); c = np.asarray(c, float)
    for i in range(4): a = i * 2.2 + seed; h = s * r.uniform(.7, 1.3); p = c + np.array([np.cos(a), 0, np.sin(a)]) * s * .75 * (i > 0); M.lathe("trim", p, [(0, h * .13), (h * .8, h * .10)], IVORY, 6, shadow=False); M.lathe("glow" if glow else "paint", p + UP * h * .72, np.array([(0, .46), (.10, .44), (.26, .30), (.34, .06)]) * h, rgb("#bfe8d2") if glow else rgb("#b9a47c"), 9, mask=glow, shadow=False)


# --- only in the box of parts ---------------------------------------------------------------------------------------------------------------------------------
def bow_bridge(M, L=4.0, w=1.9, rise=.62, seed=0, tag=""):
    """白石の反り橋: a bridge of silver stone like a drawn bow, over water that runs from north to south. Its back can be walked on; both ends lie at y = 0."""
    M.tag = tag; r = np.random.default_rng(seed + 4); y = lambda x: rise * (1 - (2 * np.asarray(x, float) / L) ** 2); n = 14; e = np.linspace(-L / 2, L / 2, n + 1)
    for a, b in zip(e[:-1], e[1:]):
        m, k = (a + b) / 2, (y(b) - y(a)) / (b - a); q = r.uniform(.38, .62)
        for z0, z1 in ((-w / 2, -w / 2 + w * q), (-w / 2 + w * q, w / 2)): M.box("pave", (m, float(y(m)) - .05, (z0 + z1) / 2), (np.hypot(b - a, y(b) - y(a)) - .012, .14, z1 - z0 - .012), tone(PAVE * 1.06, .05), rz(np.degrees(np.arctan(k))), bevel=.014, jit=.003)
    x = np.linspace(-L / 2 - .12, L / 2 + .12, 15); f = south(-L / 2, 0, w / 2 + .02); lo = lambda s: np.maximum(-1.0, float(rise) - .34 - ((s - L / 2) / (L * .40)) ** 2 * 1.45)
    for i in range(18):                                                                                     # wedge stones of the arch, cut on the south side
        a, b = L * i / 18, L * (i + 1) / 18; t0, t1 = float(y((a + b) / 2 - L / 2)) - .10, float(lo((a + b) / 2)); M.box("stone", (-L / 2 + (a + b) / 2, (t0 + t1) / 2, w / 2 - .12), ((b - a) - .012, t0 - t1, .30), tone(STONE, .08), bevel=.022, jit=.004); M.box("stone", (-L / 2 + (a + b) / 2, (t0 + t1) / 2, -w / 2 + .12), ((b - a) - .012, t0 - t1, .30), tone(STONE, .08), bevel=0)
    for z in (-w / 2 + .02, w / 2 - .02): M.bar("trim", np.stack([x, y(np.clip(x, -L / 2, L / 2)) + .15, 0 * x + z], 1), .17, .30, tone(MOON, .03), bevel=.045); [M.lathe("trim", (sg * (L / 2 + .14), -.16, z), [(0, .15), (.40, .15), (.52, .12), (.62, .03)], tone(PALE, .03), 10) for sg in (-1, 1)]
    V = np.array([(p, float(y(p)), z) for p in np.linspace(-L / 2, L / 2, 9) for z in (-w / 2, w / 2)]); M.cast(V, [q for i in range(0, 16, 2) for q in ([i, i + 2, i + 3], [i, i + 3, i + 1])]); M.tag = ""


def palisade(M, L=3.0, seed=0, tag=""):
    """木の防柵: stakes that lean towards the foe, tied with rope, shields cut like leaves between them."""
    M.tag = tag; r = np.random.default_rng(seed + 9); n = int(L / .27)
    for i in range(n): x = -L / 2 + .12 + (L - .24) * i / (n - 1); h = r.uniform(.78, .98); M.tube("bark", [(x, -.10, -.06), (x + r.uniform(-.03, .03), h * .8, .10), (x + r.uniform(-.03, .03), h, .14)], [.062, .056, .006], tone(BARK * 1.25, .10), 7)
    for y, z in ((.30, .10), (.62, .16)): M.tube("wood", [(-L / 2, y, z), (0, y + .02, z + .01), (L / 2, y - .01, z)], .035, tone(OAK, .06), 6)
    for x in (-L / 2 + .3, L / 2 - .3): M.tube("bark", [(x, -.05, -.55), (x, .60, .02)], [.05, .045], tone(BARK, .05), 6)
    f = south(-L / 2, 0, .20); [M.plate("paint", f, leaf_shape(.70, .78) + [q, .02], .025, tone(JADE * (1.18 if i % 2 else 1.0), .05), .02, bevel=.006) for i, q in enumerate(np.linspace(.45, L - .45, max(2, int(L / .9))))]; M.solid(-L / 2, 0, -.06, L / 2, .75, .14); M.tag = ""


def dais(M, r=1.8, h=.32, seed=0):
    """月の円壇: a round floor of moon-white stone, two steps high."""
    M.lathe("trim", (0, 0, 0), [(-.06, r + .30), (h / 2 - .02, r + .30), (h / 2, r + .28), (h / 2, r), (h - .02, r), (h, r - .02), (h, r - .10)], tone(PALE * 1.02, .02), 36, sharp=True, cap=(False, False))
    for k, (a, b, m) in enumerate(((0, r * .34, 6), (r * .34, r * .70, 12), (r * .70, r - .02, 18))):
        for j in range(m): sector(M, "pave", (0, 0, 0), a, b, 360 * j / m + 1.0, 360 * (j + 1) / m - 1.0, h + .004 * (k == 1), (MOON if k == 1 else PAVE * 1.06) * np.random.default_rng(seed + j + 50 * k).uniform(.95, 1.05), 4, 2)
    M.solid(-r * .7, 0, -r * .7, r * .7, h - .02, r * .7)


def round_flight(M, r=1.0, tread=.24, hi=1.0, n=5, seed=0):
    """半円の石段: half a round of steps that spreads out from a terrace, for a way that comes from three sides."""
    for i in range(n): a = r + tread * (n - 1 - i); y = hi * (i + 1) / n; M.lathe("trim", (0, 0, 0), [(y - hi / n - .04, a), (y - .02, a), (y, a - .02), (y, a - tread - .06 if i < n - 1 else .01)], tone(PALE, .05, .010), 30, sharp=True, cap=(False, False)); M.solid(-a * .7, 0, 0, a * .7, y - .03, a * .7)
