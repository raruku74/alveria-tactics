"""Lights the bay once and for all three times of day. Four separate light channels are traced (Embree) and stored:
   r sky and its bounces   g sunlight bounced off sand, walls and floors   b lanterns and lit windows   a the sea: how much water a spot looks at
The shader adds them up with the colours of the hour, so morning, noon and evening cost nothing at run time.
Usage: python bake.py <out_dir> [--fast]          the bay, its light maps and everything else
       python bake.py <out_dir> --calm [--fast]   only the calm version of the ground and the walls for the far view (run it after the first)"""
import sys, os, json, time
import numpy as np
from multiprocessing import get_context
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
import world, paint, shore
from mason import unit, KIND
from board import *

SUN = unit(np.array([.40, -.66, .64]))
SCALE = np.array([1.25, .40, 5.0, 1.0])
S = {}


def hemi(n):
    i = np.arange(n) + .5; ph = i * np.pi * (1 + 5 ** .5); c = np.sqrt(1 - i / n); s = np.sqrt(1 - c * c)
    return np.stack([np.cos(ph) * s, np.sin(ph) * s, c], -1)


def basis(N, r):
    up = np.where(np.abs(N[:, 1:2]) < .9, [[0, 1.0, 0]], [[1.0, 0, 0]]); T = unit(np.cross(up, N)); B = np.cross(N, T); a = r.uniform(0, 6.2832, len(N)); c, s = np.cos(a)[:, None], np.sin(a)[:, None]
    return T * c + B * s, B * c - T * s


def shadow(O, D, far=None, scene="solid"):
    d = D if far is None else D * far[:, None]
    if far is not None: return S[scene].run(O.astype("f4"), d.astype("f4"), np.full(len(O), .985, "f4"), query="DISTANCE") >= .984
    return S[scene].run(O.astype("f4"), D.astype("f4"), query="INTERSECT") < 0


def direct(job):
    P, N, seed = job; r = np.random.default_rng(seed); O = P + N * .02; out = np.zeros((len(P), 2))
    nl = np.clip(-(N @ SUN), 0, 1); m = nl > .01
    if m.any(): out[m, 0] = nl[m] * shadow(O[m], np.repeat(-SUN[None], m.sum(), 0))
    for p, e, reach, size in S["fires"]:
        q = p - P; d = np.linalg.norm(q, axis=1); w = np.clip((N * q).sum(1) / np.maximum(d, .05) * .92 + .08, 0, 1) * (np.clip(1 - (d / reach) ** 4, 0, 1) ** 2) * e / (.30 + d * d * .62); k = np.nonzero(w > .004)[0]
        if len(k) == 0: continue
        v = np.zeros(len(k)); ns = 3 if size > .05 else 1
        for _ in range(ns): t = p + r.normal(0, size, (len(k), 3)); u = t - O[k]; l = np.linalg.norm(u, axis=1); v += shadow(O[k], unit(u), np.maximum(l - .20, .02))
        out[k, 1] += w[k] * v / ns
    return out


def sky(D):
    y = D[:, 1]; return np.where(y > 0, .62 + .55 * y, .20 + .25 * np.clip(1 + y * 3, 0, 1))


def gather(job):
    P, N, n, seed = job; r = np.random.default_rng(seed); T, B = basis(N, r); O = (P + N * .025).astype("f4"); out = np.zeros((len(P), 4)); tri, rad, fn, sea = S["tri"], S["rad"], S["fn"], S["sea"]
    for h in hemi(n):
        D = T * h[0] + B * h[1] + N * h[2]; q = S["scene"].run(O, D.astype("f4"), output=1); i = q["primID"]; hit = i >= 0; wet = hit & (i >= sea); up = wet & (D[:, 1] > 0)
        out[~hit, 0] += sky(D[~hit]); out[up, 0] += sky(D[up]) * .9; dn = wet & ~up; out[dn, 0] += .30; out[dn, 3] += 1.0; hit &= ~wet
        k = np.nonzero(hit)[0]; i = i[k]; front = (fn[i] * D[k]).sum(1) < 0; k, i = k[front], i[front]; u, v = q["u"][k][:, None], q["v"][k][:, None]; f = tri[i]
        out[k, :3] += rad[f[:, 0]] * (1 - u - v) + rad[f[:, 1]] * u + rad[f[:, 2]] * v
    return out / n


