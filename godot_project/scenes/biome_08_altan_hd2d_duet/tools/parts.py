"""部品箱: builds single pieces of the steppe round their own origin (1 unit = 1 m, y = 0 is the ground they stand on; banks and faces of rock hang down from
y = 0), lights each of them on open ground and writes them for tools/pack.gd, which makes res/parts.res. stage/kit.gd hands them out. What covers a whole
map (land, river, tall grass, wildfire, herds) is not in here: stage/kit.gd builds it over any ground.
Usage: python parts.py <out_dir> [names]        (after bake.py; add a line to PARTS for a new piece)"""
import sys, os, json
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import bake, land, goods
from bake import f4, i4, SCALE, base, CARDS, Light
from world import *
from world import BODIES, MOVES, FLAMES, SMOKES
from goods import *
from steppe import *
from trees import *
import trees
trees.REACH = None                          # nobody knows where a map will put a tree: every crown may hide somebody
from kit import Kit, KIND, GROUPS, ICO, unit

OUT = sys.argv[1] if len(sys.argv) > 1 else "."; O = (0.0, 0.0, 0.0)


# the turf over a bank has the plain colour of Kit.land(), because a piece may stand anywhere
def sod(M, V, N, F): t = fbm(V * .9, 3, 32)[:, None]; M.add("soil", V, N, V[:, [0, 2]] * 0, F, land.TURF * (.86 + .34 * t), 0.0, "field", raw=True, shadow=False)


LEAF = np.array([1.16, 1.06, .80])            # crowns of trees that stand alone get more of the blue sky: a little warmer


# --- pieces: y = 0 is the level a map puts them on ------------------------------------------------------------------------------------------------
def line(w): return [(-w / 2, 0), (w / 2, 0)]                                       # looks south
def corner(r_): return soft_line([(0, -r_), (0, -.7), (.18, -.18), (.7, 0), (r_, 0)])      # looks west and south
def inner(r_): return soft_line([(-r_, 0), (-.7, 0), (-.18, .18), (0, .7), (0, r_)])       # a bay: looks south, then west
def edge(P, h, seed, style=BANK, **k): return lambda M: crag(M, P, 0.0, -h, seed, **{**style, "cap": .42, "turf": sod, **k})
def camp_joined(M):
    """連結ゲル陣営: the great tent with a tent on each side, joined by tunnels of felt."""
    ger(M, (0, 0, 0), 2.46, 1.72, 1.86, 1, "great", 0, SKYBLUE, 2, smoke=True, flap=.2); ger(M, (-3.95, 0, -2.0), 1.62, 1.50, 1.24, 2, "west", 0, RUSSET, 1, smoke=True); ger(M, (4.05, 0, -2.0), 1.62, 1.50, 1.24, 3, "east", 0, SKYBLUE, 1); passage(M, (-2.65, 0, -1.25), (-1.95, 0, -.90), .56, 1.30, "west"); passage(M, (1.95, 0, -.90), (2.65, 0, -1.25), .56, 1.30, "east")
def camp_pair(M): ger(M, (-1.7, 0, .3), 1.44, 1.42, 1.10, 4, "pair", -24, RUSSET, 1, smoke=True); ger(M, (1.75, 0, -.27), 1.60, 1.46, 1.18, 5, "pair", -10, SKYBLUE, 1); passage(M, (-.3, 0, .08), (.3, 0, -.02), .50, 1.20, "pair")
def far_camp(M): [ger(M, (x, 0, z), r_, 1.4, None, 50 + i, "", a, (SKYBLUE, RUSSET)[i % 2], 0, g="town", glow=.55) or (SMOKES.append((np.array([x, 3.0, z]), 1.3)) if i % 2 == 0 else None) for i, (x, z, r_, a) in enumerate(((-3.6, .6, 1.5, -6), (-.4, -1.6, 1.65, -14), (2.9, .2, 1.4, -20), (5.6, -2.4, 1.6, -10), (-6.4, -2.6, 1.45, -4)))]
def pen(M):
    """馬囲い: three metres square, closed on three sides, with a pole that swings in the east."""
    [rail_fence(M, a, b, .78, i + 1, ends=e) for i, (a, b, e) in enumerate((((-1.5, 0, -1.5), (1.5, 0, -1.5), (True, False)), ((-1.5, 0, 1.5), (1.5, 0, 1.5), (True, False)), ((-1.52, 0, -1.5), (-1.52, 0, 1.5), (False, False))))]; gate(M, (1.5, 0, -1.5), (1.5, 0, 1.5), "gate_pen", start=0.0, turn=78.0, span=(0, 1))
