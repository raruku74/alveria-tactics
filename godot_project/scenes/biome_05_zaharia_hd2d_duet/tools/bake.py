"""Lights the oasis once and for all three times of day. Four separate light channels are traced (rays.cpp) and stored:
   r sky and its bounces   g noon sun bounced off sand and walls   b lamps and lit windows   a evening sun bounced off sand and walls
The shaders add them up with the colours of the hour, so day, dusk and night cost nothing at run time.
Usage: python bake.py <out_dir> [--fast] [--skip-maps | --only-maps]     needs NumPy; g++ builds rays.so into <out_dir> on the first run"""
import sys, os, json, time, subprocess, ctypes as C
import numpy as np
import world, skin, land, palms, tiles
from kit import unit, KIND, GROUPS
from board import *

HERE = os.path.dirname(os.path.abspath(__file__)); SO = os.path.join(sys.argv[1] if len(sys.argv) > 1 else HERE, "rays.so")
SUNS = dict(noon=unit(np.array([.80, -.94, -.25])), dusk=unit(np.array([.86, -.30, -.42])), moon=unit(np.array([.38, -.80, .46]))); SCALE = np.array([1.25, .50, 5.0, .50]); FP, IP, UB = C.POINTER(C.c_float), C.POINTER(C.c_int), C.POINTER(C.c_ubyte)
f4 = lambda a: np.ascontiguousarray(a, "f4"); i4 = lambda a: np.ascontiguousarray(a, "i4"); fp = lambda a: a.ctypes.data_as(FP); ip = lambda a: a.ctypes.data_as(IP)
CARDS = ("leaf", "farleaf", "sprig"); base = lambda k: k.split(".")[-1]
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
        P, N = f4(P), f4(N); a = self._direct(P, N, SUNS["noon"], len(self.lamps), sr, lr); b = self._direct(P, N, SUNS["dusk"], 0, sr, lr) if sr else a * 0; return np.stack([a[:, 0], a[:, 1], b[:, 0]], 1)

    def gather(self, P, N, n, seed=1):
        P, N = f4(P), f4(N); o = np.zeros((len(P), 4), "f4"); self.L.gather(self.all, fp(P), fp(N), len(P), n, ip(self.F), fp(self.fn), fp(self.rad), self.water, seed, fp(o)); return o

    def drop(self, O, far=.5):
        O = f4(O); D = f4(np.repeat([[0, -1.0, 0]], len(O), 0)); t = np.zeros(len(O), "f4"); i = np.zeros(len(O), "i4"); self.L.first_hit(self.solid, fp(O), fp(D), len(O), fp(t), ip(i)); return np.where(i >= 0, np.minimum(t, far), far)


def maps(OUT):
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype("u1"); A, B = skin.layers(); u8(A).tofile(OUT + "/skin.rgba8"); u8(B).tofile(OUT + "/relief.rgba8"); fl, rel = skin.floor()[:2]; u8(fl).tofile(OUT + "/floor.rgba8"); u8(rel).tofile(OUT + "/floor_relief.rgba8"); leaf = palms.sheet(); [m.tofile(OUT + "/leaf_%d.rgba8" % i) for i, m in enumerate(leaf)]; u8(skin.noise()).tofile(OUT + "/noise.rgba8"); u8(skin.sand()).tofile(OUT + "/sand.rgba8")
    T = tiles.sheets(); u8(np.stack([t[0] for t in T])).tofile(OUT + "/tile.rgba8"); h = np.stack([t[1] for t in T]); h = (h[:, ::2, ::2] + h[:, 1::2, ::2] + h[:, ::2, 1::2] + h[:, 1::2, 1::2]) / 4; u8(h).tofile(OUT + "/tile_relief.rgba8"); json.dump(dict(skin=[512, len(A)], relief=[512, len(B)], tile=[1024, len(T)], tile_relief=[512, len(T)], leaf=[int(m.shape[0]) for m in leaf], noise=[512, 512], sand=[1024, 1024], floor=[skin.NX, skin.NZ], floor_relief=[skin.NX, skin.NZ]), open(OUT + "/maps.json", "w"))


