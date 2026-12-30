"""部品箱: builds single pieces of the town round their own origin (1 unit = 1 m, y = 0 is the ground), lights each of them on open
ground and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd hands them out.
Usage: python parts.py <out_dir> [names]        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import bake, land
from bake import f4, i4, SCALE, base, CARDS, Light
from world import *
from world import BODIES, MOVES
from arch import *
from goods import *
from goods import FLAMES, SMOKES
from trees import *
from kit import Kit, KIND, GROUPS, ICO, unit

OUT = sys.argv[1] if len(sys.argv) > 1 else "."; O = (0.0, 0.0, 0.0)


def step_wall(M):
    f = south(-2, 0, 0); wall(M, f, 0, 4, -.10, .92, course=.235, brick=.42, seed=3, spread=.16, bulge=.04); coping(M, f, 0, 4, 1.025, 3); M.solid(-2, 0, -.40, 2, 1.0, -.02)
def quay(M):
    f = south(-2, 0, 0); wall(M, f, 0, 4, -1.45, -.10, course=.27, brick=.52, seed=12, spread=.13, bulge=.03, base=STONE * [.96, .97, .95]); ledge(M, f, 0, 4, -.10, .05, .12, PALE, .7, back=.36, seed=3, shadow=False); M.solid(-2, -1.45, -.40, 2, 0, -.02); [M.lathe("iron", f(np.array(q), np.array(-.52), np.array(.05)), [(-.02, .085), (.02, .085)], IRON, 10, rot=rx(90), cap=(False, False), shadow=False) for q in (1.0, 3.0)]
def flight(M):
    stairs(M, -1, 1, 0, 1, 0, 1, seed=1)
    for x in (-1.11, 1.11): M.box("trim", (x, .53, .52), (.22, 1.10, 1.02), tone(PALE, .04), bevel=.022, jit=.005); M.box("trim", (x, .60, 1.05), (.30, 1.24, .28), tone(PALE, .04), bevel=.03); M.lathe("trim", (x, 1.22, 1.05), [(0, .10), (.04, .15), (.14, .165), (.24, .13), (.30, .04)], tone(PALE, .04), 11)
def slabs(M): paving(M, -2, 2, -2, 2, .02); M.box("stone", (0, -.035, 0), (4, .02, 4), MORTAR * .72, bevel=0, g="flat", shadow=False)
def cobbles(M):
    """石畳の街道: rounded stones in earth, two ruts, a kerb on either side; laid end to end along x."""
    r = np.random.default_rng(4); M.box("soil", (0, -.045, 0), (4, .02, 3.7), rgb("#7d6746"), bevel=0, g="flat", shadow=False); v, f = ICO[0]
    for i in range(23):
        for k in range(20): x, z = -1.93 + i * .1755 + .088 * (k % 2) + r.normal(0, .012), -1.67 + k * .176 + r.normal(0, .012); s = r.uniform(.180, .212, 3) * [1.05, .5, .95]; on = v[:, 1] > -.3; used = np.nonzero(on)[0]; m = np.full(len(v), -1); m[used] = np.arange(len(used)); F = m[f]; F = F[(F >= 0).all(1)]; q = v[used] * s / 2 * (1 + .05 * r.normal(size=(len(used), 1))); q[:, 1] = np.minimum(q[:, 1], .030); y = -.012 - .016 * (np.exp(-((abs(z) - .42) / .12) ** 2)); M.add("pave", q + [np.clip(x, -1.93, 1.93), y, z], unit(v[used] + [0, .8, 0]), q[:, [0, 2]], F, tone(rgb("#bfb5a0"), .13, .02), 0.0, "flat", shadow=False)
    for z in (-1.92, 1.92): e = np.linspace(-2, 2, 8); [M.box("trim", ((a + b) / 2, -.005, z), (b - a - .012, .15, .17), tone(PALE, .07), bevel=.024, jit=.006, g="flat", chip=.25) for a, b in zip(e[:-1], e[1:])]
def flat_deck(y): return lambda x: 0 * np.asarray(x, float) + y
def ramp(up): return lambda x: 1.02 + (land.ST(x, -2.6, .2) if up else 1 - land.ST(x, -.2, 2.6))
def span(M): bridge(M, -2, 2, 1.0 + .17, -1.0 - .17, [(0, dict(w=1.36, spring=.04, apex=1.40))], flat_deck(2.02), foot=-.6, piers=((-2.0, .30), (2.0, .30)), pave=(-1.0, 1.0), gate=False)
def ramp_west(M): bridge(M, -3, 2, 1.17, -1.17, [(-.75, dict(w=.92, spring=-.20, apex=.72))], ramp(True), foot=-.6, piers=((.6, .34),), pave=(-1.0, 1.0), gate=False)
def ramp_east(M): bridge(M, -2, 3, 1.17, -1.17, [(.75, dict(w=.92, spring=-.20, apex=.72))], ramp(False), foot=-.6, piers=((-.6, .34),), pave=(-1.0, 1.0), gate=False)
def tuft_patch(M): r = np.random.default_rng(5); [blades(M, (x, -.02, z), r.uniform(.24, .46), n, WHITE_ * [1.03, 1.02, .92], n=2) for n, k in (("grass", 9), ("tall", 3), ("flower", 6)) for x, z in r.uniform(-.8, .8, (k, 2))]
def reeds(M): r = np.random.default_rng(6); [blades(M, (x, -.05, z), r.uniform(.50, .74), "reed", WHITE_, n=2, aspect=2.0) for x, z in r.normal(0, .42, (8, 2)) * [1.3, .7]]
def rocks(M): [M.rock((x, s * .16, z), (s * 1.3, s * .95, s * 1.05), tone((STONE * .92, DARKSTONE)[i % 2], .06), sub=3, cuts=8) for i, (x, z, s) in enumerate(((0, 0, .85), (.70, .22, .48), (-.60, .30, .38)))]
def crossing(M): [M.rock((x, -.02, z), (.56, .26, .48), tone(DARKSTONE * 1.05, .08), sub=2, top=.06, cuts=5) for x, z in ((-1.6, .1), (-.85, -.12), (-.1, .08), (.62, -.10), (1.4, .06))]
def crop_patch(name, h, n, low=.9):
    def f(M): r = np.random.default_rng(8); x, z = r.uniform(-1, 1, n), r.uniform(-1, 1, n); z = np.round(z / .25) * .25 * .7 + z * .3; o = np.argsort(np.stack([x, 0 * x, z], 1) @ BACK); [M.cards(np.array([[x[i], h * .5 * s - .01, z[i]]]), unit(UP + BACK * .3)[None], (RIGHT * np.cos(a) + BACK * np.sin(a))[None], UP[None], [[1.12, h * s]], cell(name, [int(r.integers(0, 5))]), WHITE_ * r.uniform(.9, 1.12), .5, "leaf") for i in o for s, a in [(r.uniform(low, 1.08), np.radians(r.uniform(-32, 32)))]]
    return f
def hedge_row(M): hedge(M, (-1.5, 0, 0), (1.5, 0, 0), .85, .55, 3)
def barn(M, L=4.6, D=3.4):
    """納屋: boards on a frame of oak over a stone sill, a great door, hay behind the hatch in the gable."""
    M.tag = "barn."; s, w = south(-L / 2, 0, D / 2), west(-L / 2, 0, -D / 2); h = 2.05; pt = .95; hd = Slot(L / 2 - .95, L / 2 + .95, -.2, 1.78); [wall(M, f, 0, l, -.1, .42, course=.2, brick=.36, holes=hh, seed=3, spread=.18, bulge=.04) for f, l, hh in ((s, L, [hd]), (w, D, []))]; boards(M, s, 0, L, .42, h, .19, [hd], OLDWOOD * .95, seed=4); boards(M, w, 0, D, .42, h, .19, [Slot(D / 2 - .3, D / 2 + .3, 1.0, 1.5)], OLDWOOD * .92, seed=5); [stick(M, f, p, q, .14, .05) for f, l in ((s, L), (w, D)) for p, q in (((0, .46), (l, .46)), ((0, h - .06), (l, h - .06)), ((.07, .4), (.07, h)), ((l - .07, .4), (l - .07, h)))]
    for q, d in ((-1, .47), (1, .47)): M.box("board", s(np.array(L / 2 + q * .475), np.array(.88), np.array(.02)), (.92, 1.76, .06), tone(GREEN * 1.02, .03), s.m, bevel=.01, shadow=False); [stick(M, s, (L / 2 + q * .475 - .42, a), (L / 2 + q * .475 + .42, b), .10, .085, tint=OAK) for a, b in ((.14, .14), (1.60, 1.60), (.20, 1.54) if q < 0 else (1.54, .20))]
    stick(M, s, (L / 2 - 1.05, 1.86), (L / 2 + 1.05, 1.86), .16, .07); pane(M, w, D / 2, 1.0, .5, .5, glow=.6); k = .42; hf = D / 2 + k; ry_ = h + .12 + D / 2 * pt; a, b = (-L / 2 - .34, ry_, 0), (L / 2 + .34, ry_, 0); roof(M, a, b, hf, hf * pt, seed=6, sides=(False, True), sag=.09); roof_body(M, a, b, hf, hf * pt); boards(M, w, 0, D, h, 0, .19, [], OLDWOOD * .86, seed=7, top=lambda q: h + .11 + (D / 2 - np.abs(np.asarray(q) - D / 2)) * pt - .04); M.box("straw", w(np.array(D / 2), np.array(h + .52), np.array(.03)), (.62, .52, .05), HAY, w.m, bevel=.02, shadow=False); M.beam("wood", w(np.array(D / 2), np.array(h + 1.18), np.array(-.2)), w(np.array(D / 2), np.array(h + 1.18), np.array(.62)), .11, .13, tone(OAK, .05)); M.solid(-L / 2, 0, -D / 2, L / 2, h, D / 2 - .02); M.cast([(-L / 2, h, -D / 2), (-L / 2, h, D / 2), (-L / 2, ry_, 0)], [[0, 1, 2]]); lamp(sconce(M, s, L / 2 + 1.35, 1.35), 1.1, 4.2, .07); M.tag = ""
def lone_wheel(M):
    for z in (-.62, .62): M.beam("wood", (-.55, -.9, z), (0, 1.36, z), .13, .13, tone(OAK, .05), up=(0, 0, 1)); M.beam("wood", (.55, -.9, z), (0, 1.36, z), .13, .13, tone(OAK, .05), up=(0, 0, 1))
    with Loose(M, "wheel", (0, 1.33, 0), (0, 0, 1), "spin", speed=.55, water=True): water_wheel(M, (0, 1.33, 0), 1.33, .58)
def hung_banner(M): banner(M, south(0, 0, 0), 0, 0, .62, 1.8, d=.10)
def lit(f, e, reach, size): return lambda M: lamps(f(M), e, reach, size)


# name -> builder, (what is moved to the origin)
PARTS = dict(
    house_timber=(lambda M: house(M, -2.0, -1.7, 2.0, 1.7, 0, 2, seed=5, g="world", ridge_="x", base="timber", shut=GREEN, tag="house."),), house_gable=(lambda M: house(M, -1.7, -1.8, 1.7, 1.8, 0, 2, seed=4, g="world", ridge_="z", base="stone", shut=rgb("#7e4b38"), tag="house."),), house_tall=(lambda M: house(M, -1.7, -1.8, 1.7, 1.8, 0, 3, seed=9, g="world", ridge_="z", base="lime", shut=None, lime=PLASTER * [1, .96, .86], tag="house."),), barn=(barn,),
    bell_tower=(lambda M: tower(M, 0, 0, 0),), bell_gate=(lambda M: bell_gate(M, 0, 0, 0, pier=False),), stone_gate=(lambda M: stone_gate(M, -.5, -.5, 0),), strongroom=(lambda M: (strongroom(M, -2, -2, 2, 2, 0, door_x=0),),),
    bridge_span=(span,), bridge_ramp_west=(ramp_west,), bridge_ramp_east=(ramp_east,), low_wall=(lambda M: low_wall(M, (-2, 0), (2, 0), seed=3),), step_wall=(step_wall,), quay_wall=(quay,), stairs=(flight,), paving_4x4=(slabs,), cobble_road_4x4=(cobbles,),
    linden_great=(lambda M: linden(M, O, 6.4, 2, 1.05),), linden=(lambda M: linden(M, O, 4.8, 7),), linden_young=(lambda M: linden(M, O, 3.0, 5, 1.05),), poplar=(lambda M: poplar(M, O, 7.5, 3),), hedge=(hedge_row,), flower_shrub=(lambda M: shrub(M, O, .8, 1),), meadow_tuft=(tuft_patch,), wheat_2x2=(crop_patch("wheat", 1.0, 46),), stubble_2x2=(crop_patch("stubble", .9, 34),),
    reeds=(reeds,), river_rocks=(rocks,), stepping_stones=(crossing,), watermill=(lambda M: mill(M, -1.5, -1.5, 1.5, 1.5, 0),), waterwheel=(lone_wheel,), windmill=(lambda M: windmill(M, 0, 0, 0, 1.0, near=True),), jetty=(lambda M: jetty(M, -.5, .5, -1.3, 1.3, .30, -1.0, 3),), rowboat=(lambda M: rowboat(M, O, 0, 1),), well=(lambda M: well(M, O, 1),),
    street_lamp=(lit(lambda M: street_lamp(M, O, 2.1), 1.55, 5.0, .075),), street_lamp_double=(lit(lambda M: street_lamp(M, O, 2.3, two=True), 1.55, 5.0, .075),), wall_lantern=(lit(lambda M: [sconce(M, south(0, 0, 0), 0, 1.35)], 1.4, 4.6, .07),), fire_basket=(lit(lambda M: fire_basket(M, O, 1.05, 1.0, 1), 3.2, 6.0, .20),),
    wattle_fence=(lambda M: wattle(M, (-1.5, 0, 0), (1.5, 0, 0), 2, .62),), rail_fence=(lambda M: rail_fence(M, (-2, 0, 0), (2, 0, 0), 2, .72),), field_gate=(lambda M: field_gate(M, O),), hay_wagon=(lambda M: hay_wagon(M, O, 0, 2),), haystack=(lambda M: haystack(M, O, 1.0, 1),), banner_pole=(lambda M: pole_banner(M, O, 2.9, .58, 1.7),), banner_wall=(hung_banner,), bench=(lambda M: bench(M, O),),
    chest=(lambda M: chest(M, O),), chest_locked=(lambda M: chest(M, O, rich=True),), locked_door=(lambda M: iron_door(M),), visit_sign=(lit(lambda M: visit_sign(M, south(0, 0, 0), 0, 1.66), .75, 3.2, .055),),
)


def make(name):
    build, off = (PARTS[name] + (O,))[:2]; [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES)]; M = Kit(); build(M); living(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); V = V - off; at = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, at)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]; of = lambda *q: np.isin(own, [i for i, b in enumerate(kinds) if b in q])
    # its own solid faces, the cushions of its foliage and a meadow round it
    vown = np.searchsorted(at, np.arange(len(V)), side="right") - 1; kind = np.floor(UV[:, 0] / 64).astype(int); kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1; solid = ~of("shade", "shadefar", "flame", "smoke", *CARDS) & (kind[F[:, 0]] != KIND["glow"]); shell = np.isin(own, [i for i, k in enumerate(keys) if MOVES.get(k.split(".")[0][1:], {}).get("kind") == "lid"])
    VV, FF, op, alb = [V], [F[solid]], [np.where(of("cloth")[solid], .22, 0.0)], [np.clip((np.clip(T, 0, 1) ** 2.2 @ [.3, .55, .15]) * 1.35, 0, .80)]; o = len(V)
    for v, f, q in M.ghosts: VV.append(v - off); FF.append(f + o); op.append(np.full(len(f), q)); alb.append(np.full(len(v), .22)); o += len(v)
    g = np.concatenate([np.linspace(-60, -10, 5), np.linspace(-9, 9, 25), np.linspace(10, 60, 5)]); X, Z = np.meshgrid(g, g); n = len(g); a = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); VV.append(np.stack([X, 0 * X - .012, Z], -1).reshape(-1, 3)); FF.append(np.concatenate([np.stack([a, a + n + 1, a + 1], 1), np.stack([a, a + n, a + n + 1], 1)]) + o); op.append(np.zeros(2 * len(a))); alb.append(np.full(n * n, .24)); o += n * n; pool_ = sum(map(len, FF))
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
