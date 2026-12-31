"""部品箱: builds single pieces of the mountain federation round their own origin (1 unit = 1 m, y = 0 is the ground they stand on; faces of rock and the
threads of a fall hang down from y = 0), lights each of them on open ground and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd
hands them out. Usage: python parts.py <out_dir> [names]        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import bake, land, goods
from bake import f4, i4, SCALE, base, CARDS, Light
from world import *
from world import BODIES, MOVES, FLAMES, SMOKES
from arch import *
from goods import *
from granite import *
from trees import *
import trees
trees.REACH = None                          # nobody knows where a map will put a tree: every crown may hide somebody
from kit import Kit, KIND, GROUPS, ICO, unit

OUT = sys.argv[1] if len(sys.argv) > 1 else "."; O = (0.0, 0.0, 0.0)


# the turf over a rock has the plain colour of Kit.land(), because a piece may stand anywhere
def sod(M, V, N, F): t = fbm(V * .9, 3, 32)[:, None]; M.add("soil", V, N, V[:, [0, 2]] * 0, F, land.TURF * (.86 + .34 * t), 0.0, "field", raw=True, shadow=False)


# --- pieces: y = 0 is the level a map puts them on ------------------------------------------------------------------------------------------------
def at(c, f):
    def go(M):
        with Put(M, c): f(M)
    return go
def cliff(w, h, seed, **k):                                                      # a face of rock that looks south, hung from its upper edge
    q = dict(lean=.13, out=.42, cap=.55, turf=sod); q.update(k); return lambda M: crag(M, [(-w / 2, 0), (w / 2, 0)], 0.0, -h, seed, **q)
def cliff_corner(r_, h, seed, **k): q = dict(lean=.13, out=.42, cap=.55, turf=sod); q.update(k); return lambda M: crag(M, soft_line([(0, -r_), (0, -.7), (.18, -.18), (.7, 0), (r_, 0)]), 0.0, -h, seed, **q)      # west side and south side
STEP = dict(lean=.05, out=.20, cell=(.62, .52), ds=.15)
def fort_wall(M): bankwall(M, south(-2, 0, 0), 0, 4, .02, -1.05, 21); M.solid(-2, -1.0, -.44, 2, -.02, -.02)
def fort_wall_breast(M): fort_wall(M); parapet(M, (-2, -.13), (2, -.13), 0, .40, .24, 5)
def fort_wall_corner(M): bankwall(M, south(0, 0, 0), 0, 2, .02, -1.05, 22); bankwall(M, west(0, 0, -2), 0, 2, .02, -1.05, 23); quoin(M, 0, 0, -1, 1, -1.05, -.14, h=.31, long=.52, short=.30); M.solid(.02, -1.0, -2, 2, -.02, -.02)
def slabs(M): paving(M, -2, 2, -2, 2, 0, PAVE * 1.02, spread=.045); M.box("stone", (0, land.PAVED - .05, 0), (4, .02, 4), MORTAR * .80, bevel=0, g="flat", shadow=False)
def rocks(M): boulders(M, [(-.42, 0, .05, .85), (.38, 0, -.22, .62), (.30, 0, .42, .40)], 6)
def scree(M): r = np.random.default_rng(8); [boulder(M, (x, -s * .1, z), s, 200 + i, sub=1) for i, (x, z, s) in enumerate(zip(r.normal(0, .75, 26), r.normal(0, .55, 26), r.uniform(.14, .42, 26)))]
def flowers(M): r = np.random.default_rng(5); q = r.uniform(-1, 1, (26, 2)); meadow(M, [(x, 0, z) for x, z in q[(q ** 2).sum(1) < 1]], 3, .15, .45)
def roses(M): [blades(M, (x, -.03, z), s, "berry", n=1, g="leaf", sway=.2) for x, z, s in ((-.42, .1, .46), (.36, -.22, .40), (.18, .40, .34))]
def pines(M): [dwarf(M, (x, -.04, z), s, i, n=2, round_=True) for i, (x, z, s) in enumerate(((-.5, .1, .85), (.5, -.25, .70), (.2, .5, .55)))]
def falls(M): fall(M, -1.2, 1.2, 0, .0, -4.0, 8, 3, .5); boulders(M, [(-1.45, -.05, .1, .7), (1.42, -.05, .15, .62), (-1.3, -3.9, .75, .9), (1.2, -3.9, .85, .8), (.1, -3.9, 1.15, .5)], 8)
def light_stone(M): lamp(lamp_stone(M, (0, -.03, 0), 1.02, 0, 1), 1.35, 4.8, .075)
def winch(M): windlass(M, "drum", "rocks", 620.0)
def wheel(M): [M.beam("wood", (sx * .42, 0, sz * .62), (sx * .42, 1.06, 0), .13, .13, tone(OAK, .05), up=(1, 0, 0), step=9) for sx in (-1, 1) for sz in (-1, 1)]; [M.box("wood", (sx * .42, .06, 0), (.16, .12, 1.7), tone(OAK, .05), bevel=.02) for sx in (-1, 1)]; tread_wheel(M, (0, 1.06, 0))
def tops(M, n=9, seed=4): r = np.random.default_rng(seed); spires(M, r.uniform(-2.4, 2.4, (n, 3)) * [1, 0, .7], r.uniform(3.2, 5.2, n), seed)
def summit(top, wide, seed, **k): return at((-12.0, 0, -9.0), lambda M: peak(M, 0, 0, top, wide, seed, 0.0, **k))


# name -> builder. A new piece is one more line here.
PARTS = dict(
    # buildings
    engineer_hall=lambda M: fort_hall(M, -4, 4, -1, 1, 0), watch_tower=lambda M: fort_tower(M, (0, 0), 0), barracks=lambda M: barracks(M, -2, 2, -1, 1, 0), barracks_long=lambda M: barracks(M, -3, 3, -1, 1, 0, 1.0, 16, "barracks.", 4), mountain_hut=lambda M: hut(M, -1.5, -1.5, 3, 3, 0), refuge=lambda M: refuge(M),
    # bridges: the deck lies at y = 0, the piers go down
    viaduct_2=lambda M: viaduct(M, -3, 3, -1, 1, .02, 2, -7.0), viaduct_3=lambda M: viaduct(M, -4.5, 4.5, -1, 1, .02, 3, -6.0, seed=5), arch_bridge=lambda M: viaduct(M, -2, 2, -1, 1, .02, 1, -2.2, seed=7), rope_bridge=lambda M: rope_bridge(M, -3, 3, 0, .03, .34), rope_bridge_long=lambda M: rope_bridge(M, -4.5, 4.5, 0, .03, .56, seed=4),
    # machines of the engineers
    rock_gate=lambda M: rock_gate(M, -1, 0, 0, 1), lift=lambda M: lift(M, -1, 0, 0, 2.0), lift_low=lambda M: lift(M, -1, 0, 0, 1.0), windlass=winch, tread_wheel=wheel, pull_post=lambda M: pull_post(M),
    # walls and steps
    fort_wall=fort_wall, fort_wall_breast=fort_wall_breast, fort_wall_corner=fort_wall_corner, stairs_2=lambda M: flight(M, -1, 1, 0, 1, 0, 1, 1), stairs_4=lambda M: flight(M, -2, 2, 0, 1, 0, 1, 3), stairs_open=lambda M: flight(M, -1.5, 1.5, 0, 1, 0, 1, 5, cheeks=False), paving_4x4=slabs,
    # rock: hung from its upper edge
    crag=cliff(6, 4.0, 31), crag_high=cliff(8, 8.0, 32, cell=(1.5, 1.9), ds=.28), crag_corner=cliff_corner(3.0, 8.0, 33, cell=(1.4, 1.7), ds=.27), rock_step=cliff(4, 1.15, 34, **STEP), rock_step_corner=cliff_corner(2.0, 1.15, 35, **STEP), ledge_rock=lambda M: ledge_rock(M), waterfall=falls, boulders=rocks, boulder_great=lambda M: boulder(M, O, 1.9, 5), scree=scree,
    # by the road
    bridge_light=light_stone, waymark=lambda M: waymark(M, O, 2.3), ibex_statue=lambda M: ibex_statue(M), banner_pole=lambda M: pole_banner(M, O, 2.9, .56, 1.4, seed=1), banner_wall=lambda M: banner(M, south(0, 0, 0), 0, 0, .56, 1.5, d=.10), road_rail=lambda M: rail(M, [(-2, 0, 0), (0, 0, 0), (2, 0, 0)], .52, 1, .85), split_bench=lambda M: bench(M, O),
    # what the engineers have ready
    ashlar_stack=lambda M: ashlar_stack(M), ashlar_small=lambda M: ashlar_stack(M, O, 0, 3, (2, 1)), bridge_truss=lambda M: truss(M, O, 0, 2.75, .80, 1), timber_pile=lambda M: timber_pile(M, O, 0, 2.4, 2), stone_sledge=lambda M: stone_sledge(M), firewood=lambda M: hut_wood(M),
    # trees and what grows below them
    spruce_tall=lambda M: spruce(M, (0, -.1, 0), 7.0, 11, round_=True), spruce=lambda M: spruce(M, (0, -.1, 0), 5.4, 12, round_=True), spruce_young=lambda M: spruce(M, (0, -.08, 0), 3.2, 13, round_=True), larch=lambda M: larch(M, (0, -.08, 0), 4.6, 32, round_=True), larch_small=lambda M: larch(M, (0, -.08, 0), 3.4, 34, round_=True), dwarf_pine=pines, alpenrose=roses, meadow=flowers, spruce_far=lambda M: spruce(M, (0, -.2, 0), 6.4, 91, near=False, round_=True), spruce_tops=tops,
    # in the sea of clouds, seen from the south-west only
    summit=summit(22.0, 26.0, 60, snow=.50), summit_low=summit(12.0, 15.0, 73, snow=.62), rock_needle=summit(8.0, 6.0, 91, snow=1.4, long=1.3, n=24, m=12),
)
DEEP = dict(viaduct_2=-7.0, viaduct_3=-6.0, arch_bridge=-2.2, rope_bridge=-6.0, rope_bridge_long=-6.0, crag=-4.0, crag_high=-8.0, crag_corner=-8.0, rock_step=-1.0, rock_step_corner=-1.0, waterfall=-4.0, fort_wall=-1.0, fort_wall_breast=-1.0, fort_wall_corner=-1.0, banner_wall=-1.8)      # lit over ground that lies so low


def make(name):
    build, off, low = PARTS[name], O, DEEP.get(name, 0.0); [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, POSTS, goods.JETS, goods.POOLS, goods.STREAMS)]; M = Kit(); build(M); living(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); V = V - off; at = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, at)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]; of = lambda *q: np.isin(own, [i for i, b in enumerate(kinds) if b in q])
    # its own solid faces, the bodies of its foliage and a meadow round it
    vown = np.searchsorted(at, np.arange(len(V)), side="right") - 1; kind = np.floor(UV[:, 0] / 64).astype(int); kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1; solid = ~of("shade", "shadefar", "flame", "smoke", "pool", "jet", *CARDS) & (kind[F[:, 0]] != KIND["glow"]); shell = np.isin(own, [i for i, k in enumerate(keys) if MOVES.get(k.split(".")[0][1:], {}).get("kind") == "lid"])
    VV, FF, op, alb = [V], [F[solid]], [np.where(of("cloth")[solid], .22, 0.0)], [np.clip((np.clip(T, 0, 1) ** 2.2 @ [.3, .55, .15]) * 1.35, 0, .80)]; o = len(V)
    for v, f, q in M.ghosts: VV.append(v - off); FF.append(f + o); op.append(np.full(len(f), q)); alb.append(np.full(len(v), .22)); o += len(v)
    g = np.concatenate([np.linspace(-60, -10, 5), np.linspace(-9, 9, 25), np.linspace(10, 60, 5)]); X, Z = np.meshgrid(g, g); n = len(g); a = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); VV.append(np.stack([X, 0 * X - .012 + low, Z], -1).reshape(-1, 3)); FF.append(np.concatenate([np.stack([a, a + n + 1, a + 1], 1), np.stack([a, a + n, a + n + 1], 1)]) + o); op.append(np.zeros(2 * len(a))); alb.append(np.full(n * n, .24)); o += n * n; pool_ = sum(map(len, FF))
    VV.append(np.array([[-1, -90, -1], [1, -90, -1], [1, -90, 1.0]])); FF.append(np.array([[0, 1, 2]]) + o); op.append(np.zeros(1)); alb.append(np.zeros(3)); VV, FF, op, alb = map(np.concatenate, (VV, FF, op, alb)); AN = np.concatenate([N, np.repeat(UP[None], len(VV) - len(V), 0)])
    fires = np.array([[*(np.asarray(f[0], float) - off), *f[1:4]] for f in FIRES] or [[0, -80, 0, 0, .1, .01]]); L = Light(VV, FF, op, pool_, fires); D = L.direct(VV, AN, 4, 4); em = np.zeros(len(VV)); em[:len(V)] = np.where(kind == KIND["glow"], MK, 0); rad = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2, D[:, 2]], 1); L.rad = f4(rad * alb[:, None]); G = L.gather(VV, AN, 16); L.rad = f4((rad + G) * alb[:, None]); G = L.gather(f4(V), f4(N), 72, 5); G[:, 2] += L.direct(V, N, 0, 6)[:, 1]; room = np.isin(vown, [i for i, k in enumerate(keys) if MOVES.get(k.split(".")[0][1:], {}).get("kind") == "room"])
    if room.any(): lay = np.concatenate([~shell[solid], np.ones(len(FF) - solid.sum(), bool)]); L2 = Light(VV, FF[lay], op[lay], int(lay[:pool_].sum()), fires); L2.rad = L.rad; G[room] = L2.gather(f4(V[room]), f4(N[room]), 72, 5); G[room, 2] += L2.direct(V[room], N[room], 0, 6)[:, 1]
    G = bake.turning(G, V + off, vown, keys, MOVES)
    G = (np.clip(G / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1"); TT = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1"); out = []; bodies = {}
    for i, k in enumerate(keys):
        mat, cast, _, _, _ = GROUPS[base(k)]; draw = mat != "shade"; u, inv = np.unique(F[own == i], return_inverse=True); f = i4(inv.reshape(-1)); id_ = "part_%s_%s" % (name, k.replace(".", "_").replace("@", "loose_")); loose = k.split(".")[0][1:] if k[:1] == "@" else ""; hang = MOVES[loose]["pivot"] - off if loose else 0
        with open(os.path.join(OUT, id_ + ".bin"), "wb") as h:
            h.write((np.round((V[u] - hang) * bake.QP) / bake.QP).astype("<f4").tobytes())
            if draw: h.write(bake.tidy(N[u]).astype("<f4").tobytes()); h.write((np.round(UV[u] * bake.QU) / bake.QU).astype("<f4").tobytes()); h.write(TT[u].tobytes()); h.write(G[u].tobytes())
            h.write(f.astype("<i4").tobytes())
        out.append(dict(name=id_, group=base(k), material=mat, cut=k.split(".")[0] if "." in k and not loose else "", loose=loose, verts=len(u), tris=len(f) // 3, draw=int(draw), cast=int(cast), spare=0, mirror=0))
    for k, v in BODIES.items(): t = np.concatenate([p[f].reshape(-1, 3) for p, f in v]) - off; t.astype("<f4").tofile(OUT + "/part_%s_body_%s.f32" % (name, k)); bodies[k] = len(t)
    r3 = lambda a: [round(float(v), 4) for v in a]; air = np.isin(vown, [i for i, b in enumerate(kinds) if b == "smoke"]); lo, hi = V[~air].min(0), V[~air].max(0)
    return name, dict(meshes=out, size=r3(hi - lo), lamps=[r3([*(np.asarray(p) - off), e, s]) + [q] for p, e, s, q in LAMPS], bodies=bodies, moves={k: bake.moving(dict(m, pivot=m["pivot"] - off)) for k, m in MOVES.items()})


if __name__ == "__main__":
    want = [n for n in PARTS if not sys.argv[2:] or n in sys.argv[2:]]; bake.lib(); got = {}
    old = json.load(open(OUT + "/parts.json")) if sys.argv[2:] and os.path.exists(OUT + "/parts.json") else {}
    with ProcessPoolExecutor(3) as pool:
        for name, p in pool.map(make, want): got[name] = p; print("%-14s %6d triangles  %s m  %d lamps  %s" % (name, sum(m["tris"] for m in p["meshes"] if m["draw"]), " x ".join("%.1f" % v for v in p["size"]), len(p["lamps"]), p["bodies"]), flush=True)
    json.dump({n: got.get(n) or old[n] for n in PARTS if n in got or n in old}, open(OUT + "/parts.json", "w"))
