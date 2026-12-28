"""Lights the bay once and for all three times of day. Four separate light channels are traced (rays.cpp) and stored:
   r sky and its bounces   g sunlight bounced off sand, walls and floors   b lanterns and lit windows   a the sea: how much water a spot looks at
The shader adds them up with the colours of the hour, so morning, noon and evening cost nothing at run time.
Usage: python bake.py <out_dir> [--fast] [--skip-maps | --only-maps]     needs NumPy, Pillow is not needed; g++ builds rays.so next to rays.cpp on the first run"""
import sys, os, json, time, subprocess, ctypes as C
import numpy as np
import world, skin, shore, plants
from kit import unit, KIND, GROUPS
from board import *

HERE = os.path.dirname(os.path.abspath(__file__)); SO = os.path.join(sys.argv[1] if len(sys.argv) > 1 else HERE, "rays.so")
SUN = unit(np.array([.40, -.66, .64])); SCALE = np.array([1.25, .40, 5.0, 1.0]); FP, IP = C.POINTER(C.c_float), C.POINTER(C.c_int)
f4 = lambda a: np.ascontiguousarray(a, "f4"); i4 = lambda a: np.ascontiguousarray(a, "i4"); fp = lambda a: a.ctypes.data_as(FP); ip = lambda a: a.ctypes.data_as(IP)
MIRRORED = ("world", "farcast", "leaf", "farleaf")          # groups the water shows


