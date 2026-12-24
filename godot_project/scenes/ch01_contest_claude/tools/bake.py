"""Bakes sky light, bounced sunlight (with the colours of the glass) and firelight into the vertices, then writes
raw buffers for pack.gd. Usage: python bake.py <out_dir> [--fast]"""
import sys, os, json, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from forge import unit
import light

V = .125
LO = np.array([-8.0, -1.5, -5.0]); DIM = np.array([304, 120, 208])
STEPS = np.concatenate([np.arange(.17, 2.2, .125), np.arange(2.2, 4.4, .24), np.arange(4.4, 9.5, .55)])
GI_SCALE = 1.6
S = {}


def hemisphere(n):
    i = np.arange(n) + .5
    phi = i * np.pi * (1 + 5 ** .5); ct = np.sqrt(1 - i / n)              # cosine-weighted
    return np.stack([np.cos(phi) * np.sqrt(1 - ct ** 2), np.sin(phi) * np.sqrt(1 - ct ** 2), ct], -1)


def load(out):
    if "rad" not in S:
        for k in ("occ", "nor", "rad", "water"): S[k] = np.load(os.path.join(out, k + ".npy"), mmap_mode="r")


def gather(job):
    """Mean incoming radiance over the cosine lobe, and plain near-field openness."""
    out_dir, P, N, n, seed = job
    load(out_dir); occ, nor, rad, water = S["occ"], S["nor"], S["rad"], S["water"]
    r = np.random.default_rng(seed)
    out = np.zeros((len(P), 3)); opn = np.zeros(len(P))
    up = np.where(np.abs(N[:, 1:2]) < .9, [[0, 1.0, 0]], [[1.0, 0, 0]])
    T = unit(np.cross(up, N)); B = np.cross(N, T)
    rot = r.uniform(0, 2 * np.pi, len(P)); cr, sr = np.cos(rot)[:, None], np.sin(rot)[:, None]
    T, B = T * cr + B * sr, B * cr - T * sr
    O = P + N * .07
    for h in hemisphere(n):
        D = T * h[0] + B * h[1] + N * h[2]
        alive = np.arange(len(P)); L = np.zeros((len(P), 3)); near = np.ones(len(P))
        for t in STEPS:
            Q = O[alive] + D[alive] * t
            wet = (Q[:, 1] < 0.0) & (P[alive, 1] >= 0.0)
            if wet.any():
                k = alive[wet]; q = Q[wet]
                a = np.clip(((q[:, 0] - LO[0]) / V).astype(int), 0, water.shape[0] - 1); b = np.clip(((q[:, 2] - LO[2]) / V).astype(int), 0, water.shape[1] - 1)
                L[k] = water[a, b]; near[k] = min(1, t / 1.3)
            g = np.floor((Q - LO) / V).astype(np.int32); ok = ((g >= 0) & (g < DIM)).all(1)
            hit = np.zeros(len(alive), bool); hit[ok] = occ[tuple(g[ok].T)] > 0
            hit &= ~wet
            if hit.any():
                k = alive[hit]; gi = tuple(g[hit].T)
                back = (nor[gi] * D[k]).sum(1) > 0
                L[k] = np.where(back[:, None], rad[gi] * .35, rad[gi]); near[k] = min(1, t / 1.3)
            alive = alive[~(hit | wet)]
            if len(alive) == 0: break
        if len(alive): L[alive] = light.sky(D[alive])
        out += L; opn += near
    return np.maximum(out / n, 0), opn / n


def direct(job):
    """Sun (coloured by the wall, shadowed by voxels) and firelight at points with normals."""
    out_dir, P, N = job
    if "ghost" not in S:
        for k in ("occ", "ghost"): S[k] = np.load(os.path.join(out_dir, k + ".npy"), mmap_mode="r")
    solid = (np.asarray(S["occ"]) > 0) & (np.asarray(S["ghost"]) == 0)       # her shadow would swallow the rose
    ndl = np.clip(-(N @ light.SUN_DIR), 0, 1); vis = np.zeros(len(P)); m = np.nonzero(ndl > .01)[0]
    O = P[m] + N[m] * .16; alive = np.arange(len(m))
    for t in np.arange(.10, 19, .115):       # the north wall itself is handled by the gobo
        q = O[alive] - light.SUN_DIR * t; g = np.floor((q - LO) / V).astype(np.int32)
        ok = ((g >= 0) & (g < DIM)).all(1) & (q[:, 2] > light.world.FACADE_Z + .3)
        hit = np.zeros(len(alive), bool); hit[ok] = solid[tuple(g[ok].T)]; alive = alive[~hit]
    vis[m[alive]] = 1
    sun = light.through_glass(P) * vis[:, None]
    E = light.SUN * sun * ndl[:, None]
    for kind, p, col, en, reach in light.FLAMES:
        q = np.array(p) + [0, light.FLAME_LIFT[kind], 0] - P; d = np.linalg.norm(q, axis=1)
        k = np.clip(1 - (d / reach) ** 2, 0, 1) ** 2 * np.clip((N * q).sum(1) / np.maximum(d, .05), 0, 1) / (1 + d * d * .6)
        E += col * en * k[:, None]
    return E, sun


