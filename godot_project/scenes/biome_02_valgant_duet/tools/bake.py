"""Lights the fortress once and for all three times of day. Four separate light channels are traced (Embree) and stored:
   r sky and its bounces   g sunlight bounced off walls and floors   b fires, windows, furnace   a the molten iron
The shader adds them up with the colours of the hour, so day, dusk, night and the pour cost nothing at run time.
Usage: python bake.py <out_dir> [--fast]"""
from scipy.ndimage import distance_transform_edt
import sys, os, json, time
import numpy as np
from multiprocessing import get_context
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
import world, paint
from mason import unit, KIND
from board import W, H, E, sym, slope

SUN = unit(np.array([.45, -.62, .64]))
SCALE = np.array([1.25, .30, 5.0, 7.0])
S = {}


def hemi(n):
    i = np.arange(n) + .5; ph = i * np.pi * (1 + 5 ** .5); c = np.sqrt(1 - i / n); s = np.sqrt(1 - c * c)
    return np.stack([np.cos(ph) * s, np.sin(ph) * s, c], -1)


def basis(N, r):
    up = np.where(np.abs(N[:, 1:2]) < .9, [[0, 1.0, 0]], [[1.0, 0, 0]]); T = unit(np.cross(up, N)); B = np.cross(N, T); a = r.uniform(0, 6.2832, len(N)); c, s = np.cos(a)[:, None], np.sin(a)[:, None]
    return T * c + B * s, B * c - T * s


def shadow(O, D, far=None):
    d = D if far is None else D * far[:, None]                     # with far: the segment only (t < 1)
    r = S["scene"].run(O.astype("f4"), d.astype("f4"), None if far is None else np.full(len(O), .985, "f4"), query="DISTANCE") if far is not None else None
    if far is not None: return r >= .984
    return S["scene"].run(O.astype("f4"), D.astype("f4"), query="INTERSECT") < 0


def direct(job):
    P, N, seed = job; r = np.random.default_rng(seed); O = P + N * .02; out = np.zeros((len(P), 3))
    nl = np.clip(-(N @ SUN), 0, 1); m = nl > .01
    if m.any(): out[m, 0] = nl[m] * shadow(O[m], np.repeat(-SUN[None], m.sum(), 0))
    for ch, L in ((1, S["fires"]), (2, S["pour"])):
        for p, e, reach, size in L:
            q = p - P; d = np.linalg.norm(q, axis=1); w = np.clip((N * q).sum(1) / np.maximum(d, .05) * .92 + .08, 0, 1) * (np.clip(1 - (d / reach) ** 4, 0, 1) ** 2) * e / (.30 + d * d * .62); k = np.nonzero(w > .004)[0]
            if len(k) == 0: continue
            v = np.zeros(len(k)); ns = 3 if size > .05 else 1
            for _ in range(ns): t = p + r.normal(0, size, (len(k), 3)); u = t - O[k]; l = np.linalg.norm(u, axis=1); v += shadow(O[k], unit(u), np.maximum(l - .06, .02))
            out[k, ch] += w[k] * v / ns
    return out


def sky(D):
    y = D[:, 1]; return np.where(y > 0, .62 + .55 * y, .20 + .25 * np.clip(1 + y * 3, 0, 1))


def gather(job):
    P, N, n, seed = job; r = np.random.default_rng(seed); T, B = basis(N, r); O = (P + N * .025).astype("f4"); out = np.zeros((len(P), 4)); tri, rad, fn = S["tri"], S["rad"], S["fn"]
    for h in hemi(n):
        D = T * h[0] + B * h[1] + N * h[2]; q = S["scene"].run(O, D.astype("f4"), output=1); i = q["primID"]; hit = i >= 0
        out[~hit, 0] += sky(D[~hit])
        k = np.nonzero(hit)[0]; i = i[k]; front = (fn[i] * D[k]).sum(1) < 0; k, i = k[front], i[front]; u, v = q["u"][k][:, None], q["v"][k][:, None]; f = tri[i]
        out[k] += rad[f[:, 0]] * (1 - u - v) + rad[f[:, 1]] * u + rad[f[:, 2]] * v
    return out / n


