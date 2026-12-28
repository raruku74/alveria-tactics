"""部品箱: builds single pieces of the oasis round their own origin (1 unit = 1 m, y = 0 is the ground), lights each of them on open sand
and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd hands them out.
Usage: python parts.py <out_dir>        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
import bake, world, tiles
from bake import f4, i4, fp, SCALE, base, CARDS, Light
from world import *
from arch import *
from kit import Kit, KIND, GROUPS, unit

OUT = sys.argv[1]; E1 = 1.0


def shade(style, tint, seed, w=3.0, d=2.2):
    def f(M):
        for x in (-w / 2, w / 2): pole(M, (x, 0, d / 2), 2.45); pole(M, (x, 0, -d / 2), 2.98)
        awning(M, (-w / 2, 2.98, -d / 2), (w / 2, 2.98, -d / 2), (w / 2, 2.42, d / 2), (-w / 2, 2.42, d / 2), tint, style=style, seed=seed, tag="shade.")
        CUTS["shade"] = dict(y=None, floor=0, polys=[], box=[0, 0, 0, 0]); tall(-w / 2, 2.2, -d / 2, w / 2, 3.1, d / 2, "shade"); [lamp(p, .55, 3.6, .05) for p in lamp_string(M, (-w / 2, 2.40, d / 2), (w / 2, 2.40, d / 2), 3, .16)]
    return f


def spring(M): fountain(M, (0, 0, 0)); JETS.extend([("pool", 0, 0, .80, .34), ("bowl", 0, 0, .38, .865), ("jet", 0, 1.12, 0, .36), ("drip", 0, .865, 0, .43, .345)])
def strings(M): [pole(M, (x, 0, 0), 2.5) for x in (-2, 2)]; [lamp(p, .8, 3.8, .05) for p in lamp_string(M, (-2, 2.45, 0), (2, 2.45, 0), 6, .35)]
def posts(M): [lamp(p, 1.1, 4.6, .07) for p in lamp_post(M, (0, 0, 0), 2.3)]
def star(M):
    X, Z = np.meshgrid(np.linspace(0, 2, 5), np.linspace(0, 2, 5))
    for sx in (-1, 1):
        for sz in (-1, 1): medal(M, np.stack([sx * X, 0 * X + .024, sz * Z], -1), X, Z)
def slabs(M): paving(M, -2, 2, -2, 2, .02); M.add("pave", np.array([[-2, -.04, -2], [2, -.04, -2], [2, -.04, 2], [-2, -.04, 2]], float), np.repeat(UP[None], 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], PAVE * .4, 0.0, "flat")
def step_wall(M):
    f = south(-2, 0, 0); hs = [Arch(.5 + k, .25, .42, .64, .10) for k in range(4)]; wall(M, f, 0, 4, 0, .775, course=.29, brick=.60, holes=hs, spread=.10); strip(M, CHEVRON, f, 0, 4, .775, d=.012); ledge(M, f, 0, 4, .90, .075, .13, TRIM, .72, back=.24, g="world"); M.solid(-2, 0, -.6, 2, .98, -.02)
    for A in hs: niche(M, f, A, .10, 0, FIELD, ringw=.06, base=HONEY); M.box("trim", f(A.c, .052, -.035), (.62, .104, .17), TRIM * .94, f.m, bevel=.014, shadow=False); spandrel(M, f, A, A.c - .36, A.c + .36, A.y0, .775, .002, "stone", STONE * .93, "world")
def flight(M):
    stairs(M, -2, 2, 0, 1, 0, 1); M.add("stone", np.array([[-2, -.11, 1.02], [2, -.11, 1.02], [2, .89, .02], [-2, .89, .02]]), np.repeat(unit(np.array([[0, 1.0, 1.0]])), 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], MORTAR * .7, 0.0, "flat")
    for x in (-2.1, 2.1): M.box("trim", (x, .44, .42), (.20, .88, 1.0), TRIM * .95, bevel=.02)
def tile_wall(M): f = south(-1, 0, 0); tiles(M, FIELD, f, 0, 2, .12, 2.12, 0.0); M.box("trim", f(1, .06, .0), (2.16, .12, .16), TRIM, f.m); M.box("trim", f(1, 2.18, .0), (2.16, .12, .16), TRIM, f.m); [M.box("trim", f(s, 1.12, .0), (.08, 2.0, .12), TRIM, f.m, shadow=False) for s in (-.04, 2.04)]; M.solid(-1.05, 0, -.10, 1.05, 2.2, -.01)
def small_dome(M): c = np.zeros(3); M.lathe("trim", c, [(0, 1.62), (.10, 1.62), (.12, 1.54), (.62, 1.54), (.66, 1.64), (.78, 1.64)], TRIM, 40, sharp=True); lathe_tiles(M, BANDS, c, [(.16, 1.555), (.60, 1.555)], 40, v0=.06); dome(M, c + UP * .78, 1.5, 2.15, ribs=16, seg=64, n=18); M.cast(*lathe_body(c, [(0, 1.6), (.8, 1.6), (1.9, 1.5), (2.9, .5), (3.2, .03)], 16))


# name -> builder, (what is moved to the origin)
PARTS = dict(
    awning_red=(shade(2, MADDER * 1.02, 6),), awning_blue=(shade(2, INDIGO * 1.25, 1),), awning_teal=(shade(2, TEAL * 1.08, 5),), awning_stripe=(shade(1, MADDER, 2),), awning_gold=(shade(1, rgb("#e0a63c"), 4),),
    palm_tall=(lambda M: palm(M, (0, 0, 0), 7.2, (.8, -.4), seed=3),), palm=(lambda M: palm(M, (0, 0, 0), 5.8, (-.5, .3), seed=8),), palm_young=(lambda M: palm(M, (0, 0, 0), 3.2, (.2, .1), seed=14, n=20, L=2.0, dates=False, skirt=4),),
    bush=(lambda M: bush(M, (0, 0, 0), 1.0, seed=4),), papyrus=(lambda M: [blades(M, (x, 0, z), 1.3, "papyrus", PAPY, n=2, aspect=1.7) for x, z in ((0, 0), (.35, .2), (-.3, .15))],), reeds=(lambda M: [blades(M, (x, 0, z), 1.2, "reed", REED, n=2, aspect=1.7) for x, z in ((0, 0), (.4, .1), (-.35, .2))],), grass=(lambda M: [blades(M, (x, 0, z), .42, n=2) for x, z in ((0, 0), (.4, .25), (-.35, .2), (.1, -.3))],),
    fountain=(spring,), lamp_post=(posts,), lamp_string=(strings,), jars=(lambda M: jar_group(M, (0, 0, 0), 6, 3, .42),), jar_big=(lambda M: jar(M, (0, 0, 0), .95, VASE, rgb("#c08a5a"), glaze=INDIGO, handles=True),),
    spice_stall=(lambda M: spice_stall(M, (0, 0, 0), 0, 1),), cart=(lambda M: cart(M, (0, 0, 0), 20),), crates=(lambda M: [crate(M, (0, 0, 0)), crate(M, (.05, .43, .02), (.42, .36, .36), 12), crate(M, (.66, 0, .08), (.46, .36, .42), -8)],), carpet=(lambda M: carpet(M, (0, 0, 0), 1.18, 1.78),), cloth_rolls=(lambda M: [table(M, (0, 0, 0), 1.2, .5, .42)] + [rolled(M, (.0, .52 + .0, -.13 + .20 * i), 1.0, .09, 0, c) for i, c in enumerate((MADDER, TEAL * 1.1))],),
    star_floor=(star,), paving_4x4=(slabs,), step_wall=(step_wall,), stairs=(flight,), tile_wall=(tile_wall,), dome=(small_dome,),
    gate=(lambda M: (gate(M), caps(M)), (14, L2, 2.5)), wall=(lambda M: (curtain(M, 17.38, 22.0, "wall_east", "", 2, 32), caps(M)), (19.69, L2, 2.5)), beacon=(lambda M: beacon(M, 0, 0, 0),), wind_tower=(lambda M: windtower(M, (0, 0, 0)),),
    house_white=(lambda M: house(M, -1.8, -1.7, 1.8, 1.7, 0, 3.6, seed=3),), house_mud=(lambda M: house(M, -1.9, -1.6, 1.9, 1.6, 0, 3.0, MUD * 1.05, "mud", seed=9),), house_dome=(lambda M: house(M, -2.2, -2.1, 2.2, 2.1, 0, 3.6, seed=5, dome_=True),),
)


def make(name, build, off=(0, 0, 0)):
    [q.clear() for q in (FIRES, LAMPS, BOXES, CUTS, STANDS, JETS, STAKES)]; M = Kit(); build(M); springs(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); V = V - off; at = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, at)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]; of = lambda *q: np.isin(own, [i for i, b in enumerate(kinds) if b in q])
    # its own solid faces, the cushions of its leaves and a floor of sand round it
    vown = np.searchsorted(at, np.arange(len(V)), side="right") - 1; kind = np.floor(UV[:, 0] / 64).astype(int); kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1; solid = ~(of("shade", "shadefar", "spring", "cap", *CARDS)) & (kind[F[:, 0]] != KIND["glow"])
    VV, FF, op, alb = [V], [F[solid]], [np.where(of("cloth")[solid], .22, 0.0)], [np.clip((np.clip(T, 0, 1) ** 2.2 @ [.3, .55, .15]) * 1.45, 0, .62)]; o = len(V)
    for v, f, q in M.ghosts: VV.append(v - off); FF.append(f + o); op.append(np.full(len(f), q)); alb.append(np.full(len(v), .10)); o += len(v)
    g = np.concatenate([np.linspace(-60, -10, 5), np.linspace(-9, 9, 25), np.linspace(10, 60, 5)]); X, Z = np.meshgrid(g, g); n = len(g); a = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); VV.append(np.stack([X, 0 * X - .012, Z], -1).reshape(-1, 3)); FF.append(np.concatenate([np.stack([a, a + n + 1, a + 1], 1), np.stack([a, a + n, a + n + 1], 1)]) + o); op.append(np.zeros(2 * len(a))); alb.append(np.full(n * n, .34)); o += n * n; pool_ = sum(map(len, FF))
    VV.append(np.array([[-1, -90, -1], [1, -90, -1], [1, -90, 1.0]])); FF.append(np.array([[0, 1, 2]]) + o); op.append(np.zeros(1)); alb.append(np.zeros(3)); VV, FF, op, alb = map(np.concatenate, (VV, FF, op, alb)); AN = np.concatenate([N, np.repeat(UP[None], len(VV) - len(V), 0)])
    fires = np.array([[*(np.asarray(f[0], float) - off), *f[1:4]] for f in FIRES] or [[0, -80, 0, 0, .1, .01]]); L = Light(VV, FF, op, pool_, fires); D = L.direct(VV, AN, 4, 4); em = np.zeros(len(VV)); em[:len(V)] = np.where(kind == KIND["glow"], MK, 0); rad = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2, D[:, 2]], 1); L.rad = f4(rad * alb[:, None]); G = L.gather(VV, AN, 16); L.rad = f4((rad + G) * alb[:, None]); G = L.gather(f4(V), f4(N), 72, 5); G[:, 2] += L.direct(V, N, 0, 6)[:, 1]
    G[np.isin(vown, [i for i, b in enumerate(kinds) if b == "cap"])] = [.75, .10, .55, .10]; G = (np.clip(G / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1"); TT = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1"); out = []
    for i, k in enumerate(keys):
        mat, cast, _, _, _ = GROUPS[base(k)]; draw = mat != "shade"; u, inv = np.unique(F[own == i], return_inverse=True); f = i4(inv.reshape(-1)); id_ = "part_%s_%s" % (name, k.replace(".", "_"))
        with open(os.path.join(OUT, id_ + ".bin"), "wb") as h:
            h.write(V[u].astype("<f4").tobytes())
            if draw: h.write(N[u].astype("<f4").tobytes()); h.write(UV[u].astype("<f4").tobytes()); h.write(TT[u].tobytes()); h.write(G[u].tobytes())
            h.write(f.astype("<i4").tobytes())
        out.append(dict(name=id_, group=base(k), material=mat, cut=k.split(".")[0] if "." in k else "", verts=len(u), tris=len(f) // 3, draw=int(draw), cast=int(cast), spare=0, mirror=0))
    r3 = lambda a: [round(float(v), 4) for v in a]; lo, hi = V.min(0), V.max(0)
    return dict(meshes=out, size=r3(hi - lo), lamps=[r3([*(np.asarray(p) - off), e, s]) + [cut] for p, e, s, cut in LAMPS], cuts={k: dict(y=None if c["y"] is None else float(c["y"] - off[1]), floor=float(c["floor"] - off[1])) for k, c in CUTS.items()}, boxes=[[b[0]] + r3(np.array(b[1:]) - np.tile(off, 2)) for b in BOXES if b[0] in CUTS])


if __name__ == "__main__":
    only = sys.argv[2:]; box = {}
    for name, p in PARTS.items():
        if only and name not in only: continue
        box[name] = make(name, *p); print("%-14s %6d triangles  %s m  %d lamps" % (name, sum(m["tris"] for m in box[name]["meshes"] if m["draw"]), " x ".join("%.1f" % v for v in box[name]["size"]), len(box[name]["lamps"])), flush=True)
    json.dump(box, open(OUT + "/parts.json", "w"))