def looks(yaw=EYES["yaw"], pitch=EYES["pitch"], ny=8, np_=8):
    out = [(np.sin(a) * np.cos(b), np.sin(b), -np.cos(a) * np.cos(b)) for a in np.radians(np.linspace(*yaw, ny)) for b in np.radians(np.linspace(*pitch, np_))]; o = np.array(out); r = np.random.default_rng(1); return o[r.permutation(len(o))]


def in_view(P):
    """True for points that lie in the picture of some place the camera can go to (eye.gd: LIMITS, TILT, FOV), a good margin added."""
    on = np.zeros(len(P), bool)
    for ppm, tilt in ((46, 34.0), (81, 30.0), (150, -4.0), (150, 12.0)):
        for ax in np.linspace(-1, 23, 5):
            for az in np.linspace(-1, 17, 4):
                a = np.radians(tilt); back = np.array([-.5 * np.cos(a), np.sin(a), .866 * np.cos(a)]); right = np.array([.866, 0, .5]); up = np.cross(back, right); d = 540 / (np.tan(np.radians(18.5)) * ppm); eye = np.array([ax, 3.2 if tilt < 5 else 1.0, az]) + back * d; q = P - eye; z = -(q @ back); t = np.tan(np.radians(18.5)) * 1.12; on |= (z > -1) & (np.abs(q @ up) < t * z + 1.5) & (np.abs(q @ right) < t * 2.25 * z + 1.5)
    return on


