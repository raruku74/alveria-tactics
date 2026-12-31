"""The buildings and machines of the harbour: white houses that lean on each other, merchant halls with loggias, warehouses, arcades, the
lighthouse on its rock, quays, the drawbridge, the trading ship, the crane, the fountain. Only the sides the fixed camera can see are worked out
(it looks north-north-east): south, west and top. All of them are built round a corner or a middle that is handed over, for the board and for the kit alike."""
from goods import *

FIRES, LAMPS = [], []
# FIRES  position, energy, reach, size: baked into the warm channel       LAMPS  position, strength, size: the glow one sees


def lamp(p, e=1.0, reach=4.2, size=.07, halo=True): FIRES.append((np.asarray(p, float), e, reach, size)); LAMPS.append((np.asarray(p, float), e, size, "")) if halo else None
def lamps(ps, *a, **k): [lamp(p, *a, **k) for p in ps]


# --- walls ----------------------------------------------------------------------------------------------------------------------------------------------
def shutter(M, fr, s, y, w, h, tint, g, d=0.0, open_=True):
    for q in (-1, 1):
        c = s + q * (w * .75 + .06); M.box("paint", fr(c, y + h / 2, d + .028), (w * .47, h + .05, .032), tone(tint, .06), fr.m, bevel=.006, g=g, shadow=False)
        if g == "world": [M.box("paint", fr(c, y + h * v, d + .048), (w * .36, .028, .012), tone(np.asarray(tint) * .74, .05), fr.m, bevel=0, g=g, shadow=False) for v in (.14, .27, .40, .53, .66, .79, .92)]


def window(M, fr, s, y, w=.46, h=.72, g="world", shut=None, arch=False, glow=.9, d=0.0, box=None, hood=True, balcony=False):
    """A window in a lime wall, set back a hand; stone sill, stone hood, shutters. The hole for it comes from hole()."""
    near_ = g == "world"; pane(M, fr, s, y, w, h if not arch else h + w / 2, g=g, glow=glow, frame=rgb("#5e6f68") if shut is not None else OAK, d=d - (.05 if near_ else -.012), sill=False, cross=near_, arch=arch)
    if near_: M.box("trim", fr(s, y - .035, d + .035), (w + .20, .07, .14), tone(PALE, .04), fr.m, bevel=.014, g=g, shadow=False)
    if arch and near_: ring(M, fr, Arch(s, w / 2, y + h, y + h + w / 2, y), .085, d0=-.02 + d, d1=.035 + d, step=.15, foot=False, seed=int(abs(s) * 9), bevel=.006)
    elif hood and near_: M.box("trim", fr(s, y + h + .055, d + .025), (w + .16, .085, .09), tone(PALE, .04), fr.m, bevel=.014, g=g, shadow=False)
    if shut is not None and not arch: shutter(M, fr, s, y, w, h, shut, g, d)
    if box is not None and near_:
        f_ = fr(np.array(s), np.array(y - .10), np.array(d + .15)); M.box("tile", f_, (w + .10, .13, .15), tone(CLAY, .05), fr.m, bevel=.012, g=g, shadow=False); n = 3; c = np.stack([f_ + fr.r * q + UP * .13 + fr.out * .06 for q in np.linspace(-w * .36, w * .36, n)]); M.cards(c, np.repeat(unit(fr.out + UP)[None], n, 0), np.repeat(fr.r[None], n, 0), np.repeat(UP[None], n, 0), [[.36, .36]] * n, cell("box", np.full(n, box)), WHITE_ * R.uniform(.92, 1.10, (n, 1)), .10, "leaf")
    if balcony and near_:
        M.box("trim", fr(s, y - .16, d + .24), (w + .62, .09, .50), tone(PALE, .04), fr.m, bevel=.018, g=g); [M.box("trim", fr(s + q * (w / 2 + .14), y - .27, d + .15), (.10, .15, .26), tone(PALE, .04), fr.m, bevel=.02, g=g, shadow=False) for q in (-1, 1)]
        W2 = w / 2 + .27; rail = lambda a, b: M.beam("iron", a, b, .022, .022, IRON, step=9, g=g); top = y + .34; P = [fr(np.array(q), np.array(top), np.array(e + d)) for q, e in ((-W2 + s, .03), (-W2 + s, .45), (W2 + s, .45), (W2 + s, .03))]; [rail(a, b) for a, b in zip(P[:-1], P[1:])]
        for q in np.linspace(-W2, W2, max(5, int(W2 * 2 / .10))): M.tube("iron", [fr(np.array(s + q), np.array(y - .12), np.array(d + .45)), fr(np.array(s + q * 1.0), np.array(y + .06), np.array(d + .49)), fr(np.array(s + q), np.array(top), np.array(d + .45))], .009, IRON, 3, g=g, shadow=False)


def hole(s, y, w=.46, h=.72, arch=False): return Arch(s, w / 2, y + h, y + h + w / 2, y) if arch else Slot(s - w / 2, s + w / 2, y, y + h)


def portal(M, fr, s, w=.98, h=1.62, tint=JADE, g="world", d=0.0, seed=0, y0=0.0, step=True):
    """A round-headed door, taller than a man, in a frame of dressed stone. Returns its hole."""
    A = Arch(s, w / 2, y0 + h - w / 2, y0 + h, y0 - .4)
    if g == "world": ring(M, fr, Arch(s, w / 2, y0 + h - w / 2, y0 + h, y0), .15, d0=-.03 + d, d1=.05 + d, step=.21, seed=seed, bevel=.012); soffit(M, fr, Arch(s, w / 2, y0 + h - w / 2, y0 + h, y0), d, d - .13, tint=PALE * .9, g=g, n=7)
    else: M.plate("trim", fr, Arch(s, w / 2, y0 + h - w / 2, y0 + h, y0).line(5, .12), .03, PALE, d, g=g, shadow=False)
    door(M, fr, s, w, h, tint, g=g, d=d - .11 if g == "world" else d + .05, frame=None, y0=y0, step=False)
    if step: M.box("trim", fr(s, y0 + .01, d + .20), (w + .42, .10, .42), tone(PALE, .05), fr.m, bevel=.02, g=g)
    return A


def villa(M, x0, z0, x1, z1, y0, floors=2, seed=0, g="world", roof_="hip", tag="", h0=1.92, h1=1.58, lime=PLASTER, shut=JADE, door_=None, arched=False, balcony=False, pitch=.46, base=True, cornice=True, quoins=False, chim=True, lit=.95, sides="sw", bay=1.12, over=.24, boxes=True, foot=-.3, body=True, seen=None, awn=None):
    """白漆喰の家: one block of a white house. Blocks may touch, so that rows and L-shapes grow out of them. door_ = (side, metres from its left corner) or None.
    seen: {side: (from, to)}: the stretch of a wall no neighbour covers."""
    r = np.random.default_rng(seed + 400); M.tag = tag or M.tag; L, D = x1 - x0, z1 - z0; near_ = g == "world"; H_ = h0 + (floors - 1) * h1; sg = "shade" if near_ else "shadefar"; seen = seen or {}; doors = []
    for k in sides:
        f, l = (south(x0, y0, z1), L) if k == "s" else (west(x0, y0, z0), D); a, b = seen.get(k, (0.0, l)); n = max(1, int(round((b - a) / bay))); xs = [a + (i + .5) * (b - a) / n for i in range(n)]; HS = []; dq = None
        if door_ is not None and door_[0] == k: dq = door_[1]
        W_ = []
        for fl in range(floors):
            yb = 0.0 if fl == 0 else h0 + (fl - 1) * h1; hh = h0 if fl == 0 else h1
            for i, q in enumerate(xs):
                if fl == 0 and dq is not None and abs(q - dq) < .92: continue
                if near_ and (i + fl + seed) % 5 == 4 and n > 2: continue                                          # a wall may rest its eyes too
                ar = arched and fl == floors - 1; w, h = (.44, .72) if fl else (.44, .62); y = yb + (.78 if fl == 0 else .50) ; bal = balcony and fl == 1 and i == n // 2
                if bal: y, h, w = yb + .26, .98, .56
                W_.append((q, y, w, h, ar, bal, fl, i))
        HS = [hole(q, y, w, h, ar) for q, y, w, h, ar, *_ in W_] if near_ else []
        if dq is not None: HS.append(portal(M, f, dq, tint=[JADE, rgb("#7b4a34"), SKYBLUE, OCHRE][seed % 4] if shut is None else shut, g=g, seed=seed)); doors.append(f(np.array(dq), np.array(0.0), np.array(.5)))
        plaster(M, f, a, b, foot, H_, HS, g, tint=lime * (1.0 if k == "s" else .99), seed=seed)
        if near_ and base: skirt = [Slot(dq - .64, dq + .64, -.5, 1.9)] if dq is not None else []; wall(M, f, a, b, foot, .30, PALE * .98, course=.30, brick=.62, holes=skirt, seed=seed, spread=.07, bulge=.018, back=False)
        for q, y, w, h, ar, bal, fl, i in W_: window(M, f, q, y, w, h, g, shut if not bal else None, ar, lit * r.uniform(.75, 1.1), box=(seed + i) % 3 if boxes and fl and (i + seed) % 2 == 0 and not bal else None, balcony=bal); lamp(here(M, f(np.array(q), np.array(y + h * .5), np.array(.32))), .34 * lit, 2.3, .16, halo=False)
        if near_ and cornice and floors > 1: ledge(M, f, a, b, h0 + .02, .045, .085, PALE, .9, seed=seed, back=.03, shadow=False)
        if near_: M.box("plaster", f((a + b) / 2, H_ - .06, .045), (b - a + .06, .12, .09), lime * .97, f.m, bevel=.02, g=g, shadow=False)
        if dq is not None: lamps([sconce(M, f, dq + (.80 if dq + .95 < b else -.80), 1.42, None if near_ else g, .25)], 1.05, 4.2, .07)
        if quoins and near_: (quoin(M, x0, z1, -1, 1, foot, H_ - .12, h=.29, long=.40, short=.25) if k == "s" else None)
        if awn and k == "s" and dq is None: M_ = (a + b) / 2; awning_wall(M, f, M_, min(b - a - .3, 2.2), 1.62, awn, seed)
    M.solid(x0 + .03, y0 + foot, z0, x1 - .03, y0 + H_, z1 - .03, sg)
    y1 = low_roof(M, x0, z0, x1, z1, y0 + H_ + .03, pitch, over, roof_, seed, g, sides="sw" if near_ else "sw", body=body)
    if roof_ in "xz":                                                                 # the gables
        half = (D if roof_ == "x" else L) / 2; f, l = (west(x0, y0, z0), D) if roof_ == "x" else (south(x0, y0, z1), L); tp = lambda s: H_ + .02 + (half - np.abs(np.asarray(s, float) - half) + over * .55) * pitch; plaster(M, f, 0, l, H_ - .02, 0, top=tp, g=g, tint=lime * .985); M.cast([f(np.array(0.), np.array(H_)), f(np.array(l), np.array(H_)), f(np.array(half), np.array(H_ + half * pitch))], [[0, 1, 2]], sg)
        if near_: a_ = Slot(half - .14, half + .14, 0, 0); M.lathe("trim", f(np.array(half), np.array(H_ + half * pitch * .50), np.array(-.01)), [(0, .17), (.05, .15)], tone(PALE, .04), 14, rot=f.m @ rx(90), shadow=False); M.lathe("glow", f(np.array(half), np.array(H_ + half * pitch * .50), np.array(.045)), [(0, .105), (.004, .10)], rgb("#8f7a58"), 12, rot=f.m @ rx(90), mask=.25, shadow=False)
    if chim: q = (seed % 3 - 1) * L * .22; flue(M, ((x0 + x1) / 2 + q, y0 + H_ + .1, (z0 + z1) / 2 - D * .14), y1 + .42, .30, g, seed)
    M.tag = "" if tag else M.tag; return doors