def main():
    import world, paint
    ex = ProcessPoolExecutor(6)
    from make_map import ROWS, LEGEND, STEP
    OUT = sys.argv[1]; RAYS = 20 if "--fast" in sys.argv else 72
    os.makedirs(OUT, exist_ok=True)
    T0 = time.time(); say = lambda *a: print("[%5.1fs]" % (time.time() - T0), *a, flush=True)
    F = world.build(); parts = F.merged()
    say("triangles", sum(len(p[2]) for p in parts.values()))
    occ = np.zeros(DIM, np.uint8); ghost = np.zeros(DIM, np.uint8); alb = np.zeros(tuple(DIM) + (3,), np.float32); nor = np.zeros_like(alb); cnt = np.zeros(DIM, np.float32)
    r = np.random.default_rng(3)
    for (mat, ch), (v, n, f, t, e) in parts.items():
        if mat == "glass": continue
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
        i = np.repeat(np.arange(len(f)), np.maximum(1, np.ceil(area / (V * V) * 5)).astype(int))
        u = r.random((len(i), 2)); s = u.sum(1) > 1; u[s] = 1 - u[s]
        w = np.stack([1 - u.sum(1), u[:, 0], u[:, 1]], 1)[..., None]
        P = (v[f[i]] * w).sum(1); N = (n[f[i]] * w).sum(1); A = (t[f[i]] * w).sum(1) ** 2.2
        g = np.floor((P - LO) / V).astype(int); ok = ((g >= 0) & (g < DIM)).all(1); g = g[ok]
        ix = tuple(g.T); occ[ix] = 1
        if ch in ("goddess", "rose"): ghost[ix] = 1
        np.add.at(cnt, ix, 1); np.add.at(alb, ix, A[ok].astype(np.float32)); np.add.at(nor, ix, N[ok].astype(np.float32))
    cell = np.argwhere(occ > 0); ix = tuple(cell.T); alb[ix] /= cnt[ix][:, None]

    N = unit(nor[ix]); C = LO + (cell + .5) * V
    np.save(os.path.join(OUT, "occ.npy"), occ); np.save(os.path.join(OUT, "ghost.npy"), ghost)
    def lit(P, N):
        r_ = list(ex.map(direct, [(OUT, a, b) for a, b in zip(np.array_split(P, 6), np.array_split(N, 6))]))
        return np.concatenate([q[0] for q in r_]), np.concatenate([q[1] for q in r_])
    E, sun = lit(C, N)
    nor[ix] = N; rad = np.zeros(tuple(DIM) + (3,), np.float32); rad[ix] = alb[ix] * (E + .10)
    # water: where the coloured sun lands, and how far the nearest solid is
    wx, wz = np.meshgrid(LO[0] + (np.arange(DIM[0]) + .5) * V, LO[2] + (np.arange(DIM[2]) + .5) * V, indexing="ij")
    W = np.stack([wx.ravel(), np.full(wx.size, .03), wz.ravel()], -1)
    _, wsun = lit(W, np.repeat([[0, 1.0, 0]], len(W), 0)); wsun = wsun.reshape(wx.shape + (3,))
    water = np.array([.030, .100, .115]) + wsun * light.SUN * .6 * np.array([.16, .30, .30])
    y0 = int((0 - LO[1]) / V); solid = occ[:, y0 - 1:y0 + 1].any(1)
    dist = np.where(solid, 0.0, 9.0); R = 9
    for dx in range(-R, R + 1):
        for dz in range(-R, R + 1):
            d = np.hypot(dx, dz) * V
            if d > R * V or d == 0: continue
            q = np.ones_like(solid) * False
            q[max(0, dx):DIM[0] + min(0, dx), max(0, dz):DIM[2] + min(0, dz)] = solid[max(0, -dx):DIM[0] + min(0, -dx), max(0, -dz):DIM[2] + min(0, -dz)]
            dist = np.where(q > 0, np.minimum(dist, d), dist)
    shore = np.concatenate([wsun, np.clip(dist / (R * V), 0, 1)[..., None]], -1).transpose(1, 0, 2)
    (np.clip(shore * np.array([.5, .5, .5, 1]), 0, 1) * 255 + .5).astype("u1").tofile(os.path.join(OUT, "shore.rgba8"))
    for k, a in (("nor", nor), ("rad", rad), ("water", water.astype(np.float32))): np.save(os.path.join(OUT, k + ".npy"), a)
    say("voxels", len(cell), "sunlit", int((sun.sum(1) > .2).sum()))

    jobs, slots, res = [], [], {}
    for key, (v, n, f, t, e) in sorted(parts.items(), key=str):
        if key[0] == "glass": res[key] = (np.ones((len(v), 3)), np.ones(len(v))); continue
        res[key] = (np.zeros((len(v), 3)), np.ones(len(v)))
        for a in range(0, len(v), 6000): jobs.append((OUT, v[a:a + 6000], n[a:a + 6000], RAYS, len(jobs))); slots.append((key, a))
    cards = np.array(world.CARDS); cn = np.where(cards[:, :1] == 1, np.stack([cards[:, 4], 0 * cards[:, 4], cards[:, 5]], 1), unit(np.array([-.25, .85, .45]))[None])
    jobs.append((OUT, cards[:, 1:4] + cn * .12, unit(cn), RAYS, 901)); slots.append(("cards", 0))
    px, pz = np.meshgrid(np.arange(-3, 21, .5) + .25, np.arange(-3, 21, .5) + .25, indexing="xy")

    def top(x, z):
        X, Z = int(np.floor(x)), int(np.floor(z))
        if Z == 0 or Z == -1: return STEP * 2 if 3 <= X <= 14 else 0
        if 0 <= Z < 15 and 0 <= X < 17: return max(0, LEGEND[ROWS[Z][X]]["elevation"]) * STEP if ROWS[Z][X] not in "W#" else (STEP * 2 if Z < 5 else STEP)
        return 0.0
    P = np.stack([px.ravel(), np.array([top(a, b) for a, b in zip(px.ravel(), pz.ravel())]) + .75, pz.ravel()], -1)
    jobs.append((OUT, P, np.repeat(unit(np.array([-.40, .58, .71]))[None], len(P), 0), 96, 902)); slots.append(("probe", 0))
    for (key, a), (G, O) in zip(slots, ex.map(gather, jobs)):
        if key in ("cards", "probe"): res[key] = G
        else: res[key][0][a:a + len(G)] = G; res[key][1][a:a + len(G)] = O
    ex.shutdown()
    say("gathered", len(jobs), "jobs")

    index = []; CH = 5.0
    for (mat, ch), (v, n, f, t, e) in sorted(parts.items(), key=str):
        G, O = res[(mat, ch)]
        col = np.concatenate([np.clip(t, 0, 1), O[:, None]], 1)
        cus = np.concatenate([np.clip(G / GI_SCALE, 0, 1) ** .5, np.clip(e, 0, 1)[:, None]], 1)
        cen = v[f].mean(1); split = ch in (None, "arcade", "bed")
        key = (np.floor(cen[:, 0] / CH).astype(int) * 1000 + np.floor(cen[:, 2] / CH).astype(int)) if split else np.zeros(len(f), int)
        if ch == "bed": key = np.floor(cen[:, 0] / 12).astype(int) * 1000 + np.floor(cen[:, 2] / 12).astype(int)
        for k in np.unique(key):
            ff = f[key == k]; used, inv = np.unique(ff, return_inverse=True)
            name = "%s_%s%s" % (mat, ch or "board", "_%d" % (k + 5000) if split else "")
            with open(os.path.join(OUT, name + ".bin"), "wb") as h:
                h.write(v[used].astype("<f4").tobytes()); h.write(n[used].astype("<f4").tobytes())
                h.write((col[used] * 255 + .5).astype("u1").tobytes()); h.write((cus[used] * 255 + .5).astype("u1").tobytes())
                h.write(inv.reshape(-1).astype("<i4").tobytes())
            index.append(dict(name=name, mat=mat, chunk=ch or "", verts=len(used), tris=len(ff)))
    probe = np.concatenate([res["probe"], np.ones((len(P), 1))], 1); probe.astype("<f4").tofile(os.path.join(OUT, "probe.f32"))
    np.concatenate([cards, res["cards"]], 1).astype("<f4").tofile(os.path.join(OUT, "cards.f32"))
    rgb, a = light.paint_glass(); paint.save(os.path.join(OUT, "glass.png"), np.concatenate([rgb, a[..., None]], -1))
    paint.save(os.path.join(OUT, "gobo.png"), light.gobo() ** np.array([.5, .5, .5, 1]))
    paint.all_textures(OUT)
    json.dump(dict(meshes=index, cards=len(cards), card_stride=11, probe=dict(w=px.shape[1], h=px.shape[0]), shore=dict(w=int(DIM[0]), h=int(DIM[2]))), open(os.path.join(OUT, "index.json"), "w"))
    json.dump(dict(sun_dir=light.SUN_DIR.tolist(), sun_color=(light.SUN / light.SUN.max()).tolist(), sun_energy=float(light.SUN.max()), facade_z=world.FACADE_Z - .15, gi_scale=GI_SCALE,
                   gobo=[light.GOX, light.GOW, light.GOH], glass=[light.GW, light.GH], probe=[-3.0, -3.0, 24.0, 24.0], shore=[LO[0], LO[2], DIM[0] * V, DIM[2] * V, R * V], floor=[0.0, paint.FZ0, 17.0, 17.0],
                   flames=[dict(kind=k, pos=list(p), color=c.tolist(), energy=e, reach=q, lift=light.FLAME_LIFT[k]) for k, p, c, e, q in light.FLAMES],
                   candles=[list(map(float, c)) for c in world.CANDLES], spouts=[list(map(float, c)) for c in world.SPOUTS], props=[dict(id=i, pos=list(map(float, p)), yaw=y, scale=s) for i, p, y, s in world.PROPS]), open(os.path.join(OUT, "stage.json"), "w"), indent=1)
    say("done", len(index), "meshes")


if __name__ == "__main__":
    main()