def run(pool, fn, args, n=9000):
    J = []; m = len(args[0])
    for a in range(0, m, n): J.append(tuple(x[a:a + n] if isinstance(x, np.ndarray) else x for x in args) + (len(J),))
    return np.concatenate(pool.map(fn, J, chunksize=1))


def main():
    OUT = sys.argv[1]; fast = "--fast" in sys.argv; R1, R2 = (12, 24) if fast else (32, 128); os.makedirs(OUT, exist_ok=True); T0 = time.time(); say = lambda *a: print("[%5.1fs]" % (time.time() - T0), *a, flush=True)
    M = world.build(); parts = M.merged(); keys = sorted(parts); say("triangles", sum(len(parts[k][5]) for k in keys))
    V = np.concatenate([parts[k][0] for k in keys]).astype(float); N = np.concatenate([parts[k][1] for k in keys]).astype(float); UV = np.concatenate([parts[k][2] for k in keys]); T = np.concatenate([parts[k][3] for k in keys]); MK = np.concatenate([parts[k][4] for k in keys])
    off = np.cumsum([0] + [len(parts[k][0]) for k in keys]); F = np.concatenate([parts[k][5] + o for k, o in zip(keys, off)]); own = np.concatenate([np.full(len(parts[k][5]), i) for i, k in enumerate(keys)]); kind = np.floor(UV[:, 0] / 64).astype(int)
    # blockers: everything but the moving parts and the light sources themselves; plus the water, which gives light back
    solid = ~np.isin(own, [keys.index(k) for k in ("bridge", "winch", "flywheel")]) & (kind[F[:, 0]] != KIND["glow"]) & (kind[F[:, 0]] != KIND["leaf"])
    wq = np.array([[-40, world.WATER, -40], [60, world.WATER, -40], [60, world.WATER, 60], [-40, world.WATER, 60]], float); nv = len(V); FF = np.concatenate([F[solid], np.array([[0, 1, 2], [0, 2, 3]]) + nv]); VV = np.concatenate([V, wq])
    a, b, c = VV[FF[:, 0]], VV[FF[:, 1]], VV[FF[:, 2]]; fn = unit(np.cross(c - a, b - a)); fn[-2:] = [0, 1, 0]
    S["scene"] = rs.EmbreeScene(); S["mesh"] = TriangleMesh(S["scene"], VV[FF].astype("f4")); S["tri"], S["fn"] = FF, fn
    S["fires"] = [(np.asarray(p, float), e * {"mouth": 1.35, "throat": 1.0, "window": .8}.get(k, 1.0), r, {"mouth": .20, "throat": .25, "window": .2}.get(k, .05)) for k, p, e, r in world.FIRES]
    L = np.array(world.POUR, float); seg = np.linalg.norm(np.diff(L, axis=0), axis=1); s = np.concatenate([[0], np.cumsum(seg)]); t = np.arange(.3, s[-1], .42); pl = np.stack([np.interp(t, s, L[:, i]) for i in range(3)], 1) + [0, .12, 0]
    lip = np.array(world.PIVOTS["lip"]); S["pour"] = [(p, .62, 6.0, .12) for p in pl] + [(np.array([11.52, E + .20, 16.5]), 1.0, 5.0, .15), (np.array([14.75, E + .45, 13.5]), 2.0, 9.0, .2)] + [(lip + [0, .12, -.4], .7, 4.5, .06), (lip + [0, -.3, .34], .8, 5.0, .06), (lip + [0, -.9, .48], .8, 5.0, .06), (lip + [0, -1.55, .60], 1.3, 5.5, .10)]
    alb = (np.concatenate([T, [[.10, .13, .14]] * 4]) ** 2.2 @ [.3, .55, .15]) * 1.7; alb = np.clip(alb, 0, .62); alb = np.concatenate([alb]); ctx = get_context("fork"); S["rad"] = None
    with ctx.Pool(4) as pool: D = run(pool, direct, (V, N))
    Dw = np.zeros((4, 3)); Dw[:, 0] = .5; D = np.concatenate([D, Dw]); say("direct", D.mean(0).round(3))
    # emissive surfaces give off light of their own in the fire channel
    em = np.where(kind == KIND["glow"], MK, 0); base = np.stack([0 * alb, D[:, 0], D[:, 1], D[:, 2]], 1); S["rad"] = (base * alb[:, None])
    with ctx.Pool(4) as pool: G1 = run(pool, gather, (V, N, R1))
    G1 = np.concatenate([G1, np.tile([.9, .1, 0, 0], (4, 1))]); say("bounce 1", G1.mean(0).round(3)); S["rad"] = (base + G1) * alb[:, None]
    with ctx.Pool(4) as pool:
        G = run(pool, gather, (V, N, R2)); say("bounce 2", G.mean(0).round(3)); G[:, 2:] += D[:nv, 1:]
        # the bridge again, standing up in front of the gate
        i = keys.index("bridge"); sl = slice(off[i], off[i + 1]); pv = np.array(world.PIVOTS["bridge"]); rot = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); rot = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)
        Vu, Nu = (V[sl] - pv) @ rot.T + pv, N[sl] @ rot.T; up = run(pool, gather, (Vu, Nu, R2)); up[:, 2:] += run(pool, direct, (Vu, Nu))[:, 1:]
        # floors: a light map seen from above, 40 texels per metre
        PXL = 40; X, Z = np.meshgrid(paint.X0 + (np.arange(paint.NX) + .5) / PXL, paint.Z0 + (np.arange(paint.NZ) + .5) / PXL); top = np.zeros_like(X)
        for z in range(H + 1):
            for x in range(-1, W + 1): m = (np.floor(X) == x) & (np.floor(Z) == z); top[m] = max(slope(x, z)) if sym(x, z) not in " #TKEHG~" else (E if z in (16,) else 0 if z > 17 else slope(x, max(z - 1, 0))[0])
        O = np.stack([X, top + .16, Z], -1).reshape(-1, 3); q = S["scene"].run(O.astype("f4"), np.repeat([[0, -1.0, 0]], len(O), 0).astype("f4"), output=1); hy = np.where(q["primID"] >= 0, np.minimum(q["tfar"], .5), .16); P = O - np.outer(hy, [0, 1, 0]); Nf = np.repeat([[0, 1.0, 0]], len(P), 0)
        Lm = run(pool, gather, (P, Nf, 24 if fast else 72), 20000); Lm[:, 2:] += run(pool, direct, (P, Nf), 20000)[:, 1:]; say("floor map", Lm.mean(0).round(3))
        # people: light at chest height, whole and from the left and the right of the screen
        gx, gz = np.meshgrid(paint.X0 + (np.arange(88) + .5) / 4, paint.Z0 + (np.arange(108) + .5) / 4); tp = np.array([(sum(slope(int(np.floor(x)), int(np.floor(z)))) / 2 if sym(int(np.floor(x)), int(np.floor(z))) not in " #TKEHG" else top[min(int(z * 40), 1079), min(int((x + 1) * 40), 879)]) for x, z in zip(gx.ravel(), gz.ravel())]); C = np.stack([gx.ravel(), tp + .62, gz.ravel()], -1)
        cam = unit(np.array([-.5 * .81, .588, .866 * .81])); right = np.array([.866, 0, .5]); PR = []
        for n in (cam, unit(cam * .45 - right), unit(cam * .45 + right)): nn = np.repeat(n[None], len(C), 0); g = run(pool, gather, (C, nn, 32 if fast else 96), 3000); g[:, 2:] += run(pool, direct, (C, nn), 3000)[:, 1:]; PR.append(g)
    # inside walls and the furnace: the light of the nearest open tile, so that a model put there is lit from its outside
    shut = np.array([sym(int(np.floor(x)), int(np.floor(z))) in " #TKEHG" for x, z in zip(gx.ravel(), gz.ravel())]).reshape(gx.shape); near = distance_transform_edt(shut, return_distances=False, return_indices=True)
    PR = [p.reshape(*gx.shape, 4)[near[0], near[1]].reshape(-1, 4) for p in PR]
    enc = lambda g: (np.clip(g / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1")
    Lm = Lm.reshape(paint.NZ, paint.NX, 4); say("max", Lm.reshape(-1, 4).max(0).round(2), "p99", np.percentile(Lm.reshape(-1, 4), 99, 0).round(2)); enc(Lm).tofile(OUT + "/floorlight.rgba8")
    enc(PR[0]).tofile(OUT + "/probe_all.rgba8"); side = np.stack([PR[1][:, 2] / SCALE[2], PR[2][:, 2] / SCALE[2], PR[1][:, 3] / SCALE[3], PR[2][:, 3] / SCALE[3]], -1); (np.clip(side, 0, 1) ** .5 * 255 + .5).astype("u1").tofile(OUT + "/probe_side.rgba8")
    # buffers
    index = []; origin = {("slot_" + k): v["origin"] for k, v in world.SLOTS.items()}; origin.update({k: world.PIVOTS[k] for k in ("bridge", "winch", "flywheel")}); G = enc(G); Tt = (np.concatenate([np.clip(T, 0, 1), np.clip(MK, 0, 1)[:, None]], 1) * 255 + .5).astype("u1")
    for i, k in enumerate(keys):
        o = off[i]; f = parts[k][5]; cen = V[f + o].mean(1); size = {"world": 5.0, "far": 12.0, "detail": 10.0}.get(k); ck = (np.floor(cen[:, 0] / size).astype(int) * 1000 + np.floor(cen[:, 2] / size).astype(int)) if size else np.zeros(len(f), int); og = np.array(origin.get(k, [0, 0, 0]), float)
        for u in np.unique(ck):
            used, inv = np.unique(f[ck == u], return_inverse=True); used = used + o; name = k + ("_%d" % (u + 40000) if size else "")
            with open(os.path.join(OUT, name + ".bin"), "wb") as h:
                h.write((V[used] - og).astype("<f4").tobytes()); h.write(N[used].astype("<f4").tobytes()); h.write(UV[used].astype("<f4").tobytes()); h.write(Tt[used].tobytes()); h.write(G[used].tobytes())
                h.write(enc(up)[used - o].tobytes() if k == "bridge" else b""); h.write(inv.reshape(-1).astype("<i4").tobytes())
            index.append(dict(name=name, group=k, verts=len(used), tris=int((ck == u).sum()), origin=og.tolist(), two=k == "bridge"))
    sv, sf = M.shadow(); cen = sv[sf].mean(1); ck = np.floor(cen[:, 0] / 14).astype(int) * 1000 + np.floor(cen[:, 2] / 14).astype(int); say("shadow bodies", len(sf), "triangles")
    for u in np.unique(ck):
        used, inv = np.unique(sf[ck == u], return_inverse=True); name = "shade_%d" % (u + 40000)
        with open(os.path.join(OUT, name + ".bin"), "wb") as h: h.write(sv[used].astype("<f4").tobytes()); h.write(inv.reshape(-1).astype("<i4").tobytes())
        index.append(dict(name=name, group="shade", verts=len(used), tris=int((ck == u).sum()), origin=[0, 0, 0], two=False))
    g = paint.layers(); (np.clip(g, 0, 1) * 255 + .5).astype("u1").tofile(OUT + "/grain.rgba8"); fl, rect = paint.floor(); (fl * 255 + .5).astype("u1").tofile(OUT + "/floor.rgba8")
    json.dump(dict(meshes=index, layers=len(g), floor=[paint.NX, paint.NZ], probe=[88, 108]), open(OUT + "/index.json", "w"))
    r3 = lambda a: [round(float(v), 4) for v in a]
    json.dump(dict(sun_dir=r3(SUN), scale=SCALE.tolist(), rect=[rect["x0"], rect["z0"], rect["w"], rect["h"]], water=world.WATER, flames=[dict(pos=r3(p), w=round(w, 3), h=round(h, 3)) for p, w, h in world.FLAMES], smokes=[dict(pos=r3(p), size=s_, strength=k) for p, s_, k in world.SMOKES],
                   pour=[r3(p) for p in world.POUR], pivots=world.PIVOTS, boxes=[r3(b) for b in world.BOXES], slots=world.SLOTS), open(OUT + "/stage.json", "w"), indent=1, ensure_ascii=False)
    say("done", len(index), "meshes")


if __name__ == "__main__": main()