def fence_corner(M): rail_fence(M, (0, 0, 0), (3, 0, 0), .78, 5, ends=(True, True)); rail_fence(M, (0, 0, -3), (0, 0, 0), .78, 6, ends=(True, False))
def pale_corner(M): palisade(M, (0, 0, 0), (2, 0, 0), 1.25, 5, "up", None); palisade(M, (0, 0, -2), (0, 0, 0), 1.25, 6, "up", None)
def standards(M): M.box("wood", (0, .05, 0), (1.72, .14, 1.72), tone(OAK, .05), bevel=.03, shadow=False); [M.box("wood", (0, .135, q * .34), (1.66, .05, .32), tone(BOARD, .07), bevel=.008, shadow=False) for q in (-2, -1, 0, 1, 2)]; [standard(M, (x, .15, z), h, WHITE, i) for i, (x, z, h) in enumerate(((0, -.30, 2.9), (-.55, .25, 2.35), (.55, .25, 2.35)))]
def line_of_cloth(w, n): return lambda M: ([pole(M, (sx * w / 2, 0, 0), 2.7, .030) for sx in (-1, 1)], streamers(M, (-w / 2, 2.62, 0), (w / 2, 2.62, 0), n, 1))
def pot_fire(M): campfire(M, O, .58, 2); T = np.array([0, 1.05, 0]); [M.tube("wood", [T + [np.cos(a) * .50, -1.05, np.sin(a) * .50], T + [np.cos(a) * -.06, .06, np.sin(a) * -.06]], [.026, .018], tone(OAK, .06), 6) for a in (.4, 2.5, 4.6)]; M.lathe("iron", (0, .42, 0), [(0, .06), (.05, .15), (.14, .18), (.20, .17), (.22, .19)], IRON * .9, 12, cap=(True, False)); M.tube("iron", [T - UP * .05, (0, .66, 0)], .008, IRON, 4, shadow=False)
def night_watch(M): campfire(M, O, .62, 3); [sit_stone(M, (x, 0, z), s, i) for i, (x, z, s) in enumerate(((-.62, -.30, .28), (.58, .42, .26), (-.35, .62, .24)))]
def ring(r_, top, foot, seed, **k): a = np.arange(7) * 2 * np.pi / 7 + seed; q = np.random.default_rng(seed).uniform(.8, 1.2, 7) * r_; return lambda M: tor(M, np.stack([np.cos(a) * q * 1.3, -np.sin(a) * q], 1), top, foot, seed, **k)
def tor_great(M): M.tag = "tor."; tor(M, [(-3.0, 1.55), (-.9, 1.80), (2.36, 1.84), (2.40, .3), (1.8, -1.5), (-.9, -2.5), (-3.9, -1.6)], 1.85, -.3, 31); tor(M, [(-3.1, .2), (-1.7, .7), (0, .5), (.4, -.9), (-1.1, -2.2), (-3.4, -1.8)], 3.55, 1.5, 32, cell=(.9, .95)); M.tag = ""
def rocks(M): boulders(M, [(-.42, 0, .05, .85), (.38, 0, -.22, .62), (.30, 0, .42, .40)], 6)
def scree(M): r = np.random.default_rng(8); [boulder(M, (x, -s * .1, z), s, 200 + i, sub=1) for i, (x, z, s) in enumerate(zip(r.normal(0, .75, 22), r.normal(0, .55, 22), r.uniform(.14, .42, 22)))]
def river_stones(M): boulders(M, [(-.7, -.12, .1, .55), (.1, -.14, -.35, .46), (.62, -.12, .30, .38), (-.1, -.12, .5, .30)], 8, rgb("#9c958a"))
def flowers(M): r = np.random.default_rng(5); q = r.uniform(-1, 1, (26, 2)); meadow(M, [(x, 0, z) for x, z in q[(q ** 2).sum(1) < 1]], 3, .15, .45)
def grass_tufts(M): r = np.random.default_rng(6); q = r.uniform(-1, 1, (20, 2)); meadow(M, [(x, 0, z) for x, z in q[(q ** 2).sum(1) < 1]], 4, .22, .05)
def herbs(M): [blades(M, (x, -.03, z), s, "herb", n=2, g="leaf", sway=.4) for x, z, s in ((-.42, .1, .50), (.36, -.22, .42), (.18, .40, .36))]
def reeds(M): [blades(M, (x, -.05, z), s, "tall", n=2, g="leaf", sway=.5) for x, z, s in ((-.5, .05, .62), (-.1, -.2, .70), (.36, .1, .58), (.1, .36, .50))]
def bushes(M): [shrub(M, (x, -.03, z), s, i, round_=True) for i, (x, z, s) in enumerate(((-.75, .1, .80), (.30, -.25, .95), (1.10, .25, .62)))]
def grove(M): r = np.random.default_rng(4); forest(M, np.stack([r.uniform(-3, 3, 7), 0 * np.arange(7) - .15, r.uniform(-1.2, 1.2, 7)], 1), r.uniform(3.2, 5.2, 7), 3, name="grove", stretch=2.0)
def summit(top, wide, seed, **k):
    def go(M):
        with Put(M, (-12.0, 0, -9.0)): peak(M, 0, 0, top, wide, seed, 0.0, **k)
    return go


