"""Lights the steppe once and for all three times of day. Four separate light channels are traced (rays.cpp) and stored:
   r sky and its bounces   g high sun bounced off ground and walls   b lamps and lit windows   a the low evening sun bounced off ground and walls
The shaders add them up with the colours of the hour, so morning, noon and night cost nothing at run time. What the water
throws back is traced here too (mirror()), because the camera never turns: the river needs no second picture of the world.
Usage: python bake.py <out_dir> [--fast] [--skip-maps | --only-maps [skin floor leaf noise turf]]     needs NumPy; g++ builds rays.so into <out_dir> on the first run"""
import sys, os, json, time, subprocess, ctypes as C
import numpy as np
from concurrent.futures import ProcessPoolExecutor
import world, skin, land, trees, goods, beasts
from kit import unit, KIND, GROUPS
from board import *

HERE = os.path.dirname(os.path.abspath(__file__)); SO = os.path.join(sys.argv[1] if len(sys.argv) > 1 else HERE, "rays.so")
SUNS = dict(morning=unit(np.array([-.72, -.42, -.50])), noon=unit(np.array([.36, -.80, -.46])), evening=unit(np.array([.86, -.30, -.40]))); SCALE = np.array([1.25, .90, 5.0, .90]); FP, IP, UB = C.POINTER(C.c_float), C.POINTER(C.c_int), C.POINTER(C.c_ubyte)
f4 = lambda a: np.ascontiguousarray(a, "f4"); i4 = lambda a: np.ascontiguousarray(a, "i4"); fp = lambda a: a.ctypes.data_as(FP); ip = lambda a: a.ctypes.data_as(IP)
CARDS = ("leaf", "farleaf", "crown", "farcrown", "sprig", "sward", "smoke", "flame"); GEARS = ("swing", "show", "hide"); base = lambda k: k.split(".")[-1]
EYES = dict(yaw=(-7, 67), pitch=(-52, 30))                      # every way the battle camera can look: degrees east of north, degrees above the horizon