def flue(M, c, top, w=.30, g="world", seed=0): x, y, z = c; M.box("plaster", (x, (y + top) / 2, z), (w, top - y, w), PLASTER * .97, bevel=.02, g=g, shadow=g == "world"); [M.box("tile", (x + q * w * .26, top + .09, z), (w * .68, .035, w + .12), tone(CLAY, .08), rz(-q * 28), bevel=.006, g=g, shadow=False) for q in (-1, 1)]; M.box("stone", (x, top + .01, z), (w * .7, .03, w * .7), rgb("#3a2c24"), bevel=0, g=g, shadow=False); SMOKES.append((here(M, (x, top + .16, z)), .75)) if seed % 4 == 1 else None


def awning_wall(M, f, s, w, y, dye="blue", seed=0, out=.95):
    """壁の日よけ: striped cloth on two iron arms over a shop window."""
    o = f(np.array(s), np.array(0.0), np.array(0.0)); was = M.at; Q = np.stack([f.r, UP, f.out], 1); M.at = (Q, o) if was is None else (was[0] @ Q, was[0] @ o + was[1]); awning(M, -w / 2, w / 2, .02, out, y + .42, y, dye, seed); [M.tube("iron", [(q * (w / 2 - .05), y - .42, .02), (q * (w / 2 - .05), y - .06, out - .05)], .014, IRON, 5, shadow=False) for q in (-1, 1)]; M.at = was


# --- halls ------------------------------------------------------------------------------------------------------------------------------------------------
def column(M, c, h=1.5, r_=.115, g="world"): M.box("trim", np.asarray(c, float) + UP * .06, (r_ * 2.9, .12, r_ * 2.9), tone(PALE, .04), bevel=.02, g=g); M.lathe("trim", np.asarray(c, float) + UP * .10, [(0, r_ * 1.28), (.05, r_ * 1.35), (.09, r_ * 1.02), (.5, r_), (h - .30, r_ * .86), (h - .25, r_ * 1.05), (h - .21, r_ * .92), (h - .12, r_ * 1.32)], tone(PALE, .04), 12, g=g); M.box("trim", np.asarray(c, float) + UP * (h - .02 + .02), (r_ * 3.0, .10, r_ * 3.0), tone(PALE, .04), bevel=.018, g=g, shadow=False)


def loggia(M, fr, s0, s1, y0, n, spring=1.42, top=2.25, depth=.95, seed=0, back=True, lime=PLASTER, door_=None, g="world"):
    """A row of round arches on columns in the plane of fr, with the shade of the walk behind it. Returns nothing; the wall above starts at top."""
    p = (s1 - s0) / n; hw = p / 2 - .13; A = [Arch(s0 + (i + .5) * p, hw, y0 + spring, y0 + spring + hw, y0) for i in range(n)]
    plaster(M, fr, s0, s1, y0 + spring, y0 + top, A, g, tint=lime, seed=seed); [ring(M, fr, a, .115, d0=-.02, d1=.04, step=.19, foot=False, seed=seed + i, bevel=.008) for i, a in enumerate(A)]; [soffit(M, fr, Arch(a.c, a.w, a.spring, a.apex, a.spring), 0, -.26, tint=PALE * .95, n=9) for a in A]
    for i in range(n + 1): column(M, fr(np.array(s0 + i * p + (.13 if i == 0 else -.13 if i == n else 0)), np.array(y0), np.array(-.13)), spring, .10, g)
    if back:
        hs = [portal(M, Frame(fr.o - fr.out * depth, fr.r), door_, tint=OAK * 1.2, seed=seed, step=False)] if door_ is not None else []; b = Frame(fr.o - fr.out * depth, fr.r); plaster(M, b, s0, s1, y0, y0 + top, [Slot(q - .3, q + .3, y0 + .7, y0 + 1.4) for q in A_free(A, door_)] + hs, g, tint=lime * .93, seed=seed + 1); [window(M, b, q, y0 + .7, .6, .7, g, None, glow=1.0) for q in A_free(A, door_)]
        M.box("board", fr((s0 + s1) / 2, y0 + top - .03, -depth / 2), (s1 - s0, .05, depth), OLDWOOD * .8, fr.m, bevel=0, g=g, shadow=False); M.box("pave", fr((s0 + s1) / 2, y0 - .03, -depth / 2), (s1 - s0, .10, depth), PAVE * .98, fr.m, bevel=0, g=g, shadow=False); lamp(here(M, fr(np.array((s0 + s1) / 2), np.array(y0 + top - .45), np.array(-depth * .45))), 1.5, 4.0, .12, halo=False); lantern(M, fr(np.array((s0 + s1) / 2), np.array(y0 + top - .08), np.array(-depth * .45)), .24)


def A_free(A, door_): return [a.c for a in A if door_ is None or abs(a.c - door_) > .5]


def arcade(M, L=4.0, n=4, depth=1.0, seed=0, tag="arcade.", ends=True):
    """アーチ回廊: a walk of arches with a roof of tiles that leans on a wall behind it. The front looks along +z; the pieces join side by side."""
    M.tag = tag; f = south(-L / 2, 0, depth / 2); top = 2.18; loggia(M, f, 0, L, 0, n, 1.42, top, depth - .06, seed, door_=None if n < 3 else (int(n / 2) + .5) * L / n); M.box("plaster", (0, top + .02, depth / 2 + .03), (L, .10, .10), PLASTER * .97, bevel=.02, shadow=False)
    if ends: w = west(-L / 2, 0, -depth / 2); A = Arch(depth / 2, depth / 2 - .14, 1.42, 1.42 + depth / 2 - .14, 0); plaster(M, w, 0, depth, 1.42, top, [A], tint=PLASTER * .98); ring(M, w, A, .11, d0=-.02, d1=.035, step=.18, foot=False, seed=3, bevel=.008)
    y1 = low_roof(M, -L / 2, -depth / 2, L / 2, depth / 2, top + .08, .52, .16, "s", seed + 2, body=True)
    if ends: plaster(M, west(-L / 2, 0, -depth / 2), 0, depth, top, 0, top=lambda s: top + .10 + (depth - np.asarray(s, float)) * .40)
    M.solid(-L / 2, 0, -depth / 2 - .06, L / 2, y1, -depth / 2 + .04); M.solid(-L / 2, 1.9, -depth / 2, L / 2, top, depth / 2 - .02); [M.solid(-L / 2 + i * L / n - .1, 0, depth / 2 - .26, -L / 2 + i * L / n + .1, 1.6, depth / 2 - .02) for i in range(n + 1)]; M.tag = ""


def hall(M, x0=13.0, z0=0.0, y0=2.0, tag="hall.", seed=2):
    """商館: an L of two blocks, 4 x 2 and 2 x 2 tiles, one storey apart, with a loggia in the corner between them and a balcony over the canal."""
    lime = PLASTER; villa(M, x0 + .06, z0 + .06, x0 + 3.94, z0 + 1.94, y0, 2, seed, tag=tag, h0=2.25, h1=1.62, shut=JADE, arched=True, quoins=True, chim=True, sides="w", boxes=False, balcony=False, seen=dict(w=(0, 1.9)))
    M.tag = tag; f = south(x0 + 2.0, y0, z0 + 1.94); loggia(M, f, .02, 1.94, 0, 2, 1.40, 2.25, .92, seed, door_=None); HS = [(.50, 2.75), (1.46, 2.75)]; plaster(M, f, 0, 1.94, 2.25, 3.87, [hole(q, y, .44, .72, True) for q, y in HS], tint=lime); [window(M, f, q, y, .44, .72, "world", None, True, .95) for q, y in HS]; [lamp(here(M, f(np.array(q), np.array(y + .4), np.array(.3))), .34, 2.3, .16, halo=False) for q, y in HS]; ledge(M, f, 0, 1.94, 2.27, .05, .09, PALE, .9, back=.03, shadow=False); M.box("plaster", f(.97, 3.81, .045), (2.0, .12, .09), lime * .97, bevel=.02, shadow=False); M.tag = ""
    villa(M, x0 + .06, z0 + 1.94, x0 + 1.98, z0 + 3.94, y0, 2, seed + 3, tag=tag, h0=1.96, h1=1.42, shut=JADE, door_=("s", .96), arched=False, quoins=True, chim=False, balcony=False, roof_="hip", seen=dict(w=(0, 2.0)), boxes=True)
    M.tag = tag; w = west(x0 + .06, y0, z0); [M.plate("paint", south(x0 + 1.02, y0, z0 + 3.96), P + [0, 2.30], .02, c, .05 + .02 * i, shadow=False) for i, (P, c) in enumerate([(np.array([(-.24, .26), (.24, .26), (.24, -.04), (.13, -.22), (0, -.30), (-.13, -.22), (-.24, -.04)]), JADE)] + arms(.46))]; M.tag = ""
    banner(M, west(x0 + .06, y0, z0), 1.0, 2.02, .46, 1.35, d=.11, tails=True); banner(M, west(x0 + .06, y0, z0), 3.0, 1.88, .42, 1.2, d=.11)