def run(pool, fn, args, n=9000):
    J = []; m = len(args[0])
    for a in range(0, m, n): J.append(tuple(x[a:a + n] if isinstance(x, np.ndarray) else x for x in args) + (len(J),))
    return np.concatenate(pool.map(fn, J, chunksize=1))


def scene(key, V, F): s = rs.EmbreeScene(); S[key + "_mesh"] = TriangleMesh(s, V[F].astype("f4")); S[key] = s


def own_v(parts, off, n): return np.searchsorted(off, np.arange(n), side="right") - 1


def calm_meshes(OUT, keys, parts, off, V, N, UV, T, MK, G, say):
    G = (np.clip(G / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1"); index = []; Tt = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1")
    for i, k in enumerate(keys):
        if k not in ("world", "far"): continue
        o = off[i]; f = parts[k][5]; cen = V[f + o].mean(1); ck = np.floor(cen[:, 0] / 14).astype(int) * 1000 + np.floor(cen[:, 2] / 14).astype(int)
        for u in np.unique(ck):
            used, inv = np.unique(f[ck == u], return_inverse=True); used = used + o; name = "calm_%s_%d" % (k, u + 90000)
            with open(os.path.join(OUT, name + ".bin"), "wb") as h: h.write(V[used].astype("<f4").tobytes()); h.write(N[used].astype("<f4").tobytes()); h.write(UV[used].astype("<f4").tobytes()); h.write(Tt[used].tobytes()); h.write(G[used].tobytes()); h.write(inv.reshape(-1).astype("<i4").tobytes())
            index.append(dict(name=name, group="calm", verts=len(used), tris=int((ck == u).sum())))
    json.dump(index, open(OUT + "/index_calm.json", "w")); say("done", len(index), "calm meshes", sum(m["tris"] for m in index), "triangles")


def main():
    OUT = sys.argv[1]; fast, calm = "--fast" in sys.argv, "--calm" in sys.argv; R1, R2 = (12, 24) if fast else (32, 128); os.makedirs(OUT, exist_ok=True); T0 = time.time(); say = lambda *a: print("[%5.1fs]" % (time.time() - T0), *a, flush=True)
    [os.remove(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".bin") and f.startswith("calm_") == calm]
    M = world.build(calm); parts = M.merged(); keys = sorted(parts); say("triangles", sum(len(parts[k][5]) for k in keys))
    V = np.concatenate([parts[k][0] for k in keys]).astype(float); N = np.concatenate([parts[k][1] for k in keys]).astype(float); UV = np.concatenate([parts[k][2] for k in keys]); T = np.concatenate([parts[k][3] for k in keys]); MK = np.concatenate([parts[k][4] for k in keys])
    off = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, off)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kind = np.floor(UV[:, 0] / 64).astype(int)
    # the boats float: bake them where they lie at 中潮
    lift = np.zeros(len(V))
    for k, v in world.SLOTS.items():
        if v["floats"]: i = keys.index("slot_" + k); lift[off[i]:off[i + 1]] = TIDE[1] - .10
    VB = V.copy(); VB[:, 1] += lift
    # blockers: all solid things, cushions of foliage as plain bodies, and the sea, which gives light back
    sv, sf, st, sk = M.shadow(); leafy = np.isin(sk[sf[:, 0]], [KIND["leaf"], KIND["bloom"]]); kf = kind[F[:, 0]]
    solid = ~np.isin(kf, [KIND["glow"], KIND["leaf"], KIND["bloom"]]); nv, ns = len(V), len(sv); w = TIDE[1]; wq = np.array([[-60, w, -60], [90, w, -60], [90, w, 90], [-60, w, 90]], float)
    VV = np.concatenate([VB, sv, wq]); FS = np.concatenate([F[solid], sf[leafy] + nv]); FF = np.concatenate([FS, np.array([[0, 1, 2], [0, 2, 3]]) + nv + ns]); S["sea"] = len(FS); a, b, c = VV[FF[:, 0]], VV[FF[:, 1]], VV[FF[:, 2]]; fn = unit(np.cross(c - a, b - a)); fn[-2:] = [0, 1, 0]
    scene("scene", VV, FF); scene("solid", VV, FS); S["tri"], S["fn"] = FF, fn
    S["fires"] = [(np.asarray(p, float) + [0, TIDE[1] - .10 if e == .7 else 0, 0], e, r, .16 if k == "window" else .05) for k, p, e, r in world.FIRES]
    lum = np.array([.3, .55, .15]); alb = np.concatenate([(T ** 2.2 @ lum) * 1.7, (st ** 2.2 @ lum) * 1.5, np.full(4, .05)]); alb = np.clip(alb, 0, .62); ctx = get_context("fork")
    AN = np.concatenate([N, np.repeat([[0, 1.0, 0]], ns + 4, 0)])
    with ctx.Pool(4) as pool: D = run(pool, direct, (VV, AN))
    say("direct", D.mean(0).round(3)); em = np.concatenate([np.where(kind == KIND["glow"], MK, 0), np.zeros(ns + 4)]); base = np.stack([0 * alb, D[:, 0], D[:, 1] + em * 1.2], 1); S["rad"] = base * alb[:, None]
    with ctx.Pool(4) as pool: G1 = run(pool, gather, (VV, AN, R1))
    say("bounce 1", G1.mean(0).round(3)); S["rad"] = (base + G1[:, :3]) * alb[:, None]
    with ctx.Pool(4) as pool:
        pick = np.isin(own_v(parts, off, nv), [i for i, k in enumerate(keys) if k in ("world", "far")]) if calm else np.ones(nv, bool)
        G = np.zeros((nv, 4)); G[pick] = run(pool, gather, (VB[pick], N[pick], R2)); say("bounce 2", G.mean(0).round(3)); G[:, 2] += D[:nv, 1]
        if calm: calm_meshes(OUT, keys, parts, off, V, N, UV, T, MK, G, say); return
        # what the water mirrors: the plain bodies near the shore with flat faces, and the paper of the lanterns
        cen = sv[sf].mean(1); near = (cen[:, 0] > -9) & (cen[:, 0] < 33) & (cen[:, 2] > -18) & (cen[:, 2] < 21) & (sv[sf][:, :, 1].max(1) > -.5); mf = sf[near]; mv = sv[mf].reshape(-1, 3).astype(float); fnm = np.cross(mv[2::3] - mv[0::3], mv[1::3] - mv[0::3]); out_ = np.repeat(unit(fnm), 3, 0); mt, mk = st[mf].reshape(-1, 3), sk[mf].reshape(-1)
        cent = mv.reshape(-1, 3, 3).mean(1); Gm = run(pool, gather, (mv, out_, 24)); Gm[:, 2] += run(pool, direct, (mv, out_))[:, 1]; say("mirror bodies", len(mf))
        # floors: a light map seen from above, 40 texels per metre
        PXL = paint.PX; X, Z = np.meshgrid(paint.X0 + (np.arange(paint.NX) + .5) / PXL, paint.Z0 + (np.arange(paint.NZ) + .5) / PXL); top = shore.bed(X, Z)
        for z in range(H):
            for x in range(W):
                s = sym(x, z); m = (np.floor(X) == x) & (np.floor(Z) == z)
                if s in "123SFcCeEkKv": top[m] = levels(x, z)[-1]
        O = np.stack([X, top + .16, Z], -1).reshape(-1, 3); q = S["solid"].run(O.astype("f4"), np.repeat([[0, -1.0, 0]], len(O), 0).astype("f4"), output=1); hy = np.where(q["primID"] >= 0, np.minimum(q["tfar"], .5), .16); P = O - np.outer(hy, [0, 1, 0]); Nf = np.repeat([[0, 1.0, 0]], len(P), 0)
        Lm = run(pool, gather, (P, Nf, 24 if fast else 72), 20000); Lm[:, 2] += run(pool, direct, (P, Nf), 20000)[:, 1]; say("floor map", Lm.mean(0).round(3))
        # people: light at chest height, whole and from the left and the right of the screen
        nx, nz = paint.NX // 10, paint.NZ // 10; gx, gz = np.meshgrid(paint.X0 + (np.arange(nx) + .5) / 4, paint.Z0 + (np.arange(nz) + .5) / 4); tp = np.array([shore.foot(x, z) if 0 <= x < W and 0 <= z < H and sym(int(x), int(z)) not in "HS~" else (level(int(x), int(z)) if 0 <= x < W and 0 <= z < H and sym(int(x), int(z)) == "S" else max(float(shore.bed(x, z)), TIDE[1])) for x, z in zip(gx.ravel(), gz.ravel())]); C = np.stack([gx.ravel(), tp + .62, gz.ravel()], -1)
        cam = unit(np.array([-.5 * .81, .588, .866 * .81])); right = np.array([.866, 0, .5]); PR = []
        for n in (cam, unit(cam * .45 - right), unit(cam * .45 + right)): nn = np.repeat(n[None], len(C), 0); g = run(pool, gather, (C, nn, 32 if fast else 96), 3000); g[:, 2] += run(pool, direct, (C, nn), 3000)[:, 1]; PR.append(g)
    from scipy.ndimage import distance_transform_edt
    shut = np.array([sym(int(np.floor(x)), int(np.floor(z))) in "SH" for x, z in zip(gx.ravel(), gz.ravel())]).reshape(gx.shape); near_ = distance_transform_edt(shut, return_distances=False, return_indices=True); PR = [p.reshape(*gx.shape, 4)[near_[0], near_[1]].reshape(-1, 4) for p in PR]
    enc = lambda g: (np.clip(g / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1")
    say("max", Lm.max(0).round(2), "p99", np.percentile(Lm, 99, 0).round(2)); enc(Lm).tofile(OUT + "/floorlight.rgba8"); enc(PR[0]).tofile(OUT + "/probe_all.rgba8")
    side = np.stack([PR[1][:, 2] / SCALE[2], PR[2][:, 2] / SCALE[2], PR[1][:, 0] / SCALE[0], PR[2][:, 0] / SCALE[0]], -1); (np.clip(side, 0, 1) ** .5 * 255 + .5).astype("u1").tofile(OUT + "/probe_side.rgba8")
    # buffers
    index = []; origin = {"slot_" + k: v["origin"] for k, v in world.SLOTS.items()}; G = enc(G); Tt = lambda t, m: (np.concatenate([np.clip(t, 0, 1), np.clip(m, 0, 1)[:, None]], 1) * 255 + .5).astype("u1"); TT = Tt(T, MK)
    def write(name, group, v, n, uv, t, g, f, og=(0, 0, 0)):
        with open(os.path.join(OUT, name + ".bin"), "wb") as h: h.write((v - np.asarray(og, float)).astype("<f4").tobytes()); h.write(n.astype("<f4").tobytes()); h.write(uv.astype("<f4").tobytes()); h.write(t.tobytes()); h.write(g.tobytes()); h.write(f.reshape(-1).astype("<i4").tobytes())
        index.append(dict(name=name, group=group, verts=len(v), tris=len(f)))
    for i, k in enumerate(keys):
        o = off[i]; f = parts[k][5]; cen = V[f + o].mean(1); size = {"world": 7.0, "far": 14.0, "detail": 12.0}.get(k); ck = (np.floor(cen[:, 0] / size).astype(int) * 1000 + np.floor(cen[:, 2] / size).astype(int)) if size else np.zeros(len(f), int)
        for u in np.unique(ck): used, inv = np.unique(f[ck == u], return_inverse=True); used = used + o; write(k + ("_%d" % (u + 90000) if size else ""), k, V[used], N[used], UV[used], TT[used], G[used], inv.reshape(-1, 3), origin.get(k, (0, 0, 0)))
    gl = [i for i, k in enumerate(keys) if k in ("world", "far")]; gf = np.concatenate([parts[keys[i]][5][kind[parts[keys[i]][5][:, 0] + off[i]] == KIND["glow"]] + off[i] for i in gl]); used, inv = np.unique(gf, return_inverse=True)
    uvm = np.stack([mk * 64 + 1.0 + (mv[:, 0] + mv[:, 2]) % 6.0, mv[:, 1] % 6.0], 1); write("mirror", "mirror", np.concatenate([mv, V[used]]), np.concatenate([out_, N[used]]), np.concatenate([uvm, UV[used]]), np.concatenate([Tt(mt, np.full(len(mt), .2)), TT[used]]), np.concatenate([enc(Gm), G[used]]), np.concatenate([np.arange(len(mv)).reshape(-1, 3), inv.reshape(-1, 3) + len(mv)]))
    cen = sv[sf].mean(1); ck = np.floor(cen[:, 0] / 16).astype(int) * 1000 + np.floor(cen[:, 2] / 16).astype(int); say("shadow bodies", len(sf), "triangles")
    for u in np.unique(ck):
        used, inv = np.unique(sf[ck == u], return_inverse=True); name = "shade_%d" % (u + 90000)
        with open(os.path.join(OUT, name + ".bin"), "wb") as h: h.write(sv[used].astype("<f4").tobytes()); h.write(inv.reshape(-1).astype("<i4").tobytes())
        index.append(dict(name=name, group="shade", verts=len(used), tris=int((ck == u).sum())))
    g = paint.layers(); (np.clip(g, 0, 1) * 255 + .5).astype("u1").tofile(OUT + "/grain.rgba8"); fl, rect = paint.floor(); (np.clip(fl, 0, 1) * 255 + .5).astype("u1").tofile(OUT + "/floor.rgba8"); se, sx, sz = paint.sea(world.ROUND); se.tofile(OUT + "/sea.rgbah")
    json.dump(dict(meshes=index, layers=len(g), floor=[paint.NX, paint.NZ], probe=[nx, nz], sea=[sx, sz]), open(OUT + "/index.json", "w")); r3 = lambda a: [round(float(v), 4) for v in a]
    seats, stands = {}, {}
    for z in range(H):
        for x in range(W):
            s = sym(x, z)
            if s in "~HS": continue
            dx, dz = world.STANDS.get((x, z), (.5, .5)); seats["%d,%d" % (x, z)] = r3(shore.seat(x, z)); stands["%d,%d" % (x, z)] = r3((x + dx, shore.foot(x + dx, z + dz), z + dz))
    json.dump(dict(sun_dir=r3(SUN), scale=SCALE.tolist(), rect=[rect["x0"], rect["z0"], rect["w"], rect["h"]], sea_rect=[paint.SEA[k] for k in ("x0", "z0", "w", "h")], tide=TIDE, bar=BAR, flat=FLAT, seats=seats, stands=stands, lamps=[r3(list(p) + [e]) for p, e in world.LAMPS], boxes=[r3(b) for b in world.BOXES], slots=world.SLOTS), open(OUT + "/stage.json", "w"), indent=1, ensure_ascii=False)
    say("done", len(index), "meshes")


if __name__ == "__main__": main()