# name -> builder. A new piece is one more line here.
PARTS = dict(
    # white felt
    ger_camp=camp_joined, ger_great=lambda M: ger(M, O, 2.46, 1.72, 1.86, 1, "great", 0, SKYBLUE, 2, smoke=True, flap=.2), ger_pair=camp_pair, ger_russet=lambda M: ger(M, O, 1.62, 1.50, 1.24, 2, "ger", 0, RUSSET, 1, smoke=True), ger_blue=lambda M: ger(M, O, 1.62, 1.50, 1.24, 3, "ger", 0, SKYBLUE, 1), ger_plain=lambda M: ger(M, O, 1.50, 1.42, None, 11, "ger", -8, RUSSET, 0, smoke=True), ger_small=lambda M: ger(M, O, 1.22, 1.32, None, 14, "ger", -12, SKYBLUE, 0), passage=lambda M: passage(M, (-.5, 0, 0), (.5, 0, 0), .56, 1.30, "passage"), ger_cart=lambda M: ger_cart(M, O, 0, 7), awning=lambda M: awning(M, O, 2.6, 1.5, 1.55, 1, None, "awning"), ger_far=far_camp,
    # watch and defence
    watchtower=lambda M: watchtower(M, O, 3.35, 1.62, 1, "tower"), watchtower_low=lambda M: watchtower(M, O, 2.10, 1.62, 2, "tower", False), palisade_4=lambda M: palisade(M, (-2, 0, 0), (2, 0, 0), 1.25, 1), palisade_2=lambda M: palisade(M, (-1, 0, 0), (1, 0, 0), 1.25, 2), palisade_corner=pale_corner, stakes=lambda M: stakes(M, O, 2.0, 1), beacon=lambda M: beacon(M, O, 1.25, 2, "beacon"), beacon_lit=lambda M: beacon(M, O, 1.25, 3, "beacon", True), windbreak=lambda M: windbreak(M, O, 2.4, .72, 1), cairn=lambda M: cairn(M, O, 1.5, 1),
    # horses
    horse_pen=pen, rail_fence=lambda M: rail_fence(M, (-1.5, 0, 0), (1.5, 0, 0), .78, 2), rail_fence_long=lambda M: rail_fence(M, (-3, 0, 0), (3, 0, 0), .78, 3), rail_fence_corner=fence_corner, pole_gate=lambda M: gate(M, (-1.5, 0, 0), (1.5, 0, 0), "gate_pole", start=0.0, turn=-78.0, span=(0, 1)), hitch_rail=lambda M: hitch_rail(M, (-1.5, 0, 0), (1.5, 0, 0), .84, 2),
    # flags: the wind of the map moves them
    flag_horse=lambda M: flag(M, O, 3.5, 1.35, .80, SKYBLUE, 0, 0, seed=1), flag_sun=lambda M: flag(M, O, 3.5, 1.35, .80, WHITE, 1, .28, seed=2), flag_feather=lambda M: flag(M, O, 3.5, 1.35, .80, SKYBLUE, 2, .28, seed=3), flag_wind=lambda M: flag(M, O, 3.3, 1.3, .78, RUSSET, 3, 0, seed=4), flag_great=lambda M: flag(M, O, 4.6, 1.7, 1.0, WHITE, 0, 0, seed=5), horsehair_standards=standards, horsehair_standard=lambda M: standard(M, O, 2.6, WHITE, 1), streamers=line_of_cloth(4.0, 9), streamers_long=line_of_cloth(7.0, 15),
    # round the fire
    campfire=lambda M: campfire(M, O, .58, 2), campfire_pot=pot_fire, campfire_watch=night_watch, hearth=lambda M: hearth(M, O, 0, 1), hide_frame=lambda M: hide_frame(M, O, 0, 1), meat_rack=lambda M: meat_rack(M, O, 0, 1.6, 1), steppe_cart=lambda M: steppe_cart(M, O, 0, 2), steppe_cart_empty=lambda M: steppe_cart(M, O, 0, 3, False),
    # edges of terraces and dry rock: hung from their upper edge
    bank=edge(line(4), 1.15, 2), bank_corner=edge(corner(2.0), 1.15, 5), bank_bay=edge(inner(2.0), 1.15, 6), bank_high=edge(line(4), 2.15, 7), bank_high_corner=edge(corner(2.0), 2.15, 8), rock_step=edge(line(4), 1.15, 9, ROCK), rock_step_corner=edge(corner(2.0), 1.15, 10, ROCK),
    # rock
    tor=ring(1.7, 1.9, -.4, 41, ds=.34), tor_great=tor_great, boulder_great=lambda M: boulder(M, O, 1.7, 5), boulders=rocks, scree=scree, river_stones=river_stones,
    # what grows here
    willow=lambda M: willow(M, (0, -.08, 0), 3.8, 11, tint=LEAF, round_=True), willow_small=lambda M: willow(M, (0, -.06, 0), 2.9, 14, tint=LEAF, round_=True), shrub=lambda M: shrub(M, (0, -.03, 0), .85, 4, round_=True), shrub_small=lambda M: shrub(M, (0, -.03, 0), .50, 5, round_=True, n=2), shrubs=bushes, meadow=flowers, grass=grass_tufts, herbs=herbs, reeds=reeds, grove_far=grove,
    # at the end of the plain, seen from the south-west only
    summit=summit(70.0, 150.0, 70, snow=.60, haze=.10, long=1.45, n=54, m=22), summit_low=summit(52.0, 120.0, 75, snow=.66, haze=.14, long=1.45, n=50, m=20),
)
DEEP = dict(bank=-1.0, bank_corner=-1.0, bank_bay=-1.0, bank_high=-2.0, bank_high_corner=-2.0, rock_step=-1.0, rock_step_corner=-1.0)      # lit over ground that lies so low