def warehouse(M, x0=0.0, z0=8.0, y0=1.0, L=3.0, D=3.0, tag="store.", seed=5):
    """倉庫: three by three tiles under two roofs side by side, a great door for carts, a beam with a pulley over it."""
    M.tag = tag; x0, z0, L, D = x0 + .05, z0 + .05, L - .10, D - .10; x1, z1 = x0 + L, z0 + D; H_ = 2.72; f, w = south(x0, y0, z1), west(x0, y0, z0); dq = L * .5; A = portal(M, f, dq, 1.40, 1.92, rgb("#7a563a"), seed=seed); W_ = [(L * .13, 1.02), (L * .87, 1.02)]; up_ = [(L * .25, 2.02), (L * .75, 2.02)]
    plaster(M, f, 0, L, -.2, H_, [A] + [hole(q, y, .40, .52) for q, y in W_], tint=PLASTER * .985, seed=1); [window(M, f, q, y, .40, .52, "world", None, glow=.8) for q, y in W_]; wall(M, f, 0, L, -.2, .42, PALE * .96, course=.30, brick=.6, holes=[Slot(dq - .88, dq + .88, -.6, 1.9)], seed=2, spread=.08, bulge=.02, back=False); ws = [(D * .22, 1.35), (D * .78, 1.35)]; plaster(M, w, 0, D, -.2, H_, [hole(q, y, .42, .52) for q, y in ws], tint=PLASTER * .975, seed=2); [window(M, w, q, y, .42, .52, "world", None, glow=.8) for q, y in ws]; wall(M, w, 0, D, -.2, .42, PALE * .96, course=.30, brick=.6, seed=3, spread=.08, bulge=.02, back=False)
    for q in (.0, D / 2, D): M.box("plaster", w(np.array(np.clip(q, .16, D - .16)), np.array(.95), np.array(.10)), (.32, 2.3, .22), PLASTER * .97, w.m, bevel=.03); M.box("tile", w(np.array(np.clip(q, .16, D - .16)), np.array(2.14), np.array(.10)), (.40, .05, .32), tone(CLAY, .06), w.m @ rx(22), bevel=.01, shadow=False)
    for k in range(2):
        a, b = x0 + k * L / 2, x0 + (k + 1) * L / 2; low_roof(M, a, z0, b, z1, y0 + H_ + .02, .62, .14, "z", seed + k); g_ = south(a, y0, z1); half = L / 4; plaster(M, g_, 0, L / 2, H_ - .02, 0, top=lambda s: H_ + .04 + (half - np.abs(np.asarray(s, float) - half) + .06) * .62, tint=PLASTER * .985); M.cast([(a, y0 + H_, z1), (b, y0 + H_, z1), ((a + b) / 2, y0 + H_ + half * .62, z1)], [[0, 1, 2]]); M.lathe("trim", g_(np.array(half), np.array(H_ + .12), np.array(-.01)), [(0, .16), (.05, .14)], tone(PALE, .04), 14, rot=rx(90), shadow=False); M.lathe("glow", g_(np.array(half), np.array(H_ + .12), np.array(.045)), [(0, .10), (.004, .095)], rgb("#8f7a58"), 12, rot=rx(90), mask=.3, shadow=False)
    M.box("tile", (x0 + L / 2, y0 + H_ + .02, (z0 + z1) / 2), (.16, .05, D), CLAY * .7, bevel=0, shadow=False); M.beam("wood", f(np.array(dq), np.array(2.42), np.array(-.3)), f(np.array(dq), np.array(2.42), np.array(.86)), .13, .15, tone(OAK, .05), step=9); M.lathe("wood", f(np.array(dq - .03), np.array(2.24), np.array(.76)), [(0, .09), (.06, .09)], tone(OAK, .05), 10, rot=rz(-90), shadow=False); M.tube("straw", [f(np.array(dq), np.array(2.24), np.array(.85)), f(np.array(dq), np.array(1.94), np.array(.85))], .013, ROPE, 5, shadow=False); M.tube("iron", [f(np.array(dq), np.array(1.94), np.array(.85)), f(np.array(dq + .06), np.array(1.86), np.array(.85)), f(np.array(dq), np.array(1.79), np.array(.85)), f(np.array(dq - .06), np.array(1.84), np.array(.85))], .013, IRON, 5, shadow=False)
    M.solid(x0 + .02, y0 - .2, z0, x1 - .02, y0 + H_, z1 - .02); lamps([sconce(M, f, dq - .98, 1.62), sconce(M, f, dq + .98, 1.62)], 1.3, 4.6, .07); quoin(M, x0, z1, -1, 1, y0 - .1, y0 + H_ - .1, h=.30, long=.42, short=.27); quoin(M, x1, z1, 1, 1, y0 - .1, y0 + H_ - .1, h=.30, long=.42, short=.27); M.tag = ""


# --- the lighthouse ------------------------------------------------------------------------------------------------------------------------------------------
def lighthouse(M, c=(0, 0, 0), tag="light.", s=1.0, turn=0.0):
    """白岩の灯台: a drum of white rock, a tower of lime that narrows, a gallery, a room of glass whose fire never blinks, a dome of green copper."""
    M.tag = tag
    with Put(M, c, 0, s):
        q = np.pi * 1.30; dr = Drum((0, 0, 0), 1.30, .035); wall(M, dr, -q * .72, q * .52, -.4, .92, CHALKY, course=.264, brick=.50, seed=61, spread=.07, bulge=.03); ledge(M, dr, -q * .72, q * .52, .90, .08, .13, PALE * 1.02, .52, seed=4); M.lathe("trim", (0, .98, 0), [(0, 1.30), (.035, 1.28)], PALE, 24, shadow=False)
        prof = np.array([(.98, .98), (1.6, .915), (2.6, .82), (3.8, .73), (5.05, .665), (5.30, .70), (5.42, .80)]); M.lathe("plaster", (0, 0, 0), prof, PLASTER * 1.01, 28, cap=(False, True), shadow=False); [M.lathe("paint", (0, 0, 0), [(y, r_ + .008), (y + h, r2 + .008)], JADE * 1.05, 28, cap=(False, False), shadow=False) for y, h, r_, r2 in ((3.42, .52, .757, .717),)]; [M.lathe("trim", (0, 0, 0), [(y - .04, r_), (y - .03, r_ + .045), (y + .03, r_ + .045), (y + .04, r_)], PALE, 28, cap=(False, False), shadow=False) for y, r_ in ((1.03, .985), (3.40, .760), (3.96, .722), (5.08, .672))]
        R_ = lambda y: float(np.interp(y, prof[:, 0], prof[:, 1])); at = lambda a, y: tangent(Drum((0, 0, 0), R_(y)), np.radians(a) * R_(y))
        f = at(-14, 1.0); f = Frame(f.o + UP * .98, f.r); ring(M, f, Arch(0, .34, 1.06, 1.40, 0), .13, d0=-.10, d1=.09, step=.19, seed=5); door(M, f, 0, .70, 1.40, JADE, d=.02, frame=None, step=False); [M.box("trim", f(0, -.14 - .26 * i, .34 + .26 * i), (1.0 + .12 * i, .26, .42 + .02 * i), tone(PALE, .04), f.m, bevel=.02) for i in range(4)]
        for a, y in ((-52, 2.15), (16, 2.75), (-30, 4.35), (34, 4.35)): g_ = at(a, y); g_ = Frame(g_.o + UP * y, g_.r); M.plate("lattice", g_, [(-.13, 0), (.13, 0), (.13, .40), (0, .53), (-.13, .40)], 0, rgb("#d9d2bd"), .015, mask=1.0, exact=True, shadow=False); ring(M, g_, Arch(0, .14, .40, .54, 0), .075, d0=-.05, d1=.055, step=.13, seed=6, bevel=.006); M.box("trim", g_(0, -.04, .03), (.42, .07, .13), tone(PALE, .04), g_.m, bevel=.012, shadow=False); lamp(here(M, g_(np.array(0.), np.array(.3), np.array(.3))), .35, 2.2, .12, halo=False)
        # gallery
        M.lathe("trim", (0, 0, 0), [(5.42, .80), (5.50, 1.04), (5.62, 1.08), (5.66, 1.05)], PALE, 28, cap=(True, True)); n = 16; a = np.linspace(0, 2 * np.pi, n + 1); [M.tube("iron", [(np.sin(q) * 1.0, 5.64, np.cos(q) * 1.0), (np.sin(q) * 1.0, 6.06, np.cos(q) * 1.0)], .016, IRON, 4, shadow=False) for q in a[:-1]]; k = np.linspace(0, 2 * np.pi, 33); [M.tube("iron", np.stack([np.sin(k) * 1.0, 0 * k + y, np.cos(k) * 1.0], 1), .014, IRON, 4, shadow=False) for y in (5.86, 6.06)]; [M.box("trim", (np.sin(q) * .74, 5.30, np.cos(q) * .74), (.12, .22, .26), tone(PALE, .04), ry(np.degrees(q)), bevel=.02, shadow=False) for q in a[:-1]]
        # room of glass
        M.lathe("trim", (0, 0, 0), [(5.62, .60), (5.86, .58)], PALE * .98, 16, shadow=False); M.lathe("glow", (0, 0, 0), [(5.86, .50), (6.62, .50)], rgb("#ffd58a"), 16, mask=1.55, cap=(False, False), shadow=False); [M.beam("iron", (np.sin(q) * .54, 5.84, np.cos(q) * .54), (np.sin(q) * .54, 6.66, np.cos(q) * .54), .045, .045, rgb("#3f5552"), up=(np.sin(q), 0, np.cos(q)), step=9) for q in np.linspace(0, 2 * np.pi, 9)[:-1]]; M.lathe("iron", (0, 0, 0), [(6.22, .535), (6.25, .535)], rgb("#3f5552"), 16, cap=(False, False), shadow=False)
        M.lathe("paint", (0, 0, 0), [(6.62, .60), (6.68, .72), (6.74, .72), (6.80, .62), (7.02, .54), (7.24, .36), (7.36, .16), (7.40, .10)], rgb("#58a694"), 20); M.lathe("gold", (0, 7.36, 0), [(0, .09), (.07, .13), (.15, .05), (.26, .03), (.40, .02)], BRASS, 10, shadow=False); M.plate("gold", Frame((0, 7.96, 0), RIGHT), star8(.24, .46), .025, GOLD, -.012, back=True, shadow=False)
        FIRES.append((here(M, (0, 6.25, 0)), 8.0, 11.0, .35)); LAMPS.append((here(M, (0, 6.25, 0)), 5.5, .52, ""))
        M.cast(*cone((0, -.4, 0), [(0, 1.28), (1.34, 1.24), (1.36, .96), (4.2, .72), (5.7, .66), (5.82, 1.04), (6.06, 1.04), (6.07, .52), (7.0, .56), (7.8, .12)], 12))
    M.tag = ""