def lib():
    if not os.path.exists(SO) or os.path.getmtime(SO) < os.path.getmtime(HERE + "/rays.cpp"): subprocess.check_call(["g++", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-pthread", HERE + "/rays.cpp", "-o", SO])
    L = C.CDLL(SO); L.scene_new.restype = C.c_void_p; L.scene_new.argtypes = [FP, IP, FP, C.c_int]; L.first_hit.argtypes = [C.c_void_p, FP, FP, C.c_int, FP, IP]; L.direct.argtypes = [C.c_void_p, FP, FP, C.c_int, FP, FP, C.c_int, C.c_int, C.c_int, FP]
    L.gather.argtypes = [C.c_void_p, FP, FP, C.c_int, C.c_int, IP, FP, FP, C.c_int, C.c_int, FP]; return L


class Light:
    def __init__(self, V, F, open_, sea, lamps):
        self.L = lib(); self.V, self.F, self.sea, self.lamps = f4(V), i4(F), sea, f4(lamps); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; fn = unit(np.cross(c - a, b - a)); fn[sea:] = [0, 1, 0]; self.fn = f4(fn)
        self.solid = self.L.scene_new(fp(self.V), ip(self.F), fp(f4(open_[:sea])), sea); self.all = self.L.scene_new(fp(self.V), ip(self.F), fp(f4(open_)), len(F)); self.rad = f4(np.zeros((len(V), 3)))

    def direct(self, P, N, sr=4, lr=6):
        P, N = f4(P), f4(N); o = np.zeros((len(P), 2), "f4"); self.L.direct(self.solid, fp(P), fp(N), len(P), fp(f4(SUN)), fp(self.lamps), len(self.lamps), sr, lr, fp(o)); return o

    def gather(self, P, N, n, seed=1):
        P, N = f4(P), f4(N); o = np.zeros((len(P), 4), "f4"); self.L.gather(self.all, fp(P), fp(N), len(P), n, ip(self.F), fp(self.fn), fp(self.rad), self.sea, seed, fp(o)); return o

    def drop(self, O, far=.5):
        O = f4(O); D = f4(np.repeat([[0, -1.0, 0]], len(O), 0)); t = np.zeros(len(O), "f4"); i = np.zeros(len(O), "i4"); self.L.first_hit(self.solid, fp(O), fp(D), len(O), fp(t), ip(i)); return np.where(i >= 0, np.minimum(t, far), far)


def maps(OUT):
    A, B = skin.layers(); u8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype("u1"); u8(A).tofile(OUT + "/skin.rgba8"); u8(B).tofile(OUT + "/relief.rgba8"); fl, rel, _ = skin.floor(); u8(fl).tofile(OUT + "/floor.rgba8"); u8(rel).tofile(OUT + "/floor_relief.rgba8"); leaf = plants.sheet(); [u8(m).tofile(OUT + "/leaf_%d.rgba8" % i) for i, m in enumerate(leaf)]; u8(skin.noise()).tofile(OUT + "/noise.rgba8"); json.dump(dict(layers=len(A), leaf=[int(m.shape[0]) for m in leaf]), open(OUT + "/maps.json", "w"))


def by_water(v):
    """Does this piece stand near enough to open water to show up in it?"""
    lo, hi = v[:, [0, 2]].min(0) - 5, v[:, [0, 2]].max(0) + 5; X, Z = np.meshgrid(np.linspace(lo[0], hi[0], 24), np.linspace(lo[1], hi[1], 24)); return bool((shore.bed(X, Z) < -.5).mean() > .10 and lo[0] < 34)


def main():
    OUT = sys.argv[1]; fast = "--fast" in sys.argv; R1, R2 = (12, 32) if fast else (32, 160); os.makedirs(OUT, exist_ok=True); T0 = time.time(); say = lambda *a: print("[%5.1fs]" % (time.time() - T0), *a, flush=True)
    [os.remove(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".bin")]
    M = world.build(); parts = M.merged(); keys = sorted(parts); say("triangles", sum(len(parts[k][5]) for k in keys))
    V, N, UV, T, MK = (np.concatenate([parts[k][i] for k in keys]).astype(float) for i in range(5)); off = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, off)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)])
    cards = [i for i, k in enumerate(keys) if k in ("leaf", "farleaf", "sprig")]; kind = np.floor(UV[:, 0] / 64).astype(int); vown = np.searchsorted(off, np.arange(len(V)), side="right") - 1; kind[np.isin(vown, cards)] = -1
    # the boats float: bake them where they lie at 中潮
    VB = V.copy()
    for k, v in world.SLOTS.items():
        if v["floats"]: i = keys.index("slot_" + k); VB[off[i]:off[i + 1], 1] += TIDE[1] - .10
    # blockers: all solid things, cushions for the foliage that let a share of the light through, and the sea, which gives light back
    solid = ~np.isin(own, cards) & (kind[F[:, 0]] != KIND["glow"]); FS = F[solid]; open_ = [np.zeros(len(FS))]; VV, FF, o = [VB], [FS], len(VB); gt = []
    for v, f, op in M.ghosts: VV.append(v); FF.append(f + o); o += len(v); open_.append(np.full(len(f), op)); gt.append(len(v))
    sea = sum(len(f) for f in FF); w = TIDE[1]; VV.append(np.array([[-90, w, -110], [130, w, -110], [130, w, 90], [-90, w, 90]], float)); FF.append(np.array([[0, 1, 2], [0, 2, 3]]) + o); open_.append(np.zeros(2)); VV, FF, open_ = np.concatenate(VV), np.concatenate(FF), np.concatenate(open_); nv, extra = len(V), len(VV) - len(V)
    lamps = np.array([[*(np.asarray(f[0], float) + [0, TIDE[1] - .10 if len(f) > 4 else 0, 0]), *f[1:4]] for f in world.FIRES]); L = Light(VV, FF, open_, sea, lamps); say("scene", len(FF), "lamps", len(lamps), "ghosts", len(gt))
    lum = np.array([.3, .55, .15]); alb = np.clip(np.concatenate([(np.clip(T, 0, 1) ** 2.2 @ lum) * 1.6, np.full(sum(gt), .10), np.full(4, .05)]), 0, .62); AN = np.concatenate([N, np.repeat([[0, 1.0, 0]], extra, 0)]); em = np.concatenate([np.where(kind == KIND["glow"], MK, 0), np.zeros(extra)])
    D = L.direct(VV, AN); say("direct", D.mean(0).round(3)); base = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2], 1); L.rad = f4(base * alb[:, None]); G = L.gather(VV, AN, R1); say("bounce 1", G.mean(0).round(3)); L.rad = f4((base + G[:, :3]) * alb[:, None])
    far = np.isin(vown, [i for i, k in enumerate(keys) if k.startswith("far")]); G = np.zeros((nv, 4)); [G.__setitem__(m, L.gather(VB[m], N[m], n, 5)) for m, n in ((~far, R2), (far, R2 // 3))]; G[:, 2] += D[:nv, 1]; say("bounce 2", G.mean(0).round(3))
    enc = lambda g: (np.clip(g / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1")
    # floors: a light map seen from above, 27 texels per metre
    K = 2; nx, nz = skin.NX // K, skin.NZ // K; q = K / skin.PX; X, Z = np.meshgrid(skin.X0 + (np.arange(nx) + .5) * q, skin.Z0 + (np.arange(nz) + .5) * q); top = shore.bed(X, Z)
    for z in range(H):
        for x in range(W):
            if sym(x, z) in "123SFcCeEkKv": top[(np.floor(X) == x) & (np.floor(Z) == z)] = levels(x, z)[-1]
    O = np.stack([X, top + .16, Z], -1).reshape(-1, 3); P = O - np.outer(np.minimum(L.drop(O), .5), [0, 1, 0]); up = np.repeat([[0, 1.0, 0]], len(P), 0); Lm = L.gather(P, up, 24 if fast else 128, 9); Lm[:, 2] += L.direct(P, up, 1, 8)[:, 1]; say("floor map", Lm.mean(0).round(3), "p99", np.percentile(Lm, 99, 0).round(2)); enc(Lm).tofile(OUT + "/floorlight.rgba8")
    # the light of the lanterns on the open water, three texels per metre
    r = skin.SEA; wx, wz = int(r["w"] * 3), int(r["h"] * 3); X, Z = np.meshgrid(r["x0"] + (np.arange(wx) + .5) / 3, r["z0"] + (np.arange(wz) + .5) / 3); P = np.stack([X, 0 * X + TIDE[1] + .02, Z], -1).reshape(-1, 3); g = L.direct(P, np.repeat([[0, 1.0, 0]], len(P), 0), 1, 6)[:, 1]; (np.clip(np.repeat(g[:, None], 4, 1) / SCALE[2], 0, 1) ** .5 * 255 + .5).astype("u1").tofile(OUT + "/sealight.rgba8")
    # people: light at chest height, whole and from the left and the right of the screen
    px, pz = int(round(skin.NX / skin.PX * 4)), int(round(skin.NZ / skin.PX * 4)); gx, gz = np.meshgrid(skin.X0 + (np.arange(px) + .5) / 4, skin.Z0 + (np.arange(pz) + .5) / 4); inside = lambda x, z: 0 <= x < W and 0 <= z < H
    tp = np.array([(shore.foot(x, z) if sym(int(x), int(z)) not in "HS~" else (level(int(x), int(z)) if sym(int(x), int(z)) == "S" else max(float(shore.bed(x, z)), TIDE[1]))) if inside(x, z) else max(float(shore.bed(x, z)), TIDE[1]) for x, z in zip(gx.ravel(), gz.ravel())]); c = np.stack([gx.ravel(), tp + .55, gz.ravel()], -1)
    cam = unit(np.array([-.5 * .83, .56, .866 * .83])); right = np.array([.866, 0, .5]); PR = []
    for n in (cam, unit(cam * .45 - right), unit(cam * .45 + right)): nn = np.repeat(n[None], len(c), 0); g = L.gather(c, nn, 48 if fast else 192, 3); g[:, 2] += L.direct(c, nn, 1, 8)[:, 1]; PR.append(g)
    shut = np.array([sym(int(np.floor(x)), int(np.floor(z))) in "SH" if inside(x, z) else False for x, z in zip(gx.ravel(), gz.ravel())]); good = np.nonzero(~shut)[0]; Q = np.stack([gx.ravel(), gz.ravel()], 1); near = np.arange(len(Q)); near[shut] = good[np.argmin(((Q[shut][:, None] - Q[good][None]) ** 2).sum(-1), 1)]; PR = [p[near] for p in PR]; enc(PR[0]).tofile(OUT + "/probe_all.rgba8")
    side = np.stack([PR[1][:, 2] / SCALE[2], PR[2][:, 2] / SCALE[2], PR[1][:, 0] / SCALE[0], PR[2][:, 0] / SCALE[0]], -1); (np.clip(side, 0, 1) ** .5 * 255 + .5).astype("u1").tofile(OUT + "/probe_side.rgba8")
    # buffers
    index = []; origin = {"slot_" + k: v["origin"] for k, v in world.SLOTS.items()}; G = enc(G); TT = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1")
    for i, k in enumerate(keys):
        o = off[i]; f = parts[k][5]; draw, cast, size = GROUPS.get(k, (1, 1, 0)); cen = V[f + o].mean(1); ck = (np.floor(cen[:, 0] / size).astype(int) * 1000 + np.floor(cen[:, 2] / size).astype(int)) if size else np.zeros(len(f), int); og = np.asarray(origin.get(k, (0, 0, 0)), float)
        for u in np.unique(ck):
            used, inv = np.unique(f[ck == u], return_inverse=True); used = used + o; name = k + ("_%d" % (u + 90000) if size else "")
            with open(os.path.join(OUT, name + ".bin"), "wb") as h: h.write((V[used] - og).astype("<f4").tobytes()); h.write(N[used].astype("<f4").tobytes()); h.write(UV[used].astype("<f4").tobytes()); h.write(TT[used].tobytes()); h.write(G[used].tobytes()); h.write(inv.reshape(-1).astype("<i4").tobytes())
            index.append(dict(name=name, group=k, verts=len(used), tris=int((ck == u).sum()), draw=draw, cast=cast, mirror=int(k in MIRRORED and by_water(V[used]))))
    if "--skip-maps" not in sys.argv: maps(OUT); say("maps")
    se, sx, sz = skin.sea(world.ROUND); se.tofile(OUT + "/sea.rgbah"); json.dump(dict(meshes=index, floor=[skin.NX, skin.NZ], floorlight=[nx, nz], probe=[px, pz], sea=[sx, sz], sealight=[wx, wz]), open(OUT + "/index.json", "w")); r3 = lambda a: [round(float(v), 4) for v in a]; seats, stands = {}, {}
    for z in range(H):
        for x in range(W):
            s = sym(x, z)
            if s in "~HS": continue
            dx, dz = world.STANDS.get((x, z), (.5, .5)); seats["%d,%d" % (x, z)] = r3(shore.seat(x, z)); stands["%d,%d" % (x, z)] = r3((x + dx, shore.foot(x + dx, z + dz), z + dz))
    json.dump(dict(sun_dir=r3(SUN), scale=SCALE.tolist(), rect=[skin.X0, skin.Z0, skin.NX / skin.PX, skin.NZ / skin.PX], sea_rect=[skin.SEA[k] for k in ("x0", "z0", "w", "h")], tide=TIDE, bar=BAR, flat=FLAT, seats=seats, stands=stands, lamps=[r3(list(p) + [e, s, float(q)]) for p, e, s, q in world.LAMPS], boxes=[r3(b) for b in world.BOXES], slots=world.SLOTS), open(OUT + "/stage.json", "w"), indent=1, ensure_ascii=False)
    say("done", len(index), "meshes")


if __name__ == "__main__": maps(sys.argv[1]) if "--only-maps" in sys.argv else main()
