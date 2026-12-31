"""部品箱: builds single pieces of the port round their own origin (1 unit = 1 m, y = 0 is the ground), lights each of them on open
ground and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd hands them out.
Usage: python parts.py <out_dir> [names]        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import bake, land, port
from bake import f4, i4, SCALE, base, CARDS, Light
from world import *
from world import BODIES, MOVES
from arch import *
from goods import *
from goods import FLAMES, SMOKES
from port import *
from trees import *
from kit import Kit, KIND, GROUPS, ICO, unit

OUT = sys.argv[1] if len(sys.argv) > 1 else "."; O = (0.0, 0.0, 0.0); BED = -1.9


# --- pieces of the quay, of the sea and of the market: y = 0 is the level a map puts them on ------------------------------------------------------
def merchant_house(M):
    """商家: three by two tiles, a shop below, the balcony of the merchant above."""
    villa(M, -1.5, -1.0, 1.5, 1.0, 0, 2, 7, tag="house.", h0=2.0, h1=1.56, shut=JADE, door_=("s", .86), balcony=True, quoins=True, boxes=True); M.tag = "house."; awning_wall(M, south(-1.5, 0, 1.0), 2.18, 1.1, 1.62, "blue", 3, .7); M.tag = ""
def townhouse_row(M):
    """町家の列: three houses wall to wall, six metres and a half long, each a little higher or lower than its neighbour."""
    for i, (a, b, f, s, lime, k) in enumerate(((-3.3, -1.0, 2, SKYBLUE, 1.0, "s"), (-1.0, 1.1, 3, rgb("#8a5a3c"), .985, "s"), (1.1, 3.3, 2, JADE, 1.0, "s"))): villa(M, a, -1.4, b, 1.4, 0, f, 11 + i, tag="row%d." % i, roof_="hip" if i != 1 else "x", h0=1.95 + .10 * (i % 2), h1=1.54, lime=PLASTER * [1, lime, lime * .985], shut=s, door_=("s", .72 if i != 1 else 1.35), arched=i == 1, balcony=i == 2, chim=i != 1, sides="sw", seen=dict(w=(0, 2.8)), boxes=i != 1)
def townhouse_far(M):
    """遠景の家並み: four houses, ten metres, few triangles: for the slope behind a map."""
    for i, (a, b, f, s) in enumerate(((-5.0, -2.4, 2, SKYBLUE), (-2.4, .2, 3, rgb("#8a5a3c")), (.2, 2.6, 2, JADE), (2.6, 5.0, 3, JADE * 1.1))): villa(M, a, -1.5, b, 1.5, 0, f, 21 + i, "town", "hip" if i in (0, 3) else "x", h0=1.95 + .10 * (i % 2), h1=1.54, lime=PLASTER * [1, 1 - .012 * i, 1 - .03 * i], shut=s, door_=("s", 1.0 + .3 * (i % 2)), sides="sw" if i in (0, 1, 3) else "s", arched=i == 2, chim=i % 2 == 0, foot=-1.0, quoins=False)
def quay(M): quay_wall(M, south(-2, 0, 0), 0, 4, 0, foot=-2.6, seed=12); slab_top(M, -2, 2, -.40, .06, .015, 0, 9, .17); M.solid(-2, -2.6, -.44, 2, -.02, -.02)
def quay_corner(M): quay_wall(M, south(0, 0, 0), 0, 2, 0, foot=-2.6, seed=13, rings=False, fenders=False); quay_wall(M, west(0, 0, -2), 0, 2, 0, foot=-2.6, seed=14, rings=False, fenders=False); quoin(M, 0, 0, -1, 1, -2.6, -.18, h=.29, long=.46, short=.28); slab_top(M, -.06, 2, -.40, .06, .015, 0, 10, .17); slab_top(M, -.06, .40, -2, -.40, .015, 0, 11, .17); M.solid(.02, -2.6, -2, 2, -.02, -.02)
def quay_steps(M): stairs(M, -1, 1, 0, 1, -.98, 0, 5, seed=3); [M.box("trim", (x, -.58, .5), (.22, 1.16, 1.04), tone(PALE, .04), bevel=.022, jit=.005) for x in (-1.11, 1.11)]; [M.box("stone", (x, -1.75, .5), (.30, 1.7, 1.0), tone(STONE, .05), bevel=.03) for x in (-1.0, 0, 1.0)]; M.solid(-1.2, -2.6, 0, 1.2, -1.0, 1.0)
def step_wall(M): terrace(M, south(-2, 0, 0), 0, 4, 0, 1, 3, 1)
def slabs(M): paving(M, -2, 2, -2, 2, land.PAVED, PAVE * 1.01, spread=.045); M.box("stone", (0, land.PAVED - .05, 0), (4, .02, 4), MORTAR * .86, bevel=0, g="flat", shadow=False)
def pier_run(M): pier(M, -2, 2, -.5, .5, 0, foot=-2.4, seed=2)
def pier_head(M): pier(M, -1, 1, -1.5, 1.5, 0, foot=-2.4, seed=1, along="z"); [mooring(M, x, 1.62, -2.4, .62, seed=i) for i, x in enumerate((-.82, .82))]; bollard(M, (.72, 0, -1.2), .36, kind="wood", seed=2)
def trading_ship(M): ship(M, x0=-5.45, z=0.0, deck_=1.03, water=-.30, gaps=((1.08, 1.92, -1), (-2.92, -2.08, 1)))
def leaf_bridge(M): drawbridge(M, top=.02)
def bank_pier(M): abutment(M, top=0.0, foot=-2.6)
def winch_(M): return winch(M)
def boarding_plank(M): plank(M, y=.05)
def tubs(M): [amphora(M, (x, 0, z), s, i) for i, (x, z, s) in enumerate(((0, 0, .56), (.34, .10, .50), (.10, .34, .52), (-.30, .16, .46)))]; amphora(M, (-.20, 0, .44), .40, 6)
def white_reef(M): white_rocks(M, 2)
def bloom_wall(M): bloom(M, south(0, 0, 0), [(-.9, .1), (-.82, .8), (-.4, 1.35), (.3, 1.75), (1.0, 1.9)], 3); bloom(M, south(0, 0, 0), [(-.35, 1.3), (.1, 1.1), (.6, 1.2)], 4)
def scrub(M):
    r = np.random.default_rng(5); [shrub(M, (x, -.04, z), s, i, n=8, col=WHITE_ * [1.0, 1.02, .96]) for i, (x, z, s) in enumerate(((-.5, .1, .46), (.45, -.25, .38), (.2, .5, .34)))]; [blades(M, (x, -.02, z), r.uniform(.22, .38), n, WHITE_ * [1.10, 1.02, .86], n=2) for n, k in (("grass", 7), ("tall", 5), ("flower", 5)) for x, z in r.uniform(-.9, .9, (k, 2))]
def hung_banner(M): banner(M, south(0, 0, 0), 0, 0, .56, 1.6, d=.10)
def wall_cloth(M): awning_wall(M, south(0, 0, 0), 0, 1.7, 1.66, "rose", 2)
def market(dye, ware, k): return lambda M: stall(M, 1.9, .95, dye, ware, k)
def lit(f, e, reach, size): return lambda M: lamps(f(M), e, reach, size)


# name -> builder. A new piece is one more line here.
PARTS = dict(
    merchant_hall_l=lambda M: hall(M, -2, -2, 0), merchant_house=merchant_house, townhouse_row=townhouse_row, townhouse_far=townhouse_far, warehouse_3x3=lambda M: warehouse(M, -1.5, -1.5, 0), arcade_4=lambda M: arcade(M, 4.0, 4, 1.0, 3), cottage=lambda M: cottage(M, -1.4, -1.35, 1.4, 1.35, 0), lighthouse=lambda M: lighthouse(M, O), bell_tower=lambda M: campanile(M, 0, 0, "world", 0.0),
    quay_wall=quay, quay_corner=quay_corner, quay_steps=quay_steps, step_wall=step_wall, stairs=lambda M: flight(M, -1, 1, 0, 1, 0, 1, 1), paving_4x4=slabs,
    pier_4x1=pier_run, pier_2x3=pier_head, mooring_post=lambda M: mooring(M, 0, 0, -2.4), bollard=lambda M: bollard(M, O), gangway=lambda M: gangway(M), white_rocks=white_reef,
    trading_ship=trading_ship, sail_boat=lambda M: lateen(M, tag="boat."), rowboat=lambda M: rowboat(M, O, 0, 1, tint=JADE), boat_on_stocks=lambda M: on_stocks(M), buoy=lambda M: buoy(M, O),
    drawbridge=leaf_bridge, bridge_pier=bank_pier, bridge_winch=lit(winch_, 1.0, 4.2, .05), boarding_plank=boarding_plank, plank_post=lit(lambda M: cleat_post(M), .9, 3.8, .045), harbour_crane=lambda M: crane(M, O),
    cargo_covered=lambda M: cargo(M, 2, 1.84, 1.84), cargo_open=lambda M: cargo(M, 5, 1.7, 1.5, False), net_rack=lambda M: net_rack(M, 2.0, 1.15, 1), big_anchor=lambda M: big_anchor(M, O, 1.35, 20), rope_coil=lambda M: coil(M, O, .24, 5), amphorae=tubs,
    salt_pan_4x4=lambda M: salt_pan(M, 4.0, 1), salt_pile=lambda M: salt_pile(M), salt_mill=lambda M: salt_mill(M),
    stall_fruit=market("rose", "fruit", 0), stall_fish=market("blue", "fish", 1), stall_jars=market("ochre", "jars", 6), stall_cloth=market("blue", "cloth", 5), wall_awning=wall_cloth, fountain=lambda M: fountain(M, O), bench=lambda M: bench(M, O), flower_bed=lambda M: flower_bed(M, 1.86, .86, 1), lemon_pot=lambda M: pot(M, O, .46, "lemon", 0),
    cypress=lambda M: cypress(M, O, 5.6, 1), cypress_young=lambda M: cypress(M, O, 3.6, 4), olive=lambda M: olive(M, O, 2.7, 0), olive_old=lambda M: olive(M, O, 3.8, 3), bougainvillea=bloom_wall, pergola=lambda M: pergola(M), scrub=scrub,
    street_lamp=lit(lambda M: street_lamp(M, O, 2.15), 1.55, 5.0, .075), street_lamp_double=lit(lambda M: street_lamp(M, O, 2.3, two=True), 1.55, 5.0, .075), wall_lantern=lit(lambda M: [sconce(M, south(0, 0, 0), 0, 1.35)], 1.4, 4.6, .07), fire_basket=lit(lambda M: fire_basket(M, O, 1.05, 1.0, 1), 3.2, 6.0, .20), banner_pole=lambda M: pole_banner(M, O, 3.0, .58, 1.7, seed=1), banner_wall=hung_banner,
)
WET = {"quay_wall", "quay_corner", "quay_steps", "pier_4x1", "pier_2x3", "mooring_post", "gangway", "trading_ship", "sail_boat", "rowboat", "buoy", "drawbridge", "bridge_pier", "white_rocks"}      # lit over water, not over a meadow


def make(name):
    build, off, low = PARTS[name], O, BED if name in WET else 0.0; [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, port.JETS, port.POOLS)]; M = Kit(); build(M); living(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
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
            h.write((V[u] - hang).astype("<f4").tobytes())
            if draw: h.write(N[u].astype("<f4").tobytes()); h.write(UV[u].astype("<f4").tobytes()); h.write(TT[u].tobytes()); h.write(G[u].tobytes())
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