CHALKY = rgb("#ece6d6")


def cottage(M, x0, z0, x1, z1, y0, seed=7, tag=""): return villa(M, x0, z0, x1, z1, y0, 1, seed, roof_="hip", tag=tag, h0=1.86, shut=SKYBLUE, door_=("s", (x1 - x0) * .5), boxes=True, chim=True)


# --- quays -----------------------------------------------------------------------------------------------------------------------------------------------------
def quay_wall(M, fr, s0, s1, top, foot=-1.75, seed=0, g="world", rings=True, fenders=True, base=STONE):
    """石積み岸壁: courses of pale stone with weed at the water line, cap stones worn round, iron rings, posts of oak against the ships."""
    near_ = g == "world"; wall(M, fr, s0, s1, foot, top - .16, base * [.98, .98, .96], course=.29 if near_ else .5, brick=.66 if near_ else 1.3, seed=seed, spread=.10, bulge=.035, bevel=.022, g=g); ledge(M, fr, s0, s1, top - .16, .07, .17, PALE * .98, .86, g=g, back=.40, seed=seed, shadow=False, bevel=.035, chip=.06)
    if near_ and rings: [M.lathe("iron", fr(np.array(q), np.array(top - .62), np.array(.06)), [(-.018, .085), (.018, .085)], IRON, 10, rot=fr.m @ rx(90), cap=(False, False), shadow=False) for q in np.arange(s0 + 1.1, s1 - .4, 2.6)]
    if near_ and fenders: [M.box("wood", fr(q, (top + foot) / 2 - .10, .08), (.17, top - foot - .30, .15), tone(TAR * 1.5, .08), fr.m, bevel=.03, ga=1) for q in np.arange(s0 + 2.4, s1 - .3, 2.6)]


def pier(M, x0, x1, z0, z1, y=.02, foot=-2.2, seed=0, along="x", rails=False):
    """木造桟橋: piles, beams, planks laid across, all of the same silver oak."""
    X = np.linspace(x0 + .13, x1 - .13, max(2, int(round((x1 - x0) / 1.25)) + 1)); Z = np.linspace(z0 + .13, z1 - .13, max(2, int(round((z1 - z0) / 1.25)) + 1)); r = np.random.default_rng(seed + 91)
    for x in X:
        for z in Z:
            edge = z in (Z[0], Z[-1]) or x in (X[0], X[-1])
            if edge: M.lathe("bark", (x, foot, z), [(0, .105), (y - foot - .04, .090)], tone(TAR * 1.5, .08), 8)
    if along == "x": [M.beam("wood", (x0, y - .15, z), (x1, y - .15, z), .10, .15, tone(OAK, .05), step=1.6) for z in Z]
    else: [M.beam("wood", (x, y - .15, z0), (x, y - .15, z1), .10, .15, tone(OAK, .05), step=1.6) for x in X]
    d_, e_ = ("z", None) if along == "x" else ("x", None); deck(M, x0, x1, z0, z1, y, d_, .205, base=DECK, seed=seed, thick=.055, g="world")



def mooring(M, x, z, foot=-2.2, top=.62, tint=TAR, seed=0): M.lathe("bark", (x, foot, z), [(0, .12), (top - foot, .10)], tone(tint * 1.6, .06), 9); M.lathe("paint", (x, 0, z), [(top - .20, .107), (top - .02, .106), (top + .02, .07)], IVORY, 9, shadow=False); M.lathe("straw", (x, 0, z), [(.18, .10), (.20, .135), (.26, .135), (.28, .10)], tone(ROPE, .05), 9, cap=(False, False), shadow=False)


# --- the drawbridge ----------------------------------------------------------------------------------------------------------------------------------------------
ARM, RAISE = 3.07, -76.0
BEAM = rgb("#8a6a4c")                                   # oak that has stood in the salt wind


def abutment(M, z0=-1.0, z1=1.0, L=1.0, top=1.0, foot=-1.9):
    """The pier of stone the leaf comes down on: L metres long, its far end at x = 0."""
    f = south(-L, 0, z1 + .16); wall(M, f, 0, L, foot, top - .16, course=.29, brick=.55, seed=6, spread=.09, bulge=.03); ledge(M, f, 0, L + .05, top - .16, .07, .17, PALE, .5, back=.3, shadow=False); M.solid(-L, foot, z0 - .14, 0, top - .02, z1 + .14); quoin(M, 0, z1 + .16, 1, 1, foot, top - .18, h=.29, long=.42, short=.26)
    for z in (z0 - .06, z1 + .06): M.box("trim", (-.18, top + .20, z), (.26, .46, .26), tone(PALE, .05), bevel=.03); M.lathe("trim", (-.18, top + .42, z), [(0, .09), (.05, .14), (.14, .15), (.24, .10), (.28, .03)], tone(PALE, .05), 11)


def drawbridge(M, z0=-1.0, z1=1.0, top=1.02, names=("span", "beams", "chains"), gear="bridge"):
    """運河の跳ね橋: a leaf of oak that hangs by chains from two great beams; push the beams down behind and the way is gone. The hinge is at x = 0, the leaf
    reaches to x = -3. Everything that moves is a loose piece, so the picture follows one number: 0 down, 1 up."""
    zm = (z0 + z1) / 2; pz = (z0 - .12, z1 + .12); hy = top - .08; px = .36; py = top + 3.36
    with Loose(M, names[0], (0, hy, zm), (0, 0, 1), "swing", turn=RAISE, gear=gear):
        deck(M, -3.04, -.02, z0 + .02, z1 - .02, top, "z", .205, base=DECK * 1.02, seed=4, thick=.07); [M.beam("wood", (-3.02, top - .17, z), (-.04, top - .17, z), .13, .19, tone(BEAM, .05), step=1.2) for z in (z0 + .12, zm, z1 - .12)]; [M.beam("wood", (x, top - .15, z0 + .04), (x, top - .15, z1 - .04), .12, .12, tone(OAK * .9, .05), step=9) for x in (-2.9, -2.0, -1.1)]
        for z in (z0 + .03, z1 - .03): M.beam("wood", (-3.02, top + .07, z), (-.06, top + .07, z), .12, .14, tone(BEAM * 1.04, .05), step=1.4); [M.box("iron", (x, top + .06, z), (.07, .20, .16), IRON, bevel=.008, shadow=False) for x in (-2.95, -1.6, -.3)]
        M.box("iron", (-3.02, top - .06, zm), (.05, .16, z1 - z0 - .06), IRON * 1.1, bevel=.01, shadow=False)
    # the portal on the bank
    for z in pz:
        M.box("trim", (px, top + .16, z), (.46, .40, .42), tone(PALE, .05), bevel=.035, jit=.005); M.box("wood", (px, top + 1.78, z), (.25, 3.20, .24), tone(BEAM, .04), bevel=.03, ga=1); M.beam("wood", (px + 1.05, top + .04, z), (px + .06, top + 1.95, z), .15, .15, tone(BEAM, .05), up=(0, 0, 1), step=9); [M.box("iron", (px, y, z), (.28, .09, .27), IRON, bevel=.008, shadow=False) for y in (top + .55, top + 2.9)]
    M.box("wood", (px, top + 3.10, zm), (.24, .26, pz[1] - pz[0] + .50), tone(BEAM, .04), bevel=.03, ga=2); [M.beam("wood", (px, top + 2.35, z + s * .06), (px, top + 3.0, z + s * .62), .11, .11, tone(BEAM, .05), up=(1, 0, 0), step=9) for z, s in ((pz[0], 1), (pz[1], -1))]
    f = south(px, top + 3.10, pz[1] + .27); M.plate("gold", west(px - .13, top + 3.10, zm), star8(.15, .46), .02, GOLD, .01, shadow=False)
    with Loose(M, names[1], (px, py, zm), (0, 0, 1), "swing", turn=RAISE, gear=gear):
        for z in pz: M.beam("wood", (px - ARM - .16, py, z), (px + 1.95, py, z), .20, .23, tone(BEAM * 1.06, .04), step=1.3, bevel=.025); [M.box("iron", (px + x, py, z), (.08, .26, .23), IRON, bevel=.008, shadow=False) for x in (-ARM, -1.5, 0, 1.2)]
        M.box("wood", (px + 1.62, py - .06, zm), (.62, .52, pz[1] - pz[0] + .06), tone(BEAM * .92, .04), bevel=.03, ga=2); [M.box("iron", (px + 1.62 + q, py - .06, zm), (.07, .56, pz[1] - pz[0] + .10), IRON, bevel=.01, shadow=False) for q in (-.20, .20)]; M.beam("wood", (px - 1.9, py, pz[0]), (px - 1.9, py, pz[1]), .12, .12, tone(BEAM, .05), step=9)
    with Loose(M, names[2], (0, 0, 0), (0, 0, 1), "hang", turn=RAISE, gear=gear, arm=np.array([-ARM, 0.0, 0.0])):
        for z in pz:
            a, b = np.array([px - ARM, py, z]), np.array([-ARM + .06, hy + .10, z - np.sign(z - zm) * .16]); n = 24
            for k in range(n): p, q = a + (b - a) * k / n, a + (b - a) * (k + 1) / n; d = (q - p) * .16; s = np.array([.030, 0, 0]) if k % 2 else np.array([0, 0, .030]); M.tube("iron", [p - d, p + s + (q - p) * .25, p + s + (q - p) * .75, q + d], .013, IRON * 1.15, 4, shadow=False); M.tube("iron", [p - d, p - s + (q - p) * .25, p - s + (q - p) * .75, q + d], .013, IRON * 1.15, 4, shadow=False)