def main():
    OUT = sys.argv[1]; fast = "--fast" in sys.argv; R1, R2 = (12, 32) if fast else (32, 144); os.makedirs(OUT, exist_ok=True); T0 = time.time(); say = lambda *a: print("[%5.1fs]" % (time.time() - T0), *a, flush=True)
    [os.remove(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".bin")]
    M = world.build(); parts = M.merged(); keys = sorted(parts); say("triangles", sum(len(parts[k][5]) for k in keys))
    # what no camera position ever shows is left out before the light is traced ... but it still throws and stops light
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); off = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, off)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kinds = [base(k) for k in keys]
    of = lambda *names: np.isin(own, [i for i, b in enumerate(kinds) if b in names]); shades = of("shade", "shadefar"); cards = of(*CARDS); thin = of("spring", "cap"); cloth = of("cloth"); kind = np.floor(UV[:, 0] / 64).astype(int); vown = np.searchsorted(off, np.arange(len(V)), side="right") - 1; kind[np.isin(vown, [i for i, b in enumerate(kinds) if b not in ("world", "flat", "detail", "town", "far")])] = -1
    L0 = lib(); tagged = np.isin(own, [i for i, k in enumerate(keys) if "." in k]); wall_ = ~(shades | cards | thin | cloth | tagged); G0 = L0.scene_new(fp(f4(V)), ip(i4(F[wall_])), fp(f4(np.zeros(wall_.sum()))), int(wall_.sum())); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = unit(np.cross(c - a, b - a)); mid = (a + b + c) / 3; pull = lambda p: p * .94 + mid * .06; pts = np.stack([mid, pull(a), pull(b), pull(c), pull((a + b) / 2), pull((b + c) / 2), pull((c + a) / 2)], 1); see = np.zeros(len(F), "u1"); D = f4(looks()); L0.seen(G0, fp(f4(pts)), fp(f4(fn)), len(F), fp(D), len(D), 7.0, see.ctypes.data_as(UB)); see = see.astype(bool)
    lone = shades | cards | thin | cloth; see |= lone | (of("flat", "floor", "sand") & (fn[:, 1] > .5)); pic = in_view(V); pic = pic[F].any(1) | of("sandfar"); far_ = of("sandfar"); pic[far_] = in_view(V)[F[far_]].any(1); keep = see & (pic | shades | ~of("sand", "sandfar", "town", "far")); say("kept", int(keep[~shades].sum()), "of", int((~shades).sum()), "drawn;", int(shades.sum()), "for shadows")
    # blockers: all solid things (the plain bodies only double them), cushions for the foliage, and the pool
    solid = ~(shades | cards | thin) & (kind[F[:, 0]] != KIND["glow"]); FS = F[solid]; open_ = [np.where(cloth[solid], .22, 0.0)]; VV, FF, o = [V], [FS], len(V); gt = []
    for v, f, op in M.ghosts: VV.append(v); FF.append(f + o); o += len(v); open_.append(np.full(len(f), op)); gt.append(len(v))
    pool = sum(len(f) for f in FF); w = WATER; VV.append(np.array([[-8, w, 4], [32, w, 4], [32, w, 26], [-8, w, 26]], float)); FF.append(np.array([[0, 1, 2], [0, 2, 3]]) + o); open_.append(np.zeros(2)); VV, FF, open_ = np.concatenate(VV), np.concatenate(FF), np.concatenate(open_); nv, extra = len(V), len(VV) - len(V)
    lamps = np.array([[*np.asarray(f[0], float), *f[1:4]] for f in world.FIRES]); L = Light(VV, FF, open_, pool, lamps); say("scene", len(FF), "lamps", len(lamps), "ghosts", len(gt))
    lum = np.array([.3, .55, .15]); white = np.isin(vown, [i for i, b in enumerate(kinds) if b in ("glaze", "floor")]); alb = np.clip(np.concatenate([np.where(white, .16, (np.clip(T, 0, 1) ** 2.2 @ lum) * 1.45), np.full(sum(gt), .10), np.full(4, .05)]), 0, .62); AN = np.concatenate([N, np.repeat([[0, 1.0, 0]], extra, 0)]); em = np.concatenate([np.where(kind == KIND["glow"], MK, 0), np.zeros(extra)])
    need = np.zeros(len(VV), bool); need[FF[:pool].ravel()] = True; need[len(V):] = True; ix = np.nonzero(need)[0]; D = np.zeros((len(VV), 3)); D[ix] = L.direct(VV[ix], AN[ix], 4, 4); say("direct", D[ix].mean(0).round(3)); rad = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2, D[:, 2]], 1); L.rad = f4(rad * alb[:, None]); G = np.zeros((len(VV), 4)); G[ix] = L.gather(VV[ix], AN[ix], R1); say("bounce 1", G[ix].mean(0).round(3)); L.rad = f4((rad + G) * alb[:, None])
    used = np.zeros(nv, bool); used[F[keep & ~shades].ravel()] = True; far = np.isin(vown, [i for i, b in enumerate(kinds) if b in ("far", "town", "farleaf", "sandfar", "spring", "cap")]); G = np.zeros((nv, 4))
    for m, n in ((used & ~far, R2), (used & far, R2 // 3)): j = np.nonzero(m)[0]; G[j] = L.gather(V[j], N[j], n, 5); G[j, 2] += L.direct(V[j], N[j], 0, 6)[:, 1]
    G[np.isin(vown, [i for i, b in enumerate(kinds) if b == "cap"])] = [.75, .10, .55, .10]; say("bounce 2", G[used].mean(0).round(3), "p99", np.percentile(G[used], 99, 0).round(2)); enc = lambda g: (np.clip(g / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1")
    # floors: a light map seen from above, 27 texels per metre
    K = 2; nx, nz = skin.NX // K, skin.NZ // K; q = K / skin.PX; X, Z = np.meshgrid(skin.X0 + (np.arange(nx) + .5) * q, skin.Z0 + (np.arange(nz) + .5) * q); top = land.bed(X, Z)
    for z in range(H):
        for x in range(W):
            m = (np.floor(X) == x) & (np.floor(Z) == z)
            if sym(x, z) in "TMlcmF2LG#O": top[m] = level(x, z) + .02
            elif sym(x, z) in "sS": lo, hi = levels(x, z); dx, dz = rise(x, z); t = ((X[m] - x) if dx > 0 else x + 1 - X[m]) if dx else ((Z[m] - z) if dz > 0 else z + 1 - Z[m]); top[m] = lo + (hi - lo) * (np.floor(np.clip(t, 0, .999) * 5) + 1) / 5
    O = np.stack([X, top + .16, Z], -1).reshape(-1, 3); P = O - np.outer(np.minimum(L.drop(O), .5), [0, 1, 0]); up = np.repeat([[0, 1.0, 0]], len(P), 0); Lm = L.gather(P, up, 24 if fast else 112, 9); Lm[:, 2] += L.direct(P, up, 0, 8)[:, 1]; say("floor map", Lm.mean(0).round(3), "p99", np.percentile(Lm, 99, 0).round(2)); enc(Lm).tofile(OUT + "/floorlight.rgba8")
    # people: light at chest height, whole and from the left and the right of the picture
    px, pz = int(round(skin.NX / skin.PX * 4)), int(round(skin.NZ / skin.PX * 4)); gx, gz = np.meshgrid(skin.X0 + (np.arange(px) + .5) / 4, skin.Z0 + (np.arange(pz) + .5) / 4); inside = lambda x, z: 0 <= x < W and 0 <= z < H; tp = np.array([land.foot(x, z) if inside(x, z) else max(float(land.bed(x, z)), WATER) for x, z in zip(gx.ravel(), gz.ravel())]); c = np.stack([gx.ravel(), tp + .55, gz.ravel()], -1)
    cam = unit(np.array([-.5 * .83, .56, .866 * .83])); right = np.array([.866, 0, .5]); PR = []
    for n in (cam, unit(cam * .45 - right), unit(cam * .45 + right)): nn = np.repeat(n[None], len(c), 0); g = L.gather(c, nn, 48 if fast else 192, 3); g[:, 2] += L.direct(c, nn, 0, 8)[:, 1]; PR.append(g)
    shut = np.array([sym(int(np.floor(x)), int(np.floor(z))) in "#OFm" if inside(x, z) else False for x, z in zip(gx.ravel(), gz.ravel())]); good = np.nonzero(~shut)[0]; Q = np.stack([gx.ravel(), gz.ravel()], 1); near = np.arange(len(Q)); near[shut] = good[np.argmin(((Q[shut][:, None] - Q[good][None]) ** 2).sum(-1), 1)]; PR = [p[near] for p in PR]; enc(PR[0]).tofile(OUT + "/probe_all.rgba8")
    side = np.stack([PR[1][:, 2] / SCALE[2], PR[2][:, 2] / SCALE[2], PR[1][:, 0] / SCALE[0], PR[2][:, 0] / SCALE[0]], -1); (np.clip(side, 0, 1) ** .5 * 255 + .5).astype("u1").tofile(OUT + "/probe_side.rgba8")
    # the pool: height of its bed, metres to stones and steps, metres to the shore, light of the lamps on it; 12 texels per metre
    bx = land.BOX; k = 12; wx, wz = int(bx[2] * k), int(bx[3] * k); X, Z = np.meshgrid(bx[0] + (np.arange(wx) + .5) / k, bx[1] + (np.arange(wz) + .5) / k); bed = land.bed(X, Z); post = np.full(X.shape, 9.0)
    for z in range(12, 16): post = np.minimum(post, np.hypot(X - 9.5, Z - z - .5) - .44)
    post = np.minimum(post, np.maximum(np.maximum(np.abs(X - 14) - 2.0, np.abs(Z - 11.5) - .64), -.3)); post = np.minimum(post, np.hypot(np.maximum(np.abs(X - 8) - .22, 0), np.maximum(np.abs(Z - 11.1) - .12, 0))); P = np.stack([X, 0 * X + WATER + .02, Z], -1).reshape(-1, 3); g = L.direct(P, np.repeat([[0, 1.0, 0]], len(P), 0), 0, 4)[:, 1].reshape(X.shape); gl = L.gather(P, np.repeat([[0, 1.0, 0]], len(P), 0), 24, 5)
    pm = np.stack([np.clip((bed - WATER) / 2.0 + .75, 0, 1), np.clip(post / 2 + .25, 0, 1), np.clip(land.pool(X, Z) / 4 + .5, 0, 1), np.clip(g / SCALE[2], 0, 1) ** .5], -1); (pm * 65535 + .5).astype("<u2").tofile(OUT + "/pool.rgba16"); say("pool", pm.reshape(-1, 4).min(0).round(2), pm.reshape(-1, 4).max(0).round(2))
    # buffers
    index = []; G = enc(G); TT = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1"); reach = np.arange(len(F))
    for i, k in enumerate(keys):
        mat, cast, _, size, spare = GROUPS[base(k)]; tag = k.split(".")[0] if "." in k else ""; draw = mat != "shade"; f = F[(own == i) & keep]
        if not len(f): continue
        if not draw: r = np.round(V[off[i]:off[i + 1]], 3); u, inv = np.unique(r, axis=0, return_inverse=True); f = inv.reshape(-1)[f - off[i]]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; f = f[np.unique(np.sort(f, 1), axis=0, return_index=True)[1]]; pos = u
        else: pos = V
        cen = pos[f].mean(1); ck = (np.floor(cen[:, 0] / size).astype(int) * 1000 + np.floor(cen[:, 2] / size).astype(int)) if size and not tag else np.zeros(len(f), int)
        for u in np.unique(ck):
            used_, inv = np.unique(f[ck == u], return_inverse=True); q = i4(inv.reshape(-1)); L0.tipsy(ip(q), len(q) // 3, len(used_), 24); order = np.unique(q, return_index=True)[1]; order = q[np.sort(order)]; back = np.zeros(len(used_), int); back[order] = np.arange(len(used_)); q = back[q]; used_ = used_[order]; name = k.replace(".", "_") + ("_%d" % (u + 900000) if size and not tag else ""); lo, hi = pos[used_].min(0), pos[used_].max(0)
            with open(os.path.join(OUT, name + ".bin"), "wb") as h:
                h.write(pos[used_].astype("<f4").tobytes())
                if draw: h.write(N[used_].astype("<f4").tobytes()); h.write(UV[used_].astype("<f4").tobytes()); h.write(TT[used_].tobytes()); h.write(G[used_].tobytes())
                h.write(q.astype("<i4").tobytes())
            wet = lo[0] < 30 and hi[0] > -10 and lo[2] < 27 and hi[2] > 4.5 and hi[1] > -.2 and base(k) in ("world", "leaf", "glaze", "flat", "cloth", "sprig", "town", "farleaf") or tag in ("gate", "wall_east") or base(k) == "town"
            index.append(dict(name=name, group=base(k), material=mat, cut=tag, verts=len(used_), tris=len(q) // 3, draw=int(draw), cast=int(cast), spare=int(spare), mirror=int(bool(wet and draw))))
    if "--skip-maps" not in sys.argv: maps(OUT); say("maps")
    json.dump(dict(meshes=index, floorlight=[nx, nz], probe=[px, pz], pool=[wx, wz]), open(OUT + "/index.json", "w")); r3 = lambda a: [round(float(v), 4) for v in a]; seats, stands = {}, {}
    for z in range(H):
        for x in range(W):
            if sym(x, z) in "~": continue
            dx, dz = world.STANDS.get((x, z), (.5, .5)); seats["%d,%d" % (x, z)] = r3(land.seat(x, z)); stands["%d,%d" % (x, z)] = r3((x + dx, land.foot(x + dx, z + dz), z + dz))
    json.dump(dict(suns={k: r3(v) for k, v in SUNS.items()}, scale=SCALE.tolist(), rect=[skin.X0, skin.Z0, skin.NX / skin.PX, skin.NZ / skin.PX], pool_rect=list(bx[:4]), level=WATER, seats=seats, stands=stands, lamps=[r3([*p, e, s]) + [cut] for p, e, s, cut in world.LAMPS], boxes=[[b[0]] + r3(b[1:]) for b in world.BOXES], cuts={k: dict(y=c["y"], floor=c["floor"], box=r3(c["box"])) for k, c in world.CUTS.items()}), open(OUT + "/stage.json", "w"), indent=1, ensure_ascii=False)
    tot = lambda t: sum(m["tris"] for m in index if t(m)); say("done", len(index), "meshes; drawn", tot(lambda m: m["draw"]), "shadow bodies", tot(lambda m: not m["draw"]), {k: tot(lambda m: m["group"] == k) for k in GROUPS})


if __name__ == "__main__": maps(sys.argv[1]) if "--only-maps" in sys.argv else main()