def make(name):
    build, off, low = PARTS[name], O, DEEP.get(name, 0.0); [q.clear() for q in (FIRES, LAMPS, STANDS, FLAMES, SMOKES, BODIES, MOVES, POSTS, goods.FLAGS, trees.PLUMES)]; M = Kit(); build(M); living(M); parts = M.merged(); keys = sorted(parts); off = np.asarray(off, float)
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); V = V - off; at = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, at)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]; of = lambda *q: np.isin(own, [i for i, b in enumerate(kinds) if b in q])
    # its own solid faces, the bodies of its foliage and a meadow round it
    vown = np.searchsorted(at, np.arange(len(V)), side="right") - 1; kind = np.floor(UV[:, 0] / 64).astype(int); kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1; solid = ~of("shade", "shadefar", "flame", "smoke", *CARDS) & (kind[F[:, 0]] != KIND["glow"]); shell = np.isin(own, [i for i, k in enumerate(keys) if MOVES.get(k.split(".")[0][1:], {}).get("kind") == "lid"])
    VV, FF, op, alb = [V], [F[solid]], [np.zeros(int(solid.sum()))], [np.clip((np.clip(T, 0, 1) ** 2.2 @ [.3, .55, .15]) * 1.35, 0, .80)]; o = len(V)
    for v, f, q in M.ghosts: VV.append(v - off); FF.append(f + o); op.append(np.full(len(f), q)); alb.append(np.full(len(v), .22)); o += len(v)
    g = np.concatenate([np.linspace(-60, -10, 5), np.linspace(-9, 9, 25), np.linspace(10, 60, 5)]); X, Z = np.meshgrid(g, g); n = len(g); a = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); VV.append(np.stack([X, 0 * X - .012 + low, Z], -1).reshape(-1, 3)); FF.append(np.concatenate([np.stack([a, a + n + 1, a + 1], 1), np.stack([a, a + n, a + n + 1], 1)]) + o); op.append(np.zeros(2 * len(a))); alb.append(np.full(n * n, .24)); o += n * n; pool_ = sum(map(len, FF))
    VV.append(np.array([[-1, -90, -1], [1, -90, -1], [1, -90, 1.0]])); FF.append(np.array([[0, 1, 2]]) + o); op.append(np.zeros(1)); alb.append(np.zeros(3)); VV, FF, op, alb = map(np.concatenate, (VV, FF, op, alb)); AN = np.concatenate([N, np.repeat(UP[None], len(VV) - len(V), 0)])
    fires = np.array([[*(np.asarray(f[0], float) - off), *f[1:4]] for f in FIRES] or [[0, -80, 0, 0, .1, .01]]); L = Light(VV, FF, op, pool_, fires); D = L.direct(VV, AN, 4, 4); em = np.zeros(len(VV)); em[:len(V)] = np.where(kind == KIND["glow"], MK, 0); rad = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2, D[:, 2]], 1); L.rad = f4(rad * alb[:, None]); G = L.gather(VV, AN, 16); L.rad = f4((rad + G) * alb[:, None]); G = L.gather(f4(V), f4(N), 72, 5); G[:, 2] += L.direct(V, N, 0, 6)[:, 1]; room = np.isin(vown, [i for i, k in enumerate(keys) if MOVES.get(k.split(".")[0][1:], {}).get("kind") == "room"])
    if room.any(): lay = np.concatenate([~shell[solid], np.ones(len(FF) - solid.sum(), bool)]); L2 = Light(VV, FF[lay], op[lay], int(lay[:pool_].sum()), fires); L2.rad = L.rad; G[room] = L2.gather(f4(V[room]), f4(N[room]), 72, 5); G[room, 2] += L2.direct(V[room], N[room], 0, 6)[:, 1]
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
    return name, dict(meshes=out, size=r3(hi - lo), lamps=[r3([*(np.asarray(p) - off), e, s]) + [q] for p, e, s, q in LAMPS], bodies=bodies, flags=[r3([*(np.asarray(p) - off), l, h_, *np.clip(t, 0, 1), d, ph, tl, int(hm)]) for p, l, h_, t, d, ph, tl, hm in goods.FLAGS], moves={k: bake.moving(dict(m, pivot=m["pivot"] - off)) for k, m in MOVES.items()})


if __name__ == "__main__":
    want = [n for n in PARTS if not sys.argv[2:] or n in sys.argv[2:]]; bake.lib(); got = {}
    old = json.load(open(OUT + "/parts.json")) if sys.argv[2:] and os.path.exists(OUT + "/parts.json") else {}
    with ProcessPoolExecutor(3) as pool:
        for name, p in pool.map(make, want): got[name] = p; print("%-14s %6d triangles  %s m  %d lamps  %s" % (name, sum(m["tris"] for m in p["meshes"] if m["draw"]), " x ".join("%.1f" % v for v in p["size"]), len(p["lamps"]), p["bodies"]), flush=True)
    json.dump({n: got.get(n) or old[n] for n in PARTS if n in got or n in old}, open(OUT + "/parts.json", "w"))