# --- the trading ship ------------------------------------------------------------------------------------------------------------------------------------------------
def furled(M, a, b, r_=.13, seed=0, tint=IVORY):
    """A sail rolled up along its yard and tied with rope."""
    a, b = np.asarray(a, float), np.asarray(b, float); n = 25; t = np.linspace(0, 1, n); q = r_ * np.clip(np.sin(np.pi * np.clip(t * .94 + .04, 0, 1)), 0, 1) ** .45 * (1 + .16 * np.sin(t * 26 + seed) + .08 * np.sin(t * 61)); P = a + (b - a) * t[:, None] - np.outer(q * .95 + .03, UP); M.tube("fabric", P, q, np.asarray(tint) * .97, 9, wob=.12); [M.tube("straw", [P[k] + UP * (q[k] + .09), P[k] + np.array([0, 0, q[k] + .012]), P[k] - UP * (q[k] + .012), P[k] - np.array([0, 0, q[k] + .012]), P[k] + UP * (q[k] + .09)], .012, ROPE, 4, shadow=False) for k in range(2, n - 1, 3)]


def ship(M, x0=6.55, z=15.0, deck_=1.03, water=-.30, tag="ship.", gaps=((13.08, 13.92, -1), (9.08, 9.92, 1)), L=10.9, B=2.42, sails=True):
    """交易帆船: a round-bellied trader with two lateen masts, a castle behind with a gallery of windows, jade and white along her side. Stern at x0, bow in the east.
    gaps: openings of the bulwark for planks: from x, to x, side (-1 north, 1 south)."""
    M.tag = tag; X = lambda t: x0 + L * t; n = 33; t = np.linspace(0, 1, n); half = B / 2 * np.interp(t, [0, .06, .18, .40, .66, .80, .90, .96, 1.0], [.74, .82, .94, 1.0, 1.0, .84, .54, .26, .04]); low = np.interp(t, [0, .05, .16, .84, .94, 1.0], [-.25, -.62, -1.0, -1.0, -.62, .1]); sheer = deck_ + np.interp(t, [0, .10, .30, .70, .88, 1.0], [.16, .08, 0, 0, .12, .38]); wall_ = deck_ + np.interp(t, [0, .005, .222, .226, .775, .785, .90, 1.0], [1.52, 1.50, 1.38, .40, .40, .70, .80, 1.02]); rake = .55 * np.clip((t - .86) / .14, 0, 1) ** 1.6
    rows = [(0.0, .10), (.28, .56), (.52, .86), (.70, .97), (.85, 1.0), (1.0, .985)]
    def side(sg, inner=False):
        P = []; T = []
        for (k, w_) in rows: P.append(np.stack([X(t) + rake * k * .9 - (.10 * (1 - k)) * (t < .02), low + (sheer - low) * k, z + sg * half * w_], 1)); T.append(k)
        for k in (.34, .67, 1.0): P.append(np.stack([X(t) + rake * (.9 + .25 * k), sheer + (wall_ - sheer) * k, z + sg * (half * (.985 - .05 * k) - (.055 if inner else 0))], 1)); T.append(1 + k)
        return np.array(P), np.array(T)
    for sg in (1, -1):
        P, K = side(sg); rows_ = len(P)
        for i in range(rows_ - 1):                                                    # strake by strake, each of its own plank
            sub = 2 if i < 5 else 1
            for j in range(sub):
                a, b = P[i] + (P[i + 1] - P[i]) * j / sub, P[i] + (P[i + 1] - P[i]) * (j + 1) / sub; y = (K[i] + (K[i + 1] - K[i]) * (j + .5) / sub); c = TAR * 1.25 if y < .62 else (OAK * 1.35 if y < .86 else (rgb("#b98a55") if y < 1.0 else (JADE if y < 1.4 else (IVORY * .97 if y < 1.7 else rgb("#b98a55"))))); kind = "paint" if 1.0 < y < 1.7 else "wood"; S = np.stack([a, b]); on = np.ones(n - 1, bool)
                if i >= 5: xm = (a[:-1, 0] + a[1:, 0]) / 2; on = ~np.any([(xm > g0) & (xm < g1) & (sg == s_) for g0, g1, s_ in gaps], 0) if gaps else on
                for lo in np.nonzero(np.diff(np.concatenate([[0], on.astype(int), [0]])) == 1)[0]:
                    hi = lo
                    while hi < n - 1 and on[hi]: hi += 1
                    Q = S[:, lo:hi + 1]; M.sheet(kind, Q, tone(c, .06, .01), flip=(np.cross(Q[0, 1] - Q[0, 0], Q[1, 0] - Q[0, 0])[2] * sg) < 0, shadow=False)
                    if i >= 5 and sg == -1: I = Q - [0, 0, sg * .06]; M.sheet("wood", I, tone(OLDWOOD * 1.05, .06), flip=(np.cross(I[0, 1] - I[0, 0], I[1, 0] - I[0, 0])[2] * -sg) < 0, shadow=False)
        wl = lambda k, off, w_, h_, c, kind="wood", span=(0, n): M.bar(kind, (P[int(k)] * (1 - k % 1) + P[min(int(k) + 1, rows_ - 1)] * (k % 1))[span[0]:span[1]] + [0, 0, sg * off], w_, h_, c, bevel=.012)
        wl(3.6, .035, .07, .13, tone(TAR * 1.5, .04)); wl(5.0, .035, .07, .12, tone(TAR * 1.6, .04)); wl(6.0, .022, .03, .035, GOLD, "gold")
        for i0, i1 in ((0, 8), (7, 26), (25, n)):                                     # rails, broken where people come aboard
            seg = P[-1][i0:i1]
            cuts_ = [q for q in gaps if q[2] == sg]; keep = np.ones(len(seg), bool)
            for g0, g1, _ in cuts_: keep &= ~((seg[:, 0] > g0 - .02) & (seg[:, 0] < g1 + .02))
            for lo in np.nonzero(np.diff(np.concatenate([[0], keep.astype(int), [0]])) == 1)[0]:
                hi = lo
                while hi < len(seg) and keep[hi]: hi += 1
                q = seg[lo:hi]; ends = [g for g, h, _ in cuts_ if 0 < g - q[-1, 0] < .5] + [h for g, h, _ in cuts_ if 0 < q[0, 0] - h < .5]
                if hi - lo > 1: q = np.concatenate(([[(h, *q[0, 1:])] for g, h, _ in cuts_ if 0 < q[0, 0] - h < .5] + [q] + [[(g, *q[-1, 1:])] for g, h, _ in cuts_ if 0 < g - q[-1, 0] < .5])); M.bar("wood", q + UP * .03, .15, .07, tone(OAK * 1.15, .04), bevel=.015)
        for g0, g1, s_ in gaps:
            if s_ == sg: [M.box("wood", (g, deck_ + .26, z + sg * (B / 2 - .04)), (.11, .62, .13), tone(OAK, .04), bevel=.02, ga=1) for g in (g0 - .03, g1 + .03)]
    V = np.concatenate([np.stack([X(t[::4]), 0 * t[::4] + yy, z + s_ * half[::4] * .97], 1) for yy, s_ in ((-1.0, -1), (-1.0, 1), (deck_, -1), (deck_, 1))]); m = len(t[::4]); F = []
    for i in range(m - 1):
        for a, b in ((0, 2), (1, 3), (2, 3)): F += [[a * m + i, a * m + i + 1, b * m + i + 1], [a * m + i, b * m + i + 1, b * m + i]]
    M.cast(V, F, hides=False); M.tag = "hull."; M.solid(x0 + .06, water, z - B * .43, float(X(.224)), float(np.interp(.12, t, wall_)), z + B * .43); M.tag = tag
    # decks
    hd = float(X(.222)); r = np.random.default_rng(6); inner = lambda x: float(np.interp(x, X(t), half)) * .95 - .07
    for k in range(int(2 * B / 2 / .19) + 1):
        zz = -B / 2 + .02 + k * .19
        if zz + .19 > B / 2: break
        for a, b in ((hd, hd + 2.1 + .5 * (k % 3)), (hd + 2.1 + .5 * (k % 3), hd + 4.3 + .4 * (k % 2)), (hd + 4.3 + .4 * (k % 2), float(X(.785)))): M.box("wood", ((a + b) / 2, deck_ - .03 + r.uniform(-.004, .003), z + zz + .095), (b - a - .012, .05, .176), tone(rgb("#c3a273"), .07, .012), bevel=.007, shadow=False, ga=0)
    def castle(ta, tb, y, plank=OLDWOOD * 1.2):
        xs = np.linspace(X(ta), X(tb), 9); w_ = np.array([inner(x) for x in xs]); m = 9; P = np.array([[(x, y, z + e * w) for e in np.linspace(-1, 1, m)] for x, w in zip(xs, w_)]); M.sheet("wood", P, tone(plank, .04), flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, shadow=(P.reshape(-1, 3), [[i * m + j, i * m + j + 1, i * m + m + j + 1] for i in range(8) for j in range(m - 1)] + [[i * m + j, i * m + m + j + 1, i * m + m + j] for i in range(8) for j in range(m - 1)]))
    castle(.004, .224, deck_ + 1.04); castle(.782, .985, deck_ + .42); [M.box("wood", (float(X(ta)) + o, deck_ + h / 2, z), (.07, h, 2 * inner(float(X(ta)))), tone(OLDWOOD, .04), bevel=.01, ga=2) for ta, h, o in ((.224, 1.04, -.02), (.782, .42, .02))]
    # the stern: a board with windows, a gilded star, a lantern
    w = west(x0 - .02, 0, z); hb = half[0]; tr = [(-hb * .62, .10), (hb * .62, .10), (hb * .98, deck_ + .16), (hb * .92, deck_ + 1.50), (0, deck_ + 1.74), (-hb * .92, deck_ + 1.50), (-hb * .98, deck_ + .16)]; M.plate("wood", w, tr, .06, tone(rgb("#b98a55"), .03), -.02, bevel=.02); M.plate("paint", w, [(-hb * .95, deck_ + .20), (hb * .95, deck_ + .20), (hb * .91, deck_ + .92), (-hb * .91, deck_ + .92)], .03, JADE, .035, shadow=False); [pane(M, w, q, deck_ + .30, .32, .42, d=.08, glow=1.15, frame=GOLD * .8, sill=False, arch=False) for q in (-.55, 0, .55)]; [lamp(here(M, w(np.array(q), np.array(deck_ + .5), np.array(.35))), .5, 2.8, .14, halo=False) for q in (-.4, .4)]
    M.beam("gold", w(np.array(-hb * .98), np.array(deck_ + .17), np.array(.08)), w(np.array(hb * .98), np.array(deck_ + .17), np.array(.08)), .05, .05, GOLD, step=9); M.beam("gold", w(np.array(-hb * .93), np.array(deck_ + .95), np.array(.08)), w(np.array(hb * .93), np.array(deck_ + .95), np.array(.08)), .05, .05, GOLD, step=9); M.plate("gold", w, star8(.24, .46) + [0, deck_ + 1.32], .03, GOLD, .05, shadow=False); M.box("wood", (x0 - .16, .05, z), (.16, 1.7, .12), tone(TAR * 1.6, .04), bevel=.02, ga=1); lamps([lantern(M, (x0 + .10, deck_ + 2.18, z), .34, None, 0, .02)], 1.6, 5.0, .08); M.tube("iron", [(x0 + .10, deck_ + 1.70, z), (x0 + .02, deck_ + 2.0, z), (x0 + .10, deck_ + 2.18, z)], .016, IRON, 5, shadow=False)
    # hatch, wheel, anchor
    M.box("wood", (X(.86), deck_ + .60, z), (.40, .36, .62), tone(OAK, .05), bevel=.03); M.lathe("wood", (X(.86), deck_ + .60, z - .55), [(0, .10), (1.10, .10)], tone(OLDWOOD, .05), 9, rot=rx(90)); f = south(float(X(.925)), .62, z + float(np.interp(.925, t, half)) + .08); [M.plate("iron", f, q * .78, .06, IRON * 1.3, 0, bevel=.012, shadow=False) for q in anchor()]
    # masts, yards, rigging; the small yard lies lowered along the deck, so that bridge and quay behind it stay in view
    TOP = []
    for mx, y, h, yl, tilt_, r_ in ((float(X(.500)), deck_, 5.2, 4.7, 47, .115), (float(X(.115)), deck_ + 1.04, 3.4, 2.9, 3, .080)):
        M.lathe("wood", (mx, y - .1, z), [(0, r_), (h * .6, r_ * .80), (h + .1, r_ * .50)], tone(rgb("#a97b4c"), .04), 10); M.lathe("iron", (mx, y, z), [(.02, r_ * 1.2), (.10, r_ * 1.2)], IRON, 10, shadow=False); M.lathe("gold", (mx, y + h, z), [(0, .05), (.05, .08), (.12, .03)], BRASS, 8, shadow=False); TOP.append((mx, y + h)); a = np.radians(tilt_); d = np.array([np.cos(a), np.sin(a), 0]); c = np.array([mx - .02, y + h * .74, z + r_ + .06]) if yl > 4 else np.array([mx + .10, y + .52, z + r_ + .08]); p, q = c - d * yl * .44, c + d * yl * .56
        if sails: M.lathe("wood", p, [(0, .030), (yl * .45, .060), (yl, .022)], tone(OAK * 1.2, .04), 7, rot=np.stack([np.cross(d, [0, 0, 1.0]), d, np.array([0, 0, 1.0])], 1)); furled(M, p + d * .15, q - d * .25, .135 if yl > 4 else .095, int(mx)); rope(M, q - d * .3, (mx, y + h - .1, z), .02, .009); rope(M, p + d * .05, (mx + 1.0, y + .35, z + B * .42), .05, .009)
        for sg in (1, -1): [M.tube("straw", [(mx, y + h * .86, z), (mx + o, float(np.interp(mx + o, X(t), wall_)) + .05, z + sg * float(np.interp(mx + o, X(t), half)) * .95)], .011, ROPE * .62, 4, shadow=False) for o in ((-.42, 0, .42) if yl > 4 else (-.2, .3))]
        fl = lambda k: np.array([[(mx + .04 + u * 1.05, y + h + .02 - v * .26 * (1 - u * .85) - .06 * u, z + .10 * np.sin(u * 4)) for v in (0, 1)] for u in np.linspace(0, 1, 6)]); P = fl(0); M.sheet("fabric", P, JADE if yl > 4 else IVORY, np.repeat(np.linspace(0, 1, 6)[:, None] * .5, 2, 1), "cloth", double=True, exact=True, shadow=False)
    bow = np.array([X(1.0) + .45, deck_ + 1.0, z]); M.lathe("wood", bow - [.9, .38, 0], [(0, .085), (2.7, .035)], tone(rgb("#a97b4c"), .04), 8, rot=rz(-66)); tip = bow - [.9, .38, 0] + np.array([np.sin(np.radians(66)), np.cos(np.radians(66)), 0]) * 2.6; [rope(M, tip - [o, o * .44, 0], (TOP[0][0], TOP[0][1] - e, z), .06, .010) for o, e in ((0, .2),)]; rope(M, (TOP[0][0], TOP[0][1] - .3, z), (TOP[1][0], TOP[1][1] - .1, z), .08, .009)
    M.tag = ""


