"""部品箱: builds single pieces of the forest realm round their own origin (1 unit = 1 m, y = 0 is the ground), lights each of them on open
ground and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd hands them out.
Usage: python parts.py <out_dir> [names]        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import bake, land, elven
from bake import f4, i4, SCALE, base, CARDS, Light
from world import *
from world import BODIES, MOVES, FLAMES, SMOKES
from arch import *
from goods import *
from elven import *
from trees import *
from trees import HUES
import trees
trees.REACH = None                          # nobody knows where a map will put a tree: every crown may hide somebody
from kit import Kit, KIND, GROUPS, ICO, unit

OUT = sys.argv[1] if len(sys.argv) > 1 else "."; O = (0.0, 0.0, 0.0); BED = -.55


# --- pieces: y = 0 is the level a map puts them on ------------------------------------------------------------------------------------------------
def at(c, f):
    def go(M):
        with Put(M, c): f(M)
    return go
def lodge(M): wing(M, (-1.0, 0, 7.4), 6.3, 8.4, -9, 27, .02, -.4, 2.1, 1.5, 4, 12, "lodge.", (1,), ends="wr")
def tower(M): spire(M, (0, 0, 0), 1.3, .02, -.4, 3.6, 2.7, 9, "tower.", door_=True, wins=2)
def terrace(M): bankwall(M, south(-2, 0, 0), 0, 4, land.PAVED + .022, -1.05, 21); M.solid(-2, -1.0, -.44, 2, -.02, -.02)
def terrace_corner(M): bankwall(M, south(0, 0, 0), 0, 2, land.PAVED + .022, -1.05, 22); bankwall(M, west(0, 0, -2), 0, 2, land.PAVED + .022, -1.05, 23); M.solid(.02, -1.0, -2, 2, -.02, -.02)
def slabs(M): paving(M, -2, 2, -2, 2, land.PAVED, PAVE * 1.01, spread=.040); M.box("stone", (0, land.PAVED - .05, 0), (4, .02, 4), MORTAR * .80, bevel=0, g="flat", shadow=False)
def round_steps(M): round_flight(M)
def moss_rocks(M): boulders(M, [(-.42, 0, .05, .85), (.38, 0, -.22, .62), (.30, 0, .42, .40)], 6)
def shrubs(M): [shrub(M, (x, -.04, z), s, i, n=2) for i, (x, z, s) in enumerate(((-.45, .1, .85), (.45, -.22, .70), (.2, .48, .55)))]
def ferns(M):
    r = np.random.default_rng(5); [blades(M, (x, -.02, z), r.uniform(*s), n, n=1, g="leaf" if n == "fern" else "sprig", sway=.35) for n, k, s in (("fern", 11, (.38, .62)), ("grass", 7, (.24, .36)), ("flower", 6, (.24, .36))) for x, z in r.uniform(-.9, .9, (k, 2))]
def reed_bed(M): r = np.random.default_rng(6); reeds(M, [(x, -.18, z) for x, z in np.stack([r.uniform(-.95, .95, 16), r.uniform(-.45, .45, 16)], 1)], (.70, 1.15), 2); boulders(M, [(.55, -.12, .1, .42)], 4)
def lily_pads(M):
    r = np.random.default_rng(9); keep = []
    for q in r.uniform(-1.0, 1.0, (200, 2)):
        if len(keep) < 11 and all(((q - p) ** 2).sum() > .22 for p in keep): keep.append(q)
    lilies(M, keep, .005, 3, .45)
def ivy_wall(M): ivy(M, south(0, 0, 0), [(-.9, .1), (-.82, .8), (-.4, 1.35), (.3, 1.75), (1.0, 1.9)], 3); ivy(M, south(0, 0, 0), [(-.35, 1.3), (.1, 1.1), (.6, 1.2)], 4)
def root_fence(M): gnarl(M, [(-1.5, -.12, .1), (-1.0, .22, .0), (-.3, .34, .12), (.4, .16, -.02), (1.0, .28, .08), (1.6, -.14, -.05)], [.17, .19, .18, .15, .12, .05], 9, 3, moss=.75); gnarl(M, [(-1.1, -.12, -.2), (-.4, .14, .24), (.5, .34, .10), (1.3, -.12, .3)], [.10, .11, .10, .04], 7, 5, moss=.7); body_line(M, np.array([(-1.5, .0, .1), (-.3, .30, .12), (.4, .14, 0), (1.5, .0, 0)]), np.array([.16, .17, .14, .06])); root(M, (-.9, .05, 0), 2.6, .8, .10, 3, None, moss=.7); root(M, (.7, .05, 0), .4, .7, .09, 4, None, moss=.7)
def water_fall(M): fall(M, -1.2, 1.2, 0, 1.06, -.04, 8, 3); boulders(M, [(-1.45, 0, .1, .7), (1.42, 0, .15, .62), (-.6, 0, .62, .42), (.75, 0, .7, .36), (-1.3, .85, -.35, .55), (1.3, .85, -.3, .5)], 8)
def mist_veil(M):
    with Loose(M, "mist", O, (0, 1, 0), "mist", gear="lamp"):
        for i, (z, w, h) in enumerate(((-1.4, 3.4, 2.2), (-.5, 3.6, 2.1), (.4, 3.5, 1.9), (1.3, 3.4, 1.5))): p = np.array([.1 * (i % 2), h * .30, z]); q = np.array([p - RIGHT * w / 2 - UP * h / 2, p + RIGHT * w / 2 - UP * h / 2, p + RIGHT * w / 2 + UP * h / 2, p - RIGHT * w / 2 + UP * h / 2]); M.add("bark", q, np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, w / 8, h / 8], 1.0, "mist", raw=True)
def ice_sheet(M):
    s = .25; v = np.arange(-2.25, 2.26, s); X, Z = np.meshgrid(v, v); d = 2.12 - (np.abs(X) ** 6 + np.abs(Z) ** 6) ** (1 / 6) + (fbm(flat(X, Z, 1.1), 2, 91) - .5) * .3; c = len(v); a = np.arange((c - 1) * c).reshape(c - 1, c)[:, :-1].ravel()
    with Loose(M, "ice", O, (0, 1, 0), "ice", gear="ice"): M.add("soil", np.stack([X, 0 * X + .012, Z], -1).reshape(-1, 3), np.repeat(UP[None], X.size, 0), np.stack([X, Z], -1).reshape(-1, 2), np.concatenate([np.stack([a, a + 1, a + c + 1], 1), np.stack([a, a + c + 1, a + c], 1)]), WHITE, np.clip(d.ravel() * .5 + .5, 0, 1), "ice", raw=True)
def look_out(M): lookout(M, -1.5, -1.0, 3.0, 2.0, 1.0, 0.0, "", (2.0 - 1.5, 3.0 - 1.5)); wood_steps(M, .54, 1.46, 1, 2, 0, 1.05, 5); banner(M, south(-1.5, 1.05, 1.02), 1.0, -.06, .5, .86, d=.05)
def look_out_tree(M): look_out(M); ancient(M, (-.05, -.05, -1.7), 10.0, 5, .86, roots=8, first=.52, tiers=((.66, 6), (.82, 5), (.96, 2)), spread=.62, skip=lambda x, z: z > .4)
def post_lantern(M): t = np.linspace(0, 1, 9); P = np.stack([-.15 + .30 * t ** 4, -.6 + 2.15 * np.sin(t * 1.62), 0 * t], 1); M.tube("wood", P, np.interp(t, [0, 1], [.050, .022]), tone(OAK, .05), 7); return glass_lantern(M, P[-1], .26, None, 1, .06)
def lit(f, e, reach, size): return lambda M: lamps(np.atleast_2d(np.asarray(f(M), float)), e, reach, size)
def bridge_(M): root_bridge(M, -1.5, 1.5, 0, 0.0, 1.0, "lamp", ("root_w", "root_e"))
def crystal_group(M): crystals(M, O, 1.0, 1); lamp((0, .4, 0), .5, 2.6, .10)
def way_rail(M): rail(M, [(-2, 0, 0), (0, 0, 0), (2, 0, 0)], h=.46, seed=3, posts=.95)
def stele_group(M): stele(M, (0, 0, -.1), 2.3, .66, .26, 0, 3); stele(M, (-.95, 0, .15), 1.5, .54, .24, 14, 5); stele(M, (.92, -.05, .22), 1.05, .5, .24, -20, 7)


# name -> builder. A new piece is one more line here.
PARTS = dict(
    crescent_hall=at((-19.5, -1.0, -5.5), hall), elven_lodge=lodge, moon_tower=tower, covered_walk=lambda M: gallery(M), old_gate=lambda M: gate(M, 2.0, 3.0, 2), bow_bridge=lambda M: bow_bridge(M),
    moon_ring=at((-12, 0, -2.45), lambda M: moonring(M, 0.0)), stele=lambda M: stele(M, O, 2.4), stele_group=stele_group, moon_dais=lambda M: dais(M), moon_spring=lambda M: basin(M), stone_bench=lambda M: bench(M, O),
    terrace_wall=terrace, terrace_corner=terrace_corner, stairs_2=lambda M: flight(M, -1, 1, 0, 1, 0, 1, 1), stairs_4=lambda M: flight(M, -2, 2, 0, 1, 0, 1, 3), round_steps=round_steps, paving_4x4=slabs, moss_rocks=moss_rocks,
    ancient_grand=lambda M: ancient(M, (0, -.05, 0), 16.0, 3, 1.35, roots=13, spread=1.05, first=.50, gold=.55, strands=7), ancient_tree=lambda M: ancient(M, (0, -.05, 0), 12.0, 11, 1.0, roots=9, first=.42, strands=4, tiers=((.60, 5), (.80, 4), (.95, 2))), ancient_leaning=lambda M: ancient(M, (0, -.05, 0), 10.5, 15, .95, roots=8, first=.42, strands=4, tiers=((.60, 5), (.80, 4), (.95, 2)), tint=HUES[1]), ancient_far=lambda M: ancient(M, (0, -.2, 0), 12.5, 61, .95, near=False, tiers=((.58, 5), (.80, 4))),
    maple=lambda M: maple(M, (0, -.05, 0), 4.7, 21, lean=(.05, 0)), maple_low=lambda M: maple(M, (0, -.05, 0), 3.4, 24, lean=(-.05, .03), wide=1.15, tint=HUES[5]), moon_tree=lambda M: moontree(M, (0, -.05, 0), 5.0, 31), moon_trees=lambda M: moontree(M, (0, -.05, 0), 4.2, 34, stems=3),
    root_arch=lambda M: root_arch(M), root_arch_low=lambda M: root_arch(M, 3.0, 2.3, 5, "arch.", thick=.72), root_fence=root_fence, fallen_log=lambda M: log(M, (-1.2, .06, .3), (1.2, .22, -.3), .28, 3), stump=lambda M: stump(M, O, .85, 2), mushrooms=lambda M: mushrooms(M, O, .17, 1, .5),
    shrubs=shrubs, ferns=ferns, ivy=ivy_wall, reeds=reed_bed, lilies=lily_pads, waterfall=water_fall, ice_sheet=ice_sheet, mist_veil=mist_veil,
    boardwalk_4x2=lambda M: pier(M, -2, 2, -1, 1, 0, foot=-1.2, seed=1), boardwalk_2x4=lambda M: pier(M, -1, 1, -2, 2, 0, foot=-1.2, seed=2, along="z"), boardwalk_4x1=lambda M: pier(M, -2, 2, -.5, .5, 0, foot=-1.2, seed=3), way_rail=way_rail, wood_steps=lambda M: wood_steps(M, -.48, .48, 0, 1, 0, 1.0, 5),
    lookout=look_out, lookout_tree=look_out_tree, palisade=lambda M: palisade(M), bow_rack=lambda M: bow_rack(M), leaf_boat=lambda M: canoe(M, O, 0, 2.1, .60, 1), banner_pole=lambda M: pole_banner(M, O, 2.8, .52, 1.5, seed=1), banner_wall=lambda M: banner(M, south(0, 0, 0), 0, 0, .56, 1.6, d=.10),
    crystal_lamp=lit(lambda M: crystal_lamp(M, O, 2.05), 1.2, 4.6, .07), crystal_lamp_double=lit(lambda M: crystal_lamp(M, O, 2.2, two=True), 1.2, 4.8, .07), lantern_post=lit(post_lantern, 1.15, 4.4, .07), crystals=crystal_group, ice_mark=lambda M: ice_mark(M, O, 0, .92, 1), fog_lamp=lambda M: fog_lamp(M), root_bridge=bridge_,
)
WET = {"reeds", "lilies", "ice_sheet", "boardwalk_4x2", "boardwalk_2x4", "boardwalk_4x1", "leaf_boat", "bow_bridge", "lantern_post"}      # lit over the marsh, not over a meadow


def make(name):
    build, off, low = PARTS[name], O, BED if name in WET else 0.0; [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, elven.JETS, elven.POOLS, elven.STREAMS)]; M = Kit(); build(M); living(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); V = V - off; at = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, at)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]; of = lambda *q: np.isin(own, [i for i, b in enumerate(kinds) if b in q])
    # its own solid faces, the cushions of its foliage and a meadow round it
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