def lib():
    if not os.path.exists(SO) or os.path.getmtime(SO) < os.path.getmtime(HERE + "/rays.cpp"): subprocess.check_call(["g++", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-pthread", HERE + "/rays.cpp", "-o", SO])
    L = C.CDLL(SO); L.scene_new.restype = C.c_void_p; L.scene_new.argtypes = [FP, IP, FP, C.c_int]; L.first_hit.argtypes = [C.c_void_p, FP, FP, C.c_int, FP, IP]; L.direct.argtypes = [C.c_void_p, FP, FP, C.c_int, FP, FP, C.c_int, C.c_int, C.c_int, FP]
    L.gather.argtypes = [C.c_void_p, FP, FP, C.c_int, C.c_int, IP, FP, FP, C.c_int, C.c_int, FP]; L.seen.argtypes = [C.c_void_p, FP, FP, C.c_int, FP, C.c_int, C.c_float, UB]; L.tipsy.argtypes = [IP, C.c_int, C.c_int, C.c_int]; return L


class Light:
    def __init__(self, V, F, open_, water, lamps):
        self.L = lib(); self.V, self.F, self.water, self.lamps = f4(V), i4(F), water, f4(lamps); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = unit(np.cross(c - a, b - a)); fn[water:] = [0, 1, 0]; self.fn = f4(fn)
        self.solid = self.L.scene_new(fp(self.V), ip(self.F), fp(f4(open_[:water])), water); self.all = self.L.scene_new(fp(self.V), ip(self.F), fp(f4(open_)), len(F)); self.rad = f4(np.zeros((len(V), 4)))

    def _direct(self, P, N, sun, nl, sr, lr): o = np.zeros((len(P), 2), "f4"); self.L.direct(self.solid, fp(P), fp(N), len(P), fp(f4(sun)), fp(self.lamps), nl, sr, lr, fp(o)); return o

    def direct(self, P, N, sr=4, lr=6):
        """noon sun, lamps, evening sun"""
        P, N = f4(P), f4(N); a = self._direct(P, N, SUNS["noon"], len(self.lamps), sr, lr); b = self._direct(P, N, SUNS["evening"], 0, sr, lr) if sr else a * 0; return np.stack([a[:, 0], a[:, 1], b[:, 0]], 1)

    def gather(self, P, N, n, seed=1):
        P, N = f4(P), f4(N); o = np.zeros((len(P), 4), "f4"); self.L.gather(self.all, fp(P), fp(N), len(P), n, ip(self.F), fp(self.fn), fp(self.rad), self.water, seed, fp(o)); return o

    def drop(self, O, far=.5):
        O = f4(O); D = f4(np.repeat([[0, -1.0, 0]], len(O), 0)); t = np.zeros(len(O), "f4"); i = np.zeros(len(O), "i4"); self.L.first_hit(self.solid, fp(O), fp(D), len(O), fp(t), ip(i)); return np.where(i >= 0, np.minimum(t, far), far)


def paint(OUT, name):
    """One map that does not depend on the light."""
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype("u1")
    if name == "skin": A, B = skin.layers(); u8(A).tofile(OUT + "/skin.rgba8"); even(u8(B)).tofile(OUT + "/relief.rgba8")
    if name == "floor": fl, rel = skin.floor(); u8(fl).tofile(OUT + "/floor.rgba8"); even(u8(rel)).tofile(OUT + "/floor_relief.rgba8")
    if name == "leaf": [m.tofile(OUT + "/leaf_%d.rgba8" % i) for i, m in enumerate(trees.sheet())]
    if name == "noise": u8(skin.noise()).tofile(OUT + "/noise.rgba8")
    if name == "clouds": u8(skin.cumulus()).tofile(OUT + "/clouds.rgba8")
    if name == "turf": t = skin.turf(); u8((t[::2, ::2] + t[1::2, ::2] + t[::2, 1::2] + t[1::2, 1::2]) / 4).tofile(OUT + "/turf.rgba8")
    return name


def maps(OUT, only=()):
    """Everything that does not depend on the light, side by side. only: names of the maps to paint again."""
    with ProcessPoolExecutor(4) as pool: want = [n for n in ("floor", "skin", "leaf", "turf", "noise", "clouds") if not only or n in only]; list(pool.map(paint, [OUT] * len(want), want))
    json.dump(dict(skin=[512, len(KIND) + 1], relief=[512, len(KIND) + 1], leaf=[trees.SHEET >> i for i in range(int(np.log2(trees.SHEET)) + 1)], noise=[512, 512], clouds=[skin.SW, skin.SH], turf=[512, 512], floor=[skin.NX, skin.NZ], floor_relief=[skin.NX, skin.NZ]), open(OUT + "/maps.json", "w"))


def looks(yaw=EYES["yaw"], pitch=EYES["pitch"], ny=8, np_=8):
    out = [(np.sin(a) * np.cos(b), np.sin(b), -np.cos(a) * np.cos(b)) for a in np.radians(np.linspace(*yaw, ny)) for b in np.radians(np.linspace(*pitch, np_))]; o = np.array(out); r = np.random.default_rng(1); return o[r.permutation(len(o))]


def in_view(P):
    """True for points that lie in the picture of some place the camera can go to (eye.gd: LIMITS, TILT, FOV), a good margin added."""
    on = np.zeros(len(P), bool)
    for ppm, tilt in ((46, 22.0), (54, 23.0), (84, 30.0), (150, -4.0), (150, 12.0)):
        for ax in np.linspace(-1, 25, 5):
            for az in np.linspace(-1, 19, 4):
                a = np.radians(tilt); back = np.array([-.5 * np.cos(a), np.sin(a), .866 * np.cos(a)]); right = np.array([.866, 0, .5]); up = np.cross(back, right); d = 540 / (np.tan(np.radians(18.5)) * ppm); eye = np.array([ax, 3.2 if tilt < 5 else 1.0, az]) + back * d; q = P - eye; z = -(q @ back); t = np.tan(np.radians(18.5)) * 1.12; on |= (z > -1) & (np.abs(q @ up) < t * z + 1.5) & (np.abs(q @ right) < t * 2.25 * z + 1.5)
    return on


QP, QU = 1024.0, 256.0                                         # positions snap to a millimetre, drawings to a 256th of a metre: the folder shrinks by a third
def even(a): return np.minimum((a.astype(int) + 1) & ~1, 254).astype('u1')      # the last bit of a slope is noise that nobody sees, but it fills the ZIP
def tidy(n): return np.round(n * 90) / 90
def moving(m): return {k: ([round(float(q), 4) for q in v] if isinstance(v, np.ndarray) else v) for k, v in m.items()}


MIRROR = (-9.0, 3.0, 24.0, 22.0, 10.0)                        # x, z, width, depth in metres, texels a metre
HOME = np.array([12.4, .6, 7.6]), 25.0, 62.0                   # the place, tilt and scale of the camera the reflections are traced for


def mirror(OUT, V, F, N, T, G, MK, kind, vown, keys, kinds, solid, own, L, fast):
    """What each spot of the water shows: colour and light of the thing the mirrored line of sight meets first. What moves is left out.
    Stored raw; glass.py mixes the three hours from it with the colours of stage/look.gd."""
    x0, z0, w, d, k = MIRROR; nx, nz = int(w * k), int(d * k); X, Z = np.meshgrid(x0 + (np.arange(nx) + .5) / k, z0 + (np.arange(nz) + .5) / k); wet = land.shore(X, Z) < .25; at, tilt, ppm = HOME; a = np.radians(tilt); back = np.array([-.5 * np.cos(a), np.sin(a), .866 * np.cos(a)]); eye = at + back * (540 / (np.tan(np.radians(18)) * ppm))
    P = np.stack([X, 0 * X + WATER + .01, Z], -1)[wet]; D = unit(P - eye) * [1, -1, 1]; FM = F[solid]; S = lib(); sc = S.scene_new(fp(f4(V)), ip(i4(FM)), fp(f4(np.zeros(len(FM)))), len(FM)); t, i = np.zeros(len(P), "f4"), np.zeros(len(P), "i4"); S.first_hit(sc, fp(f4(P)), fp(f4(D)), len(P), fp(t), ip(i)); hit = (i >= 0) & (t < 90); f = FM[np.maximum(i, 0)]; q = P + D * np.where(hit, t, 0)[:, None]
    A, B, C = V[f[:, 0]], V[f[:, 1]], V[f[:, 2]]; n0 = np.cross(B - A, C - A); ar = np.maximum((n0 * n0).sum(1), 1e-12); u = (np.cross(C - B, q - B) * n0).sum(1) / ar; v = (np.cross(A - C, q - C) * n0).sum(1) / ar; bc = np.clip(np.stack([u, v, 1 - u - v], 1), 0, 1); mix = lambda M: (M[f] * bc[..., None]).sum(1); nn = unit(mix(N)); col = np.clip(mix(T), 0, 1) ** 2.2; kd = kind[f[:, 0]]; green = np.isin(own[solid][np.maximum(i, 0)], [n for n, b_ in enumerate(kinds) if b_ in ("leaf", "farleaf", "crown", "farcrown")]); col = np.where(green[:, None], col * [.34, .52, .20], col); o = q - D * .03
    sun = np.stack([L._direct(f4(o), f4(nn), SUNS[h], 0, 2, 0)[:, 0] for h in ("morning", "noon", "evening")], 1); li = L.gather(o, nn, 12 if fast else 32, 7); li[:, 2] += L.direct(o, nn, 0, 3)[:, 1]; glow = np.where(kd == KIND["glow"], (MK[f] * bc).sum(1), 0)
    out = np.zeros((nz, nx, 14), "f2"); out[wet] = np.concatenate([col, li, sun, glow[:, None], np.where(hit, t, -1)[:, None], nn[:, 1:2], hit[:, None]], 1); np.savez_compressed(OUT + "/glass.npz", a=out); import glass; glass.mix(OUT); return [nx, nz, int(wet.sum()), int(hit.sum())]


def main():
    OUT = sys.argv[1]; fast = "--fast" in sys.argv; R1, R2 = (12, 32) if fast else (32, 144); os.makedirs(OUT, exist_ok=True); T0 = time.time(); say = lambda *a: print("[%5.1fs]" % (time.time() - T0), *a, flush=True)
    [os.remove(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".bin") and not f.startswith("part_")]
    M = world.build(); parts = M.merged(); keys = sorted(parts); say("triangles", sum(len(parts[k][5]) for k in keys))
    # what no camera position ever shows is left out before the light is traced ... but it still throws and stops light
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); off = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, off)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]
    of = lambda *names: np.isin(own, [i for i, b in enumerate(kinds) if b in names]); shades = of("shade", "shadefar"); cards = of(*CARDS); cloth = of("cloth"); kind = np.floor(UV[:, 0] / 64).astype(int); vown = np.searchsorted(off, np.arange(len(V)), side="right") - 1; kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1
    L0 = lib(); tagged = np.isin(own, [i for i, k in enumerate(keys) if "." in k]); wall_ = ~(shades | cards | cloth | tagged); G0 = L0.scene_new(fp(f4(V)), ip(i4(F[wall_])), fp(f4(np.zeros(wall_.sum()))), int(wall_.sum())); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = unit(np.cross(c - a, b - a)); mid = (a + b + c) / 3; pull = lambda p: p * .94 + mid * .06; pts = np.stack([mid, pull(a), pull(b), pull(c), pull((a + b) / 2), pull((b + c) / 2), pull((c + a) / 2)], 1); see = np.zeros(len(F), "u1"); D = f4(looks()); L0.seen(G0, fp(f4(pts)), fp(f4(fn)), len(F), fp(D), len(D), 7.0, see.ctypes.data_as(UB)); see = see.astype(bool)
    lone = shades | cards | cloth; see |= lone | (of("flat", "field", "fieldfar") & (fn @ np.array([-.46, .40, .79]) > .02)); pic = in_view(V)[F].any(1); keep = see & (pic | shades | ~of("field", "fieldfar", "town", "far", "farleaf")); say("kept", int(keep[~shades].sum()), "of", int((~shades).sum()), "drawn;", int(shades.sum()), "for shadows")
    # blockers: all solid things (the plain bodies only double them) and cushions for the foliage; what moves neither takes light from its neighbours nor throws it
    mover = np.isin(own, [i for i, k in enumerate(keys) if k[:1] == "@" and world.MOVES.get(k.split(".")[0][1:], {}).get("kind") in GEARS]); solid = ~(shades | cards | mover) & (kind[F[:, 0]] != KIND["glow"]); FS = F[solid]; open_ = [np.where(cloth[solid], .22, 0.0)]; VV, FF, o = [V], [FS], len(V); gt = []
    for v, f, op in M.ghosts: VV.append(v); FF.append(f + o); o += len(v); open_.append(np.full(len(f), op)); gt.append(len(v))
    pool = sum(len(f) for f in FF); VV.append(np.array([[-1, -90, -1], [1, -90, -1], [1, -90, 1.0]])); FF.append(np.array([[0, 1, 2]]) + o); open_.append(np.zeros(1)); VV, FF, open_ = np.concatenate(VV), np.concatenate(FF), np.concatenate(open_); nv, extra = len(V), len(VV) - len(V)
    lamps = np.array([[*np.asarray(f[0], float), *f[1:4]] for f in world.FIRES]); L = Light(VV, FF, open_, pool, lamps); say("scene", len(FF), "lamps", len(lamps), "ghosts", len(gt))
    lum = np.array([.3, .55, .15]); alb = np.clip(np.concatenate([(np.clip(T, 0, 1) ** 2.2 @ lum) * np.where(np.isin(vown, [i for i, b in enumerate(kinds) if b in ("field", "fieldfar")]), 1.0, 1.35), np.full(sum(gt), .22), np.zeros(3)]), 0, .80); AN = np.concatenate([N, np.repeat([[0, 1.0, 0]], extra, 0)]); em = np.concatenate([np.where(kind == KIND["glow"], MK, 0), np.zeros(extra)])
    need = np.zeros(len(VV), bool); need[FF[:pool].ravel()] = True; need[len(V):] = True; ix = np.nonzero(need)[0]; D = np.zeros((len(VV), 3)); D[ix] = L.direct(VV[ix], AN[ix], 4, 4); say("direct", D[ix].mean(0).round(3)); rad = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2, D[:, 2]], 1); L.rad = f4(rad * alb[:, None]); G = np.zeros((len(VV), 4)); G[ix] = L.gather(VV[ix], AN[ix], R1); say("bounce 1", G[ix].mean(0).round(3)); L.rad = f4((rad + G) * alb[:, None])
    used = np.zeros(nv, bool); used[F[keep & ~shades].ravel()] = True; far = np.isin(vown, [i for i, b in enumerate(kinds) if b in ("far", "town", "farleaf", "farcrown", "fieldfar", "smoke")]); G = np.zeros((nv, 4))
    for m, n in ((used & ~far, R2), (used & far, R2 // 3)): j = np.nonzero(m)[0]; G[j] = L.gather(V[j], N[j], n, 5); G[j, 2] += L.direct(V[j], N[j], 0, 6)[:, 1]
    say("bounce 2", G[used].mean(0).round(3), "p99", np.percentile(G[used], 99, 0).round(2)); enc = lambda g: (np.clip(g / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1")
    # floors: a light map seen from above, 13.5 texels per metre
    K = 2; nx, nz = skin.NX // K, skin.NZ // K; q = K / skin.PX; X, Z = np.meshgrid(skin.X0 + (np.arange(nx) + .5) * q, skin.Z0 + (np.arange(nz) + .5) * q); top = np.maximum(land.feet(X, Z).reshape(X.shape), WATER)
    O = np.stack([X, top + .16, Z], -1).reshape(-1, 3); P = O - np.outer(np.minimum(L.drop(O), .5), [0, 1, 0]); up = np.repeat([[0, 1.0, 0]], len(P), 0); Lm = L.gather(P, up, 24 if fast else 112, 9); Lm[:, 2] += L.direct(P, up, 0, 8)[:, 1]; say("floor map", Lm.mean(0).round(3), "p99", np.percentile(Lm, 99, 0).round(2)); enc(Lm).tofile(OUT + "/floorlight.rgba8")
    # people: light at chest height, whole and from the left and the right of the picture
    px, pz = int(round(skin.NX / skin.PX * 4)), int(round(skin.NZ / skin.PX * 4)); gx, gz = np.meshgrid(skin.X0 + (np.arange(px) + .5) / 4, skin.Z0 + (np.arange(pz) + .5) / 4); inside = lambda x, z: 0 <= x < W and 0 <= z < H; tp = np.maximum(land.feet(gx, gz), WATER); c = np.stack([gx.ravel(), tp + .55, gz.ravel()], -1)
    cam = unit(np.array([-.5 * .83, .56, .866 * .83])); right = np.array([.866, 0, .5]); PR = []
    for n in (cam, unit(cam * .45 - right), unit(cam * .45 + right)): nn = np.repeat(n[None], len(c), 0); g = L.gather(c, nn, 48 if fast else 192, 3); g[:, 2] += L.direct(c, nn, 0, 8)[:, 1]; PR.append(g)
    blocked = lambda i, j: not any(v["passable"]["infantry"] for v in [LEGEND[sym(i, j)], *[{**LEGEND[sym(i, j)], **q} for q in LEGEND[sym(i, j)].get("states", {}).values()]]); shut = np.array([blocked(int(np.floor(x)), int(np.floor(z))) if inside(x, z) else False for x, z in zip(gx.ravel(), gz.ravel())]); good = np.nonzero(~shut)[0]; Q = np.stack([gx.ravel(), gz.ravel()], 1); near = np.arange(len(Q)); near[shut] = good[np.argmin(((Q[shut][:, None] - Q[good][None]) ** 2).sum(-1), 1)]; PR = [p[near] for p in PR]; enc(PR[0]).tofile(OUT + "/probe_all.rgba8")
    side = np.stack([PR[1][:, 2] / SCALE[2], PR[2][:, 2] / SCALE[2], PR[1][:, 0] / SCALE[0], PR[2][:, 0] / SCALE[0]], -1); (np.clip(side, 0, 1) ** .5 * 255 + .5).astype("u1").tofile(OUT + "/probe_side.rgba8")
    # the river: height of the ground, metres to stones, metres to the shore, lamps; and the open sky over it. 9 texels a metre
    bx = (-9, 1, 24, 27); k = 9.0; wx, wz = int(bx[2] * k), int(bx[3] * k); X, Z = np.meshgrid(bx[0] + (np.arange(wx) + .5) / k, bx[1] + (np.arange(wz) + .5) / k); sh = land.shore(X, Z); y = np.minimum(land.wild(X, Z), 3.9); P = np.stack([X, np.maximum(y, WATER) + .04, Z], -1).reshape(-1, 3); up = np.repeat([[0, 1.0, 0]], len(P), 0); g = np.zeros((len(P), 4)); g[:, 0] = 1.1; on = sh.ravel() < .8; g[on] = L.gather(P[on], up[on], 24 if fast else 64, 5); g[on, 2] += L.direct(P[on], up[on], 0, 5)[:, 1]
    pm = np.stack([np.clip((y + 4) / 16 + .5, 0, 1), np.clip(world.posts(X, Z) / 4, 0, 1), np.clip(sh / 16 + .5, 0, 1), np.clip(g[:, 2] / SCALE[2], 0, 1).reshape(X.shape) ** .5], -1); (pm * 65535 + .5).astype("<u2").tofile(OUT + "/river.rgba16"); fm = np.stack([np.clip(g[:, 0] / SCALE[0], 0, 1).reshape(X.shape) ** .5] * 3 + [0 * X + 1], -1); (fm * 255 + .5).astype("u1").tofile(OUT + "/flow.rgba8"); say("river", pm.reshape(-1, 4).min(0).round(2), pm.reshape(-1, 4).max(0).round(2))
    mr = mirror(OUT, V, F, N, T, G, MK, kind, vown, keys, kinds, solid | of("leaf", "farleaf", "crown", "farcrown"), own, L, fast); say("mirror", mr)
    # buffers
    index = []; G = enc(G); TT = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1"); reach = np.arange(len(F))
    for i, k in enumerate(keys):
        mat, cast, _, size, spare = GROUPS[base(k)]; tag = k.split(".")[0] if "." in k else ""; loose = tag[1:] if tag[:1] == "@" else ""; draw = mat != "shade"; f = F[(own == i) & keep]
        if not len(f): continue
        if not draw: r = np.round(V[off[i]:off[i + 1]], 3); u, inv = np.unique(r, axis=0, return_inverse=True); f = inv.reshape(-1)[f - off[i]]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; f = f[np.unique(np.sort(f, 1), axis=0, return_index=True)[1]]; pos = u
        else: pos = V
        cen = pos[f].mean(1); ck = (np.floor(cen[:, 0] / size).astype(int) * 1000 + np.floor(cen[:, 2] / size).astype(int)) if size and not tag else np.zeros(len(f), int)
        for u in np.unique(ck):
            if not draw and size and not tag and np.hypot(cen[ck == u, 0].mean() - 12, cen[ck == u, 2].mean() - 8) > 34: continue      # far scenery throws no shadow
            used_, inv = np.unique(f[ck == u], return_inverse=True); q = i4(inv.reshape(-1)); L0.tipsy(ip(q), len(q) // 3, len(used_), 24); order = np.unique(q, return_index=True)[1]; order = q[np.sort(order)]; back = np.zeros(len(used_), int); back[order] = np.arange(len(used_)); q = back[q]; used_ = used_[order]; name = k.replace(".", "_").replace("@", "loose_") + ("_%d" % (u + 900000) if size and not tag else ""); lo, hi = pos[used_].min(0), pos[used_].max(0); hang = world.MOVES[loose]["pivot"] if loose else 0
            with open(os.path.join(OUT, name + ".bin"), "wb") as h:
                h.write((np.round((pos[used_] - hang) * QP) / QP).astype("<f4").tobytes())
                if draw: h.write(tidy(N[used_]).astype("<f4").tobytes()); h.write((np.round(UV[used_] * QU) / QU).astype("<f4").tobytes()); h.write(TT[used_].tobytes()); h.write(G[used_].tobytes())
                h.write(q.astype("<i4").tobytes())
            index.append(dict(name=name, group=base(k), material=mat, cut="" if loose else tag, loose=loose, verts=len(used_), tris=len(q) // 3, draw=int(draw), cast=int(cast), spare=int(spare)))
    for name, (v, n, t, c, w) in dict(horse=beasts.horse(.050), horse_far=beasts.thin(beasts.horse(.062), .105), sheep=beasts.thin(beasts.sheep(), .085)).items():
        q = i4(t).reshape(-1, 3).copy(); bad = (np.cross(v[q[:, 1]] - v[q[:, 0]], v[q[:, 2]] - v[q[:, 0]]) * n[q].sum(1)).sum(1) < 0; q[bad] = q[bad][:, ::-1]; q = np.ascontiguousarray(q, "<i4").reshape(-1); L0.tipsy(ip(q), len(q) // 3, len(v), 24); gloom = np.clip(.62 + .38 * n[:, 1] + .22 * np.clip(v[:, 1] - .45, -.4, .5), .3, 1)
        with open(OUT + "/beast_%s.bin" % name, "wb") as h: h.write((np.round(v * QP) / QP).astype("<f4").tobytes()); h.write(tidy(n).astype("<f4").tobytes()); h.write(np.zeros((len(v), 2), "<f4").tobytes()); h.write((np.concatenate([np.clip(c, 0, 1), gloom[:, None]], 1) * 255 + .5).astype("u1").tobytes()); h.write((np.clip(w, 0, 1) * 255 + .5).astype("u1").tobytes()); h.write(q.reshape(-1, 3)[:, ::-1].astype("<i4").tobytes())
        index.append(dict(name="beast_" + name, group="beast", material="beast", cut="", loose="", verts=len(v), tris=len(q) // 3, draw=1, cast=1, spare=0))
    if "--skip-maps" not in sys.argv: maps(OUT); say("maps")
    bodies = {}
    for name, v in world.BODIES.items(): t = np.concatenate([p[f].reshape(-1, 3) for p, f in v]); t.astype("<f4").tofile(OUT + "/body_%s.f32" % name); bodies[name] = len(t)
    json.dump(dict(meshes=index, bodies=bodies, floorlight=[nx, nz], probe=[px, pz], river=[wx, wz], flow=[wx, wz], glass=mr[:2] + [3]), open(OUT + "/index.json", "w")); r3 = lambda a: [round(float(v), 4) for v in a]; seats, stands = {}, {}
    T_ = [(x, z) for z in range(H) for x in range(W)]; S_ = land.seats(T_); D_ = [world.STANDS.get(t, (.5, .5)) for t in T_]; Y_ = land.feet([x + d[0] for (x, z), d in zip(T_, D_)], [z + d[1] for (x, z), d in zip(T_, D_)])
    for (x, z), d, y in zip(T_, D_, Y_): seats["%d,%d" % (x, z)] = r3(S_[(x, z)]); stands["%d,%d" % (x, z)] = r3((x + d[0], y, z + d[1]))
    zz = np.linspace(-1, 25, 105); lane = {str(z): r3(np.maximum(land.feet(zz, 0 * zz + z), WATER - .14)) for z in (13.1, 13.5, 13.9, 14.3, 14.7)}; sill = {}
    for x, z in T_: e_ = land.feet(np.array([x + 1, x + .5]), np.array([z + .5, z + 1])); sill["%d,%d" % (x, z)] = r3(e_)                                  # height at the east and the south border of every tile
    flags = [r3([*p, l, h_, *np.clip(t, 0, 1), d, ph, tl, int(hm)]) for p, l, h_, t, d, ph, tl, hm in goods.FLAGS]; np.asarray(trees.PLUMES, "<f4").tofile(OUT + "/plumes.f32"); course = [r3(c) for c in land.COURSE[(land.COURSE[:, 1] > -190)]]
    json.dump(dict(suns={k: r3(v) for k, v in SUNS.items()}, scale=SCALE.tolist(), rect=[skin.X0, skin.Z0, skin.NX / skin.PX, skin.NZ / skin.PX], river_rect=list(bx), glass_rect=list(MIRROR[:4]), level=WATER, course=course, lane=lane, sills=sill, flags=flags, beasts=[r3(q) for q in world.BEASTS], sky_span=[150.0, 384 / 1536 * 150.0], moves={k: moving(v) for k, v in world.MOVES.items()}, seats=seats, stands=stands, lamps=[r3([*p, e, s]) for p, e, s, q in world.LAMPS]), open(OUT + "/stage.json", "w"), indent=1, ensure_ascii=False)
    tot = lambda t: sum(m["tris"] for m in index if t(m)); say("done", len(index), "meshes; drawn", tot(lambda m: m["draw"]), "shadow bodies", tot(lambda m: not m["draw"]), {k: tot(lambda m: m["group"] == k) for k in GROUPS})


if __name__ == "__main__": maps(sys.argv[1], [a for a in sys.argv[2:] if not a.startswith("--")]) if "--only-maps" in sys.argv else main()