def gangway(M, w=.80, run=1.0, rise=1.0, L=1.0):
    """上がり板: a broad plank with cleats and a rope at one side; it climbs from z = L (below) to z = 0 (above)."""
    a, b = np.array([0, .03, L + .10]), np.array([0, rise + .03, -.10]); d = b - a; ln = np.linalg.norm(d); d = d / ln; n_ = np.cross([1.0, 0, 0], d); n_ = n_ if n_[1] > 0 else -n_; m = np.stack([np.array([1.0, 0, 0]), n_, -d], 1); m = m if np.linalg.det(m) > 0 else m * [1, 1, -1]
    for k in range(4): x = -w / 2 + (k + .5) * w / 4; M.box("wood", (a + b) / 2 + [x, 0, 0] - n_ * .02, (w / 4 - .012, .055, ln), tone(DECK * 1.05, .08), m, bevel=.008, ga=2)
    for k in range(6): M.box("wood", a + d * ln * (k + .6) / 6.4 + n_ * .022, (w - .06, .030, .045), tone(OAK * 1.2, .05), m, bevel=.006, shadow=False)
    for k in (0, 1): p = a + d * ln * (.10 + .82 * k) + [w / 2 - .02, 0, 0]; M.beam("wood", p, p + UP * .52, .05, .05, tone(OAK, .05), up=(0, 0, 1), step=9)
    q0, q1 = a + d * ln * .10 + [w / 2 - .02, .50, 0], a + d * ln * .92 + [w / 2 - .02, .50, 0]; rope(M, q0, q1, .05, .013)


def plank(M, L=1.06, w=.80, y=1.05, name="plank", gear="plank", turn=94.0):
    """渡り板: hinged at the ship's side (z = 0) and laid on the quay (z = -L); drawn in it stands upright at the rail and shows its painted stripe from afar."""
    with Loose(M, name, (0, y, 0), (1, 0, 0), "swing", turn=turn, gear=gear):
        for k in range(4): x = -w / 2 + (k + .5) * w / 4; M.box("wood", (x, y - .02, -L / 2), (w / 4 - .012, .055, L), tone(DECK * 1.05, .08), bevel=.008, ga=2)
        [M.box("wood", (0, y + .022, -L * (k + .7) / 5.4), (w - .06, .030, .045), tone(OAK * 1.2, .05), bevel=.006, shadow=False) for k in range(5)]; [M.box("paint", (0, y - .055, -L * q), (w + .02, .030, .16), c, bevel=.006, shadow=False) for q, c in ((.88, IVORY), (.70, JADE))]; [M.box("iron", (x, y, -.03), (.08, .07, .14), IRON, bevel=.01, shadow=False) for x in (-w * .32, w * .32)]


