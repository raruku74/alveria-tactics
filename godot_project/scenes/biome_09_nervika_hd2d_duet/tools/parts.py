"""部品箱: builds single pieces of the winter village round their own origin (1 unit = 1 m, y = 0 is the ground), lights each of them on open
snow and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd hands them out.
Usage: python parts.py <out_dir> [names]        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import bake, land
from bake import f4, i4, SCALE, base, CARDS, Light
from world import *
from world import BODIES
from arch import *
from goods import *
from goods import FLAMES, SMOKES
from trees import *
from kit import Kit, KIND, GROUPS, unit

OUT = sys.argv[1] if len(sys.argv) > 1 else "."; O = (0.0, 0.0, 0.0)


def step_wall(M):
    f = south(-2, 0, 0); wall(M, f, 0, 4, -.05, .90, course=.30, brick=.56, seed=3, spread=.12); coping(M, f, 0, 4, 1.02, 3); M.solid(-2, 0, -.40, 2, 1.0, -.02)
def flight(M):
    stairs(M, -2, 2, 0, 1, 0, 1, seed=1)
    for x in (-2.12, 2.12): M.box("trim", (x, .53, .52), (.24, 1.12, 1.06), tone(PALE, .04), bevel=.024, jit=.006); M.cap((x, 1.09, .52), .24, 1.06, .12, seed=3); M.box("trim", (x, .62, 1.08), (.30, 1.30, .26), tone(PALE, .04), bevel=.03); M.heap((x, 1.26, 1.08), .19, .16, 5, n=5, seg=10)
def slabs(M):
    paving(M, -2, 2, -2, 2, .02); M.box("stone", (0, -.035, 0), (4, .02, 4), MORTAR * .72, bevel=0, g="flat", shadow=False)
    for i, (x, z, r) in enumerate(((-1.7, -1.75, .5), (1.72, -1.6, .42), (1.75, 1.72, .5), (-1.78, 1.5, .34), (.2, -1.86, .30))): M.heap((x, -.03, z), r, .10 + .05 * (i % 2), i, squash=.7 + .2 * (i % 3), yaw=i * 40, n=5, seg=14)
def flag(M):
    M.box("trim", (0, .07, -.02), (.34, .18, .34), tone(GRANITE, .05), bevel=.03, jit=.012); M.beam("wood", (0, .1, 0), (0, 2.95, 0), .10, .10, tone(TIMBER, .06), up=(0, 0, 1)); M.heap((0, 2.95, 0), .10, .12, 3, n=5, seg=9); M.heap((.04, -.04, -.04), .40, .22, 4, squash=.8); banner(M, south(0, 0, 0), 0, 2.78, .62, 1.95)
def eaves(M): M.beam("wood", (-1, 1.96, 0), (1, 1.96, 0), .10, .12, tone(TIMBER, .06)); M.pillow((-1.02, 2.02, -.10), (1.02, 2.02, -.10), (-1.02, 2.02, .12), .13, 2, nu=14, nv=4, lump=.4); M.spikes((-.96, 1.93, .06), (.96, 1.93, .06), 22, .08, .62, .024, 3)
def fall(M): f = south(-1, 0, 0); wall(M, f, -.3, 2.3, -.1, .98, course=.28, brick=.5, seed=15); coping(M, f, -.32, .10, 1.06, 2, ice=False); coping(M, f, 1.90, 2.32, 1.06, 3, ice=False); icefall(M, f, .05, 1.95, 1.0, 0, seed=4, deep=.18); M.solid(-1.3, 0, -.4, 1.3, .98, -.02)
def drift(M): [M.heap((x, -.05, z), r, h, i, squash=q, yaw=y, n=8, seg=20) for i, (x, z, r, h, q, y) in enumerate(((0, 0, 1.05, .52, 1.5, 20), (.95, .30, .70, .34, 1.4, 35), (-.85, -.25, .62, .28, 1.6, 10)))]
def reeds(M): [blades(M, (x, -.02, z), r, "reed" if i % 3 else "grass", WHITE_, n=2, aspect=1.7 if i % 3 else 1.0) for i, (x, z, r) in enumerate(((0, 0, .72), (.34, .16, .60), (-.32, .12, .50), (.10, -.26, .66), (-.12, .30, .42)))]
def rocks(M): [(M.rock((x, s * .16, z), (s * 1.3, s * .95, s * 1.05), tone((GRANITE, DARKSTONE)[i % 2], .06), sub=3, cuts=8), M.heap((x + .02, s * .40, z - .02), s * .50, s * .32, i, squash=.9, n=6, seg=13)) for i, (x, z, s) in enumerate(((0, 0, .95), (.78, .22, .52), (-.66, .30, .40)))]
def lit(f, e, reach, size): return lambda M: lamps(f(M), e, reach, size)
def grown(x, r=0): return lambda M: (x(M), M.heap((0, -.08, 0), .42 + r, .24 + r * .4, 5))


# name -> builder, (what is moved to the origin)
PARTS = dict(
    storehouse=(lambda M: store(M, 0, 0, 0),), stone_hut=(lambda M: hut(M, 0, 0, 0),), house_wood=(lambda M: house(M, -2.1, -1.8, 2.1, 1.8, 0, 2.0, style="mixed", seed=5, g="world", tag="house."),), house_stone=(lambda M: house(M, -1.7, -1.9, 1.7, 1.9, 0, 2.1, seed=7, ridge_="z", g="world", tag="house."),),
    step_wall=(step_wall,), stairs=(flight,), paving_4x4=(slabs,), bridge=(lambda M: bridge(M, -1.14, 1.14, -1, 1, .03),), jetty=(lambda M: jetty(M, -1, 1, -1, 1), (0, WATER, 0)), fence=(lambda M: fence(M, (-2, 0, 0), (2, 0, 0), 2, .70, ground=lambda p: 0.0),),
    firewood_rack=(lambda M: firewood(M, O, 1.86, 1.08, .70, 0, 1),), chopping_block=(lambda M: block(M, O, 2),), log_pile=(lambda M: log_pile(M, O, 0, 4, 2.0, .15, 3),), barrels=(lambda M: [barrel(M, (0, 0, 0), seed=1), barrel(M, (.52, 0, .10), .54, seed=2), barrel(M, (.22, 0, .56), .50, seed=3)],), crates=(lambda M: [crate(M, O, seed=1), crate(M, (.04, .42, .02), (.42, .32, .36), 12, seed=2), crate(M, (.62, 0, .10), (.46, .36, .42), -8, seed=3)],), supplies=(lambda M: supplies(M, O, 0, 4),),
    freight_sledge=(lambda M: freight_sledge(M, O, 0, 2),), small_sled=(lambda M: small_sled(M, O, 0, 4, "wood"),), boat=(lambda M: boat(M, O, 0, 1),), bench=(lambda M: bench(M, O),),
    lantern_post=(lit(lambda M: lantern_post(M, O, 2.02), 1.55, 5.0, .075),), road_marker=(lit(lambda M: marker(M, O, 1.72, (.04, .02), True, 5), .95, 3.8, .055),), torch=(lit(lambda M: torch(M, O, 1.45, 1), 1.6, 4.6, .12),), brazier=(lit(lambda M: brazier(M, O, 1.05, 1), 3.4, 6.2, .22),), hearth=(lit(lambda M: hearth(M, O, 0, 3), 1.7, 4.8, .16),), snow_lantern=(lit(lambda M: snow_lantern(M, O, .92, 2), .75, 2.6, .10),), banner=(flag,),
    spruce_tall=(grown(lambda M: spruce(M, O, 7.0, 3, 1.0, .22), .2),), spruce=(grown(lambda M: spruce(M, O, 4.6, 8, 1.0, .23), .1),), spruce_young=(lambda M: spruce(M, O, 1.9, 4, 1.0, .27),), birch=(grown(lambda M: birch(M, O, 5.0, 25, (.3, .1))),), bush_snow=(lambda M: bush(M, O, .72, 3),), reeds_dry=(reeds,),
    rock_snow=(rocks,), snow_drift=(drift,), icicles=(eaves,), icefall=(fall,), ice_blocks=(lambda M: ice_blocks(M, O, 0, 2),), fish_rack=(lambda M: fish_rack(M, O, 0, 1),),
)


def make(name):
    build, off = (PARTS[name] + (O,))[:2]; [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES)]; M = Kit(); build(M); living(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); V = V - off; at = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, at)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]; of = lambda *q: np.isin(own, [i for i, b in enumerate(kinds) if b in q])
    # its own solid faces, the cushions of its foliage and a field of snow round it
    vown = np.searchsorted(at, np.arange(len(V)), side="right") - 1; kind = np.floor(UV[:, 0] / 64).astype(int); kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1; solid = ~of("shade", "shadefar", "rime", "snow", "flame", "smoke", *CARDS) & (kind[F[:, 0]] != KIND["glow"]); white = (kind == KIND["snow"]) | np.isin(vown, [i for i, b in enumerate(kinds) if b == "snow"])
    VV, FF, op, alb = [V], [F[solid]], [np.where(of("cloth")[solid], .22, 0.0)], [np.clip((np.clip(T, 0, 1) ** 2.2 @ [.3, .55, .15]) * np.where(white, 1.0, 1.35), 0, .80)]; o = len(V)
    for v, f, q in M.ghosts: VV.append(v - off); FF.append(f + o); op.append(np.full(len(f), q)); alb.append(np.full(len(v), .22)); o += len(v)
    g = np.concatenate([np.linspace(-60, -10, 5), np.linspace(-9, 9, 25), np.linspace(10, 60, 5)]); X, Z = np.meshgrid(g, g); n = len(g); a = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); VV.append(np.stack([X, 0 * X - .012, Z], -1).reshape(-1, 3)); FF.append(np.concatenate([np.stack([a, a + n + 1, a + 1], 1), np.stack([a, a + n, a + n + 1], 1)]) + o); op.append(np.zeros(2 * len(a))); alb.append(np.full(n * n, .72)); o += n * n; pool_ = sum(map(len, FF))
    VV.append(np.array([[-1, -90, -1], [1, -90, -1], [1, -90, 1.0]])); FF.append(np.array([[0, 1, 2]]) + o); op.append(np.zeros(1)); alb.append(np.zeros(3)); VV, FF, op, alb = map(np.concatenate, (VV, FF, op, alb)); AN = np.concatenate([N, np.repeat(UP[None], len(VV) - len(V), 0)])
    fires = np.array([[*(np.asarray(f[0], float) - off), *f[1:4]] for f in FIRES] or [[0, -80, 0, 0, .1, .01]]); L = Light(VV, FF, op, pool_, fires); D = L.direct(VV, AN, 4, 4); em = np.zeros(len(VV)); em[:len(V)] = np.where(kind == KIND["glow"], MK, 0); rad = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2, D[:, 2]], 1); L.rad = f4(rad * alb[:, None]); G = L.gather(VV, AN, 16); L.rad = f4((rad + G) * alb[:, None]); G = L.gather(f4(V), f4(N), 72, 5); G[:, 2] += L.direct(V, N, 0, 6)[:, 1]
    G = (np.clip(G / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1"); TT = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1"); out = []; bodies = {}
    for i, k in enumerate(keys):
        mat, cast, _, _, _ = GROUPS[base(k)]; draw = mat != "shade"; u, inv = np.unique(F[own == i], return_inverse=True); f = i4(inv.reshape(-1)); id_ = "part_%s_%s" % (name, k.replace(".", "_"))
        with open(os.path.join(OUT, id_ + ".bin"), "wb") as h:
            h.write(V[u].astype("<f4").tobytes())
            if draw: h.write(N[u].astype("<f4").tobytes()); h.write(UV[u].astype("<f4").tobytes()); h.write(TT[u].tobytes()); h.write(G[u].tobytes())
            h.write(f.astype("<i4").tobytes())
        out.append(dict(name=id_, group=base(k), material=mat, cut=k.split(".")[0] if "." in k else "", verts=len(u), tris=len(f) // 3, draw=int(draw), cast=int(cast), spare=0, mirror=0))
    for k, v in BODIES.items(): t = np.concatenate([p[f].reshape(-1, 3) for p, f in v]) - off; t.astype("<f4").tofile(OUT + "/part_%s_body_%s.f32" % (name, k)); bodies[k] = len(t)
    r3 = lambda a: [round(float(v), 4) for v in a]; air = np.isin(vown, [i for i, b in enumerate(kinds) if b == "smoke"]); lo, hi = V[~air].min(0), V[~air].max(0)
    return name, dict(meshes=out, size=r3(hi - lo), lamps=[r3([*(np.asarray(p) - off), e, s]) for p, e, s in LAMPS], bodies=bodies)


if __name__ == "__main__":
    want = [n for n in PARTS if not sys.argv[2:] or n in sys.argv[2:]]; bake.lib(); got = {}
    old = json.load(open(OUT + "/parts.json")) if sys.argv[2:] and os.path.exists(OUT + "/parts.json") else {}
    with ProcessPoolExecutor(3) as pool:
        for name, p in pool.map(make, want): got[name] = p; print("%-14s %6d triangles  %s m  %d lamps  %s" % (name, sum(m["tris"] for m in p["meshes"] if m["draw"]), " x ".join("%.1f" % v for v in p["size"]), len(p["lamps"]), p["bodies"]), flush=True)
    json.dump({n: got.get(n) or old[n] for n in PARTS if n in got or n in old}, open(OUT + "/parts.json", "w"))