# --- the crane --------------------------------------------------------------------------------------------------------------------------------------------------------
def crane(M, c=(0, 0, 0), tag="crane.", load="cask"):
    """荷揚げクレーン: men walk in the wheel, the rope winds up. A house of boards on a drum of stone, the wheel at its west side, the arm out over the water (+z)."""
    M.tag = tag
    with Put(M, c):
        M.box("trim", (0, .24, 0), (1.72, .56, 1.72), tone(PALE * .97, .04), bevel=.05); wall(M, south(-.88, 0, .88), 0, 1.76, -.02, .44, course=.23, brick=.42, seed=3, back=False, spread=.09); wall(M, west(-.88, 0, -.88), 0, 1.76, -.02, .44, course=.23, brick=.42, seed=4, back=False, spread=.09)
        h0, h1 = .52, 2.35; s, w = south(-.70, 0, .66), west(-.70, 0, -.66); boards(M, s, 0, 1.40, h0, h1, .175, [Slot(.45, .95, h0, 1.62)], BOARD * .95, seed=3); boards(M, w, 0, 1.32, h0, h1, .175, [], BOARD * .92, seed=4); [stick(M, f, p, q, .12, .045) for f, l in ((s, 1.40), (w, 1.32)) for p, q in (((0, h0 + .06), (l, h0 + .06)), ((0, h1 - .06), (l, h1 - .06)), ((.06, h0), (.06, h1)), ((l - .06, h0), (l - .06, h1)))]; M.box("wood", s(np.array(.70), np.array(1.07), np.array(-.06)), (.52, 1.12, .04), OAK * .45, bevel=0, shadow=False)
        wh = np.array([-.84, 1.34, 0]); a = np.linspace(0, 2 * np.pi, 25); f = lambda x: Frame((x, wh[1], 0), (0, 0, 1))
        for x in (-1.02, -.76): [M.plate("wood", f(x), np.concatenate([np.stack([np.cos(b), np.sin(b)], 1) * .82, np.stack([np.cos(b), np.sin(b)], 1)[::-1] * .70]), .05, tone(OAK * 1.2, .06), -.025, back=True, shadow=False) for b in (np.linspace(a[2 * k], a[2 * k + 2], 3) for k in range(12))]
        for k in range(16): b = k * np.pi / 8; M.box("wood", (-.89, wh[1] + np.sin(b) * .76, np.cos(b) * .76), (.28, .035, .16), tone(OLDWOOD, .07), rx(-np.degrees(b) + 90), bevel=.005, shadow=False)
        for k in range(4): b = k * np.pi / 4 + .2; d = np.array([0, np.sin(b), np.cos(b)]); M.beam("wood", wh + d * .74 - [.17, 0, 0], wh - d * .74 - [.17, 0, 0], .06, .06, tone(OAK, .05), up=(1, 0, 0), step=9)
        M.lathe("iron", wh - [.24, 0, 0], [(0, .07), (.10, .07)], IRON, 9, rot=rz(-90), shadow=False); M.cast(*(lambda n: (np.concatenate([np.stack([np.zeros(n) - .89, wh[1] + np.sin(np.arange(n) * 6.2832 / n) * .82, np.cos(np.arange(n) * 6.2832 / n) * .82], 1), [wh]]), [[i, (i + 1) % n, n] for i in range(n)]))(12), hides=False)
        y1 = low_roof(M, -.72, -.68, .72, .68, h1 + .02, .80, .20, "x", 31); plaster(M, west(-.72, 0, -.68), 0, 1.36, h1, 0, top=lambda q: h1 + .06 + (.68 - np.abs(np.asarray(q, float) - .68)) * .80, tint=BOARD * .9); M.solid(-.70, 0, -.66, .70, h1, .64)
        p0, p1 = np.array([.0, 1.50, .30]), np.array([.0, 4.10, 2.55]); [M.beam("wood", p0 + [q, 0, 0], p1 + [q * .35, 0, 0], .13, .17, tone(OAK * 1.12, .04), step=1.2, bevel=.02) for q in (-.26, .26)]; [M.beam("wood", p0 + (p1 - p0) * k + [-.26 + .17 * k, 0, 0], p0 + (p1 - p0) * k + [.26 - .17 * k, 0, 0], .08, .08, tone(OAK, .05), step=9) for k in (.35, .65, .92)]; M.beam("wood", (0, 2.62, .66), p0 + (p1 - p0) * .62, .10, .10, tone(OAK, .05), step=9); M.lathe("wood", p1 + [-.06, -.02, .02], [(0, .15), (.05, .13), (.10, .15)], tone(OAK * .8, .04), 12, rot=rz(-90)); top = p1 + [0, 0, .16]; low = np.array([top[0], 1.62, top[2]]); M.tube("straw", [top, low], .016, ROPE, 5, shadow=False); M.tube("straw", [p1 + [0, .13, 0], (0, 3.0, .72)], .014, ROPE, 5, shadow=False); M.tube("iron", [low, low + [.07, -.07, 0], low + [0, -.15, 0], low + [-.07, -.09, 0]], .018, IRON, 5, shadow=False)
        if load: [cask(M, low + np.array([q, -.62, 0]), .42, 90 * 0, int(3 + q * 9)) for q in (-.20, .20)]; [M.tube("straw", [low - UP * .12, low + np.array([q, -.18, 0]), low + np.array([q * 1.0, -.62, .10])], .012, ROPE, 4, shadow=False) for q in (-.30, .30)]
        lamps([sconce(M, s, 1.16, 1.50)], 1.2, 4.4, .07)
    M.tag = ""


# --- the fountain -----------------------------------------------------------------------------------------------------------------------------------------------------------
JETS, POOLS = [], []                                  # shaders/jet and shaders/pool move them: [from, to, width], [middle, radius, corners, 0 clear .. 3 brine]


def fountain(M, c=(0, 0, 0), s=1.0, seed=0):
    """石の噴水: a basin with eight sides, two bowls, a gilded star; the water runs over the rim of the upper bowl into the basin."""
    c = np.asarray(c, float); R0, R1 = .93 * s, .74 * s; a = np.arange(9) * np.pi / 4 + np.pi / 8; o, i_ = np.stack([np.sin(a), 0 * a, np.cos(a)], 1), None
    M.lathe("trim", c, [(0, R0 * 1.12), (.09, R0 * 1.12)], tone(PALE * .97, .03), 8, phase=np.pi / 8, sharp=True); M.lathe("trim", c, [(.08, R0 * 1.0), (.17, R0 * 1.02), (.17, R0 * .95), (.40, R0 * .95), (.40, R0 * 1.05), (.50, R0 * 1.05)], tone(PALE, .03), 8, phase=np.pi / 8, sharp=True, cap=(False, False)); M.lathe("trim", c, [(.22, R1), (.50, R1)], tone(PALE * .9, .03), 8, phase=np.pi / 8, cap=(False, False), shadow=False)
    for p, q in zip(o[:-1], o[1:]): V = np.stack([p * R0 * 1.05, q * R0 * 1.05, q * R1, p * R1]) + c + UP * .50; M.add("trim", V, np.repeat(UP[None], 4, 0), V[:, [0, 2]], [[0, 1, 2], [0, 2, 3]], tone(PALE, .04), shadow=False); V = np.stack([p * R1, q * R1, q * R1 + UP * .30, p * R1 + UP * .30]) + c + UP * .20; M.add("trim", V, np.repeat(unit(-(p + q))[None], 4, 0), np.array([(0, 0), (.6, 0), (.6, .3), (0, .3)]), [[0, 1, 2], [0, 2, 3]], PALE * .86, shadow=False)
    M.lathe("trim", c, np.array([(.10, .20), (.42, .17), (.50, .11), (.80, .095), (.90, .13), (.95, .10)]) * [1, s], tone(PALE, .03), 12); M.lathe("trim", c, np.array([(.93, .10), (.98, .28), (1.06, .44), (1.13, .47), (1.16, .45), (1.10, .38), (1.07, .10)]) * [1, s], tone(PALE, .03), 18); M.lathe("trim", c, np.array([(1.05, .09), (1.32, .065), (1.40, .10), (1.46, .20), (1.51, .22), (1.53, .20), (1.49, .10)]) * [1, s], tone(PALE, .03), 14); M.lathe("gold", c + UP * 1.50, [(0, .05), (.05, .075), (.10, .03), (.16, .02)], BRASS, 9, shadow=False); M.plate("gold", Frame(c + UP * 1.80, RIGHT), star8(.17, .46), .022, GOLD, -.011, back=True, shadow=False)
    POOLS.append((here(M, c + UP * .40), R1 * 1.0, 8, 0)); POOLS.append((here(M, c + UP * 1.125), .40 * s, 14, 0)); M.cast(*cone(c, [(0, R0), (.5, R0), (.51, .2), (.95, .15), (1.1, .46), (1.18, .4), (1.3, .1), (1.6, .1)], 10))
    for k in range(8): b = k * np.pi / 4 + .2; d = np.array([np.sin(b), 0, np.cos(b)]); JETS.append((here(M, c + d * .44 * s + UP * 1.14), here(M, c + d * .58 * s + UP * .41), .085))
    for k in range(5): b = k * 1.2566 + .5; d = np.array([np.sin(b), 0, np.cos(b)]); JETS.append((here(M, c + d * .20 * s + UP * 1.52), here(M, c + d * .30 * s + UP * 1.13), .05))


# --- shipyard and salt ------------------------------------------------------------------------------------------------------------------------------------------------------------
def on_stocks(M, L=5.2, B=1.7):
    """造船台の船骨: the keel laid, the ribs up, planks half way: what a shipyard shows of itself."""
    n = 11; X = np.linspace(-L / 2, L / 2, n); half = B / 2 * np.interp(np.linspace(0, 1, n), [0, .15, .5, .8, 1], [.55, .85, 1, .74, .10]); [M.box("wood", (x, .12, 0), (.24, .24, 1.0), tone(OAK, .06), bevel=.02) for x in np.linspace(-L / 2 + .3, L / 2 - .4, 5)]; M.beam("wood", (-L / 2 - .1, .32, 0), (L / 2, .32, 0), .16, .18, tone(OAK * 1.1, .05)); M.beam("wood", (L / 2, .30, 0), (L / 2 + .55, 1.50, 0), .15, .16, tone(OAK * 1.1, .05), up=(0, 0, 1)); M.beam("wood", (-L / 2, .30, 0), (-L / 2 - .12, 1.40, 0), .15, .16, tone(OAK * 1.1, .05), up=(0, 0, 1)); S = lambda x, h, u: np.array([[x, .36 + u_ ** 1.7 * .98, s_ * h * np.sin(min(u_ * 1.9, np.pi / 2)) ** .8] for s_, u_ in [(np.sign(k) or 1, abs(k)) for k in u]])
    for x, h in zip(X, half): M.bar("wood", S(x, h, np.linspace(-1, 1, 13)), .075, .085, tone(rgb("#c39a62"), .07), up=(1, 0, 0), bevel=.012)
    for i, (u0, u1) in enumerate(((.10, .24), (.25, .39), (.40, .54), (.55, .69))):
        for s_ in (-1, 1): e = n if i < 3 else 7; P = np.array([[S(x, h + .045, [s_ * u])[0] for x, h in zip(X[:e], half[:e])] for u in (u0, u1)]); M.sheet("wood", P, tone(rgb("#b98a55"), .08), double=True, shadow=(P.reshape(-1, 3), [[j, j + 1, e + j + 1] for j in range(e - 1)] + [[j, e + j + 1, e + j] for j in range(e - 1)]))
    for x in (-1.6, .2, 1.8): M.beam("wood", (x, 0, B / 2 + .55), (x, .92, B / 2 - .02), .08, .08, tone(OLDWOOD, .06), up=(1, 0, 0), step=9)
    [M.box("board", (-1.2 + .05 * k, .05 + .055 * k, B / 2 + 1.05), (2.2, .045, .24), tone(BOARD, .07), ry(3 * k), bevel=.006) for k in range(4)]


def salt_pan(M, a=4.0, seed=0):
    """塩田: four shallow squares behind dykes of clay and board; in each the brine is a little nearer to salt, from green to rose to white."""
    h = a / 2; cols = [rgb("#5fae9e"), rgb("#8fc0ae"), rgb("#e3a7a4"), rgb("#efe9e2")]; M.box("soil", (0, -.06, 0), (a, .04, a), rgb("#cdbb98"), bevel=0, g="flat", shadow=False)
    for k, (x, z) in enumerate(((-h / 2, -h / 2), (h / 2, -h / 2), (-h / 2, h / 2), (h / 2, h / 2))): (M.box("plaster", (x, -.018, z), (h - .16, .012, h - .16), cols[k] * .97, bevel=0, g="flat", shadow=False) if k == 3 else POOLS.append((here(M, (x, -.004, z)), (h - .16) * .7071, 4, k + 1)))
    for q in (-h, 0, h): [M.box("board", (q * e + 0 * (1 - e), .035, q * (1 - e)), (.16, .13, a + .16) if e else (a + .16, .13, .16), tone(rgb("#b79a70"), .05), bevel=.02, g="flat", shadow=False) for e in (1, 0)]
    r = np.random.default_rng(seed + 3); [salt_pile(M, (h / 2 + r.uniform(-.5, .5), -.02, h / 2 + r.uniform(-.5, .5)), .30, k) for k in range(3)]


def salt_mill(M, seed=0, h=3.1):
    """塩田の風車: a little tower of lime with six sails of cloth that lifts the brine from pan to pan."""
    M.tag = "saltmill."; M.lathe("plaster", (0, 0, 0), np.array([(-.1, .92), (1.0, .82), (h * .8, .70)]), PLASTER, 16, cap=(False, True), shadow=False); dr = Drum((0, 0, 0), .95, .06); q = np.pi * .95; wall(M, dr, -q * .7, q * .5, -.1, .42, PALE, course=.26, brick=.44, seed=3, spread=.08); M.lathe("tile", (0, 0, 0), [(h * .8, .86), (h * .8 + .10, .84), (h * .8 + .62, .34), (h * .8 + .86, .05)], CLAY, 16, shadow=False); M.cast(*cone((0, -.1, 0), [(0, .92), (h * .8, .74), (h * .8 + .1, .84), (h * .8 + .9, .1)], 9)); f = tangent(Drum((0, 0, 0), .90), np.radians(-8) * .90); portal(M, Frame(f.o + UP * 0, f.r), 0, .70, 1.42, JADE, d=.03, step=True)
    with Put(M, (0, h * .86, 0), -28):
        M.lathe("wood", (0, 0, 0), [(0, .07), (1.18, .07)], OAK, 8, rot=rx(90))
        with Loose(M, "sails", (0, 0, 1.10), (0, 0, 1), "spin", speed=-.55, wind=True):
            for k in range(6): a = k * np.pi / 3; d, e = np.array([np.cos(a), np.sin(a), 0]), np.array([-np.sin(a), np.cos(a), 0]); c = np.array([0, 0, 1.10]); M.beam("wood", c, c + d * 1.45, .05, .05, tone(OAK, .05), up=(0, 0, 1), step=9); P = np.array([[c + d * s + e * t * (.12 + .42 * s / 1.45) + [0, 0, .06 * np.sin(np.pi * t)] for t in (0, .5, 1)] for s in np.linspace(.30, 1.40, 4)]); M.sheet("fabric", P, IVORY, double=True, shadow=(P.reshape(-1, 3), [[i * 3 + j, i * 3 + j + 1, i * 3 + 4 + j] for i in range(3) for j in range(2)] + [[i * 3 + j, i * 3 + 4 + j, i * 3 + 3 + j] for i in range(3) for j in range(2)]))
            M.lathe("iron", (0, 0, 1.10), [(-.06, .10), (.08, .10), (.14, .03)], IRON, 9, rot=rx(90), shadow=False)
    M.tag = ""


def pergola(M, L=2.4, D=1.6, h=1.85, seed=0):
    """葡萄棚: four posts of lime, poles across, vines over them."""
    for x in (-L / 2 + .12, L / 2 - .12):
        for z in (-D / 2 + .12, D / 2 - .12): M.box("plaster", (x, h / 2, z), (.22, h, .22), PLASTER * .98, bevel=.03); M.box("trim", (x, h + .03, z), (.30, .08, .30), tone(PALE, .04), bevel=.015, shadow=False)
    for z in (-D / 2 + .12, D / 2 - .12): M.beam("wood", (-L / 2 - .15, h + .13, z), (L / 2 + .15, h + .13, z), .09, .11, tone(OLDWOOD, .06))
    for x in np.linspace(-L / 2 + .05, L / 2 - .05, 7): M.beam("wood", (x, h + .22, -D / 2 - .15), (x, h + .22, D / 2 + .15), .055, .07, tone(OLDWOOD, .08), step=9)
    r = np.random.default_rng(seed + 2); [tuft(M, (r.uniform(-L / 2, L / 2), h + .30, r.uniform(-D / 2, D / 2)), (.75, .32, .62), "ivy", WHITE_ * [1.1, 1.08, .9], 9, (.30, .46), r=r, sway=.10) for _ in range(9)]


def white_rocks(M, seed=0, spots=((0, 0, 1.0), (.85, .30, .62), (-.78, .34, .5), (.25, .72, .38)), tint=None): [M.rock((x, s * .20, z), (s * 1.35, s * 1.05, s * 1.15), tone(CHALKY * .97 if tint is None else tint, .05), sub=3 if s > .55 else 2, cuts=9, rough=.30) for i, (x, z, s) in enumerate(spots)]


def lateen(M, L=2.9, B=.98, tint=IVORY, hull=SKYBLUE, tag="", sail=True):
    """漁船: a small boat with one lateen sail, an eye of white painted at her bow."""
    rowboat(M, (0, 0, 0), 0, 3, L, B, hull); M.lathe("wood", (.25, .12, 0), [(0, .045), (2.35, .028)], tone(OAK * 1.2, .05), 7); a = np.radians(52); d = np.array([-np.cos(a), np.sin(a), 0]); c = np.array([.22, 1.62, .06]); p, q = c - d * 1.15, c + d * 1.55; M.beam("wood", p, q, .045, .045, tone(OAK * 1.2, .05), up=(0, 0, 1), step=9)
    if sail: e = np.array([-L * .42, .52, .30]); n = 7; S = np.array([[(p + (q - p) * u) * (1 - v) + (e + (q - e) * u) * v + np.array([.05, 0, .30]) * np.sin(np.pi * v) * (1 - u) * .8 for v in np.linspace(0, 1, 5)] for u in np.linspace(.02, .98, n)]); M.sheet("fabric", S, np.asarray(tint) * .98, np.sin(np.linspace(0, np.pi, 5))[None] * np.ones((n, 1)) * .15, "cloth", double=True, exact=True, shadow=(S.reshape(-1, 3), [[i * 5 + j, i * 5 + j + 1, i * 5 + 6 + j] for i in range(n - 1) for j in range(4)] + [[i * 5 + j, i * 5 + 6 + j, i * 5 + 5 + j] for i in range(n - 1) for j in range(4)]))
    else: furled(M, p + d * .1, q - d * .1, .075, 2, tint)
