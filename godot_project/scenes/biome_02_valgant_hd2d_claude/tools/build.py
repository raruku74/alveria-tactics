"""Makes everything in res/: python build.py <work_dir> <godot console exe> [--draft] [--mesh] [--tex]
1 tex.py paints the materials (kept when they exist, --tex repaints)   2 world.py lays the fortress out   3 bake.gd lights it on the graphics card   4 pack.gd writes res/*.res"""
import io, json, os, subprocess, sys, time
import numpy as np
from PIL import Image
import tex, world, props
from kit import LAYER, NAMES, tangents, unit

SCALE = np.array([1.25, .60, 6.0, 8.0]); HOME = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..")); HERE = "res://scenes/biome_02_valgant_hd2d_claude/tools/"
SUN = unit(np.array([.74, -.60, -.33])); PX0, PZ0, PN, PM = -1.0, 0.0, 88, 108          # probes: 4 per metre
MOVING = ("bridge", "winch", "flywheel"); UNSEEN = MOVING + ("gatecap", "furncap", "grass", "cloth", "gatecloth")
T0 = time.time()


def say(*a): print("[%5.1fs]" % (time.time() - T0), *a, flush=True)


def tree(V, F):
    """Triangles in Morton order, four to a leaf, four children to a node, no pointers."""
    c = V[F].mean(1); lo, hi = c.min(0), c.max(0); q = ((c - lo) / (hi - lo).max() * 2097151).astype(np.uint64); code = np.zeros(len(F), np.uint64)
    for b in range(21):
        for a in range(3): code |= ((q[:, a] >> np.uint64(b)) & np.uint64(1)) << np.uint64(3 * b + a)
    o = np.argsort(code, kind="stable"); F = F[o]; pad = -len(F) % 4; F = np.concatenate([F, np.repeat(F[-1:], pad, 0)]); a, b = V[F].min(1), V[F].max(1); L = []
    while True:
        a = np.concatenate([a, np.repeat(a[-1:], -len(a) % 4, 0)]).reshape(-1, 4, 3).min(1); b = np.concatenate([b, np.repeat(b[-1:], -len(b) % 4, 0)]).reshape(-1, 4, 3).max(1); L.append((a, b))
        if len(a) == 1: break
    L = L[::-1]; n = [len(x[0]) for x in L]; first = np.cumsum([0] + n[:-1]); box = np.zeros((sum(n), 2, 4), "<f4"); box[:, 0, :3] = np.concatenate([x[0] for x in L]) - 1e-4; box[:, 1, :3] = np.concatenate([x[1] for x in L]) + 1e-4; return F, box, np.stack([first, n], 1).astype("<i4")


def whole(V, N, F):
    """Unit normals everywhere; where a shape left none, the faces round the corner give one (a ray without a direction never ends)."""
    ln = np.linalg.norm(N, axis=1); bad = ~(ln > .3); f = np.cross(V[F[:, 2]] - V[F[:, 0]], V[F[:, 1]] - V[F[:, 0]]); q = np.zeros_like(N)
    for k in range(3): np.add.at(q, F[:, k], f)
    lq = np.linalg.norm(q, axis=1); N = np.where(bad[:, None], np.where(lq[:, None] > 1e-12, q / np.maximum(lq, 1e-12)[:, None], [0, 1, 0]), N / np.maximum(ln, .3)[:, None]); say("normals rebuilt", int(bad.sum())); return N


def sheet(x0, x1, z0, z1, y, s=3.0):
    """Level surface in small pieces, for water as the bake sees it."""
    nx, nz = max(1, int((x1 - x0) / s)), max(1, int((z1 - z0) / s)); X, Z = np.meshgrid(np.linspace(x0, x1, nx + 1), np.linspace(z0, z1, nz + 1)); i = np.arange((nx + 1) * (nz + 1)).reshape(nz + 1, nx + 1); a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel(); return np.stack([X.ravel(), 0 * X.ravel() + y, Z.ravel()], 1), np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])


def heal(G, bad, F, rounds=14):
    """Points that sit inside a wall take the light of their neighbours."""
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); E = np.concatenate([E, E[:, ::-1]]); ok = ~bad
    for _ in range(rounds):
        use = ok[E[:, 1]] & ~ok[E[:, 0]]
        if not use.any(): break
        e = E[use]; n = np.bincount(e[:, 0], minlength=len(G)); s = np.stack([np.bincount(e[:, 0], G[e[:, 1], k], len(G)) for k in range(G.shape[1])], 1); m = n > 0; G[m] = s[m] / n[m, None]; ok = ok | m
    return G


YAW = -30.0      # stage/eye.gd
STAY = ("cloth", "gatecloth", "grass", "bridge", "winch", "flywheel", "gate", "furn", "gatecap", "furncap", "props")
def seen(V, N, f):
    """The camera of the stage never turns: which faces can show their front in any of its views (yaw -30 +- 39, 12 up to 58 down)?"""
    a, b, c = V[f[:, 0]], V[f[:, 1]], V[f[:, 2]]; n = np.cross(b - a, c - a); m = N[f].sum(1); n *= np.sign((n * m).sum(1, keepdims=True)); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); y, p = np.meshgrid(np.radians(YAW + np.linspace(-39, 39, 7)), np.radians(np.linspace(-12, 58, 6))); d = np.stack([-np.sin(y) * np.cos(p), -np.sin(p), -np.cos(y) * np.cos(p)], -1).reshape(-1, 3); return (n @ d.T).min(1) < .02


def webp(im, **k): f = io.BytesIO(); im.save(f, "WEBP", **k); return f.getvalue()


def shot(x):
    d, n = x; a, b = Image.open(f"{d}/{n}_a.png"), Image.open(f"{d}/{n}_b.png"); open(f"{d}/{n}_a.webp", "wb").write(webp(a, quality=90, method=4, exact=True)); q = np.asarray(b).copy(); q[..., 2:] = q[..., 2:] & 0xFC; open(f"{d}/{n}_b.webp", "wb").write(webp(Image.fromarray(q, "RGBA"), lossless=True, quality=60, method=3, exact=True)); return n


def main():
    out, godot = os.path.abspath(sys.argv[1]).replace("\\", "/"), sys.argv[2]; draft = "--draft" in sys.argv; T = out + "/tex"; B = out + "/bin"; os.makedirs(T, exist_ok=True); os.makedirs(B, exist_ok=True); from multiprocessing import Pool
    todo = [n for n in NAMES if "--tex" in sys.argv or not os.path.exists(f"{T}/{n}_b.png")]; pack = [n for n in NAMES if n in todo or not os.path.exists(f"{T}/{n}_b.webp")]
    if todo or pack:
        with Pool(4) as p: list(p.imap_unordered(tex.job, [(T, n) for n in todo])); list(p.imap_unordered(shot, [(T, n) for n in pack])); say("materials", len(todo))
    mean = np.array([(np.asarray(Image.open(f"{T}/{n}_a.png").convert("RGB").resize((64, 64))) / 255.0).mean((0, 1)) ** 2.2 for n in NAMES] + [[.05] * 3]) @ [.3, .55, .15]
    K = world.build(); P = K.merged(); world.weather(K, P); keys = sorted(P); say("geometry", sum(len(P[k][8]) for k in keys), "triangles")
    for i, n in enumerate(props.MODELS): v = props.glb(os.path.join(props.ASSETS, "prop_" + n + ".glb"))[4].resize((512, 512), Image.LANCZOS); open(f"{T}/prop_{i}.webp", "wb").write(webp(v, quality=90, method=4))
    V, N, UV, C, M, L, LB, WB = (np.concatenate([P[k][i] for k in keys]) for i in range(8)); off = np.cumsum([0] + [len(P[k][0]) for k in keys]); F = np.concatenate([P[k][8] + o for k, o in zip(keys, off)]); own = np.concatenate([np.full(len(P[k][8]), i) for i, k in enumerate(keys)]); prop = np.concatenate([np.full(len(P[k][0]), k == "props") for k in keys])
    N = whole(V, N, F)
    if "--mesh" not in sys.argv:
        solid = ~np.isin(own, [keys.index(k) for k in UNSEEN if k in keys]) & ((L[F[:, 0]] != LAYER["glow"]) | prop[F[:, 0]]); nv = len(V); w, fw = sheet(-3, 70, 17, 21.1, world.WATER); w2, f2 = sheet(-22, 0, -60, 62, world.DEEP); fw = np.concatenate([fw, f2 + len(w)]) + nv; w = np.concatenate([w, w2]); nw = len(w); VV = np.concatenate([V, w]); FF, box, lev = tree(VV, np.concatenate([F[solid], fw]))
        lum = np.where(prop, .16, mean[np.where(prop, 0, L).astype(int)]) * np.clip(C @ [.3, .55, .15], 0, 2) ** 2.2; alb = np.r_[np.clip(lum * 1.35, 0, .6), np.full(nw, .05)]
        gx, gz = np.meshgrid(PX0 + (np.arange(PN) + .5) / 4, PZ0 + (np.arange(PM) + .5) / 4); shut = np.array([[world.sym(int(np.floor(x)), int(np.floor(z))) in " #TKEHG" for x in gx[0]] for z in gz[:, 0]]); lv = np.array([[sum(world.lev(int(np.floor(x)), int(np.floor(z)))) / 2 for x in gx[0]] for z in gz[:, 0]])
        c = np.stack([gx.ravel(), lv.ravel() + .45, gz.ravel()], -1); cam = unit(np.array([-.5 * .84, .54, .866 * .84])); right = np.array([.866, 0, .5]); D = [cam, unit(cam * .45 - right), unit(cam * .45 + right)]
        pts = np.zeros((nv + nw + 3 * len(c), 2, 4), "<f4"); pts[:nv, 0, :3], pts[:nv, 1, :3] = V, N; pts[nv:nv + nw, 0, :3], pts[nv:nv + nw, 1, 1] = w, 1
        for i, d in enumerate(D): s = slice(nv + nw + i * len(c), nv + nw + (i + 1) * len(c)); pts[s, 0, :3], pts[s, 1, :3] = c, d
        lamps = [np.r_[p, e, r, s, ch, 0] for p, e, r, s, ch in props.FIRES]; line = np.array(world.POUR); sg = np.linalg.norm(np.diff(line, axis=0), axis=1); s = np.r_[0, np.cumsum(sg)]; t = np.arange(.3, s[-1], .40); pl = np.stack([np.interp(t, s, line[:, i]) for i in range(3)], 1); lip = np.array(world.PIVOTS["lip"]); lamps += [np.r_[p + [0, .16, 0], .60, 6.5, .12, 3, 0] for p in pl if p[2] < 16.3] + [np.r_[lip + [0, .1 - k * .42, .12 + .05 * k], 1.0, 7.0, .10, 3, 0] for k in range(5)] + [np.r_[14.7, 1.5, 13.5, 2.4, 9.0, .2, 3, 0]]
        e1, e2 = VV[FF[:, 1]] - VV[FF[:, 0]], VV[FF[:, 2]] - VV[FF[:, 0]]; tri = np.zeros((len(FF), 3, 4), "<f4"); tri[:, 0, :3], tri[:, 1, :3], tri[:, 2, :3] = VV[FF[:, 0]], e1, e2; save = lambda n, a: a.tofile(f"{out}/{n}.bin"); save("box", box); save("tri", tri); save("idx", np.c_[FF, np.zeros(len(FF), int)].astype("<i4")); save("pts", pts); save("lamp", np.array(lamps, "<f4")); save("alb", alb.astype("<f4")); save("lev", lev)
        json.dump(dict(points=len(pts), corners=nv + nw, lamps=len(lamps), depth=len(lev) - 1 + 0, rays1=12 if draft else 40, rays2=24 if draft else 64, helps=1 if draft else 5, sun=SUN.tolist()), open(out + "/bake.json", "w")); say("tree", len(FF), "triangles", len(lamps), "lights")
        r = subprocess.run([godot, "--path", HOME, "--rendering-method", "mobile", "--position", "4000,4000", "--resolution", "64x64", "--script", HERE + "bake.gd", "--", out], capture_output=True, text=True, encoding="utf-8", errors="replace"); print("\n".join(x for x in (r.stdout + r.stderr).splitlines() if "[bake]" in x or "ERROR" in x.upper()))
        res = np.fromfile(out + "/light.bin", "<f4").reshape(-1, 3, 4); G, S, Wd = res[:, 0].copy(), res[:, 1], res[:, 2]; G[:, 2:] += S[:, 2:]; bad = Wd[:nv, 3] > .22; way = Wd[:, :3] / np.maximum(S[:, 2:3], 1e-3) * np.clip(S[:, 2:3] / np.maximum(G[:, 2:3], 1e-3), 0, 1); A = heal(np.concatenate([G[:nv], way[:nv]], 1), bad, F); say("sealed corners", int(bad.sum())); G4, way = A[:, :4], A[:, 4:]
        for k in ("gatecap", "furncap"): i = keys.index(k); G4[off[i]:off[i + 1]] = [1.15, .20, .32, .10]
        q = [G[nv + nw + i * len(c):nv + nw + (i + 1) * len(c)].reshape(PM, PN, 4) for i in range(3)]
        for _ in range(12):                                                                     # inside walls: the light of the nearest open tile
            if not shut.any(): break
            pad = np.pad(~shut, 1); acc = [np.zeros_like(x) for x in q]; n = np.zeros(shut.shape)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                m = pad[1 + dy:1 + dy + PM, 1 + dx:1 + dx + PN]; n += m
                for a, x in zip(acc, q): a += np.pad(x, ((1, 1), (1, 1), (0, 0)))[1 + dy:1 + dy + PM, 1 + dx:1 + dx + PN] * m[..., None]
            m = shut & (n > 0)
            for a, x in zip(acc, q): x[m] = a[m] / n[m, None]
            shut = shut & ~m
        enc = lambda g: (np.clip(g / SCALE, 0, 1) ** .5 * 255 + .5).astype("u1"); enc(q[0]).tofile(B + "/probe_all.rgba8"); (np.clip(np.stack([q[1][..., 2] / 6, q[2][..., 2] / 6, q[1][..., 3] / 8, q[2][..., 3] / 8], -1), 0, 1) ** .5 * 255 + .5).astype("u1").tofile(B + "/probe_side.rgba8"); say("light p99", np.percentile(G4, 99, 0).round(2), "mean", G4.mean(0).round(3)); np.savez(out + "/light.npz", G=G4, way=way, n=nv)
    z = np.load(out + "/light.npz"); assert z["n"] == len(V), "the geometry changed: bake again"; b8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype("u1"); c0 = b8(np.clip(z["G"] / SCALE, 0, 1) ** .5); col = b8(np.c_[C / 2, M]); c1 = np.c_[b8(z["way"] * .5 + .5), L.astype("u1")]; c2 = np.c_[LB.astype("u1"), b8(WB), np.zeros((len(V), 2), "u1")]; TG = tangents(V, N, UV, F); org = {("slot_" + k): v["origin"] for k, v in world.SLOTS.items()}; org.update({k: world.PIVOTS[k] for k in MOVING}); index = []
    for f in os.listdir(B):
        if f.endswith(".mesh"): os.remove(B + "/" + f)
    for i, k in enumerate(keys):
        f = F[own == i]; size = {"world": 9.0, "props": 11.0, "land": 16.0, "grass": 14.0, "city": 14.0, "far": 60.0}.get(k); cen = V[f].mean(1); ck = (np.floor(cen[:, 0] / size).astype(int) + 500) * 1000 + np.floor(cen[:, 2] / size).astype(int) + 500 if size else np.zeros(len(f), int); og = np.array(org.get(k, [0, 0, 0]), float)
        for u in np.unique(ck):
            t = f[ck == u]; every = np.unique(t); show = t if k in STAY else t[seen(V, N, t)]; Q = V[every]; ends = every[np.r_[Q.argmin(0), Q.argmax(0)]]                  # the outermost corners stay, so both meshes are packed on the same scale
            if not len(show): show = t[:1]
            used = np.unique(np.r_[show.ravel(), ends]); inv = np.searchsorted(used, show); name = f"{k}_{u}"
            with open(f"{B}/{name}.mesh", "wb") as h: [h.write(a.tobytes()) for a in ((V[used] - og).astype("<f4"), N[used].astype("<f4"), TG[used].astype("<f4"), UV[used].astype("<f4"), col[used], c0[used], c1[used], c2[used], inv.reshape(-1).astype("<i4"))]; P4 = np.ascontiguousarray((V[every] - og).astype("<f4")); _, first, weld = np.unique(P4.view("V12").ravel(), return_index=True, return_inverse=True); h.write(P4[first].tobytes()); h.write(weld.ravel()[np.searchsorted(every, t).ravel()].astype("<i4").tobytes())      # positions alone, welded: for shadows and depth
            index.append(dict(name=name, group=k, verts=len(used), tris=len(show), dark=len(t), welded=len(first)))
    r4 = lambda a: [round(float(v), 4) for v in a]; json.dump(dict(meshes=index, tex=T, names=NAMES, props=len(props.MODELS), probe=[PN, PM]), open(B + "/index.json", "w"))
    json.dump(dict(sun_dir=r4(SUN), scale=SCALE.tolist(), rect=[PX0, PZ0, PN / 4, PM / 4], water=world.WATER, deep=world.DEEP, cut=world.CUT, cut_f=world.CUT_F, flames=[dict(pos=r4(p), w=w, h=h) for p, w, h in props.FLAMES], smokes=[dict(pos=r4(p), size=s, strength=a) for p, s, a in props.SMOKES], pour=[r4(p) for p in world.POUR], pivots=world.PIVOTS, boxes=world.BOXES, slots=world.SLOTS), open(B + "/stage.json", "w", encoding="utf-8"), ensure_ascii=False)
    r = subprocess.run([godot, "--headless", "--path", HOME, "--script", HERE + "pack.gd", "--", B], capture_output=True, text=True, encoding="utf-8", errors="replace"); print("\n".join(x for x in (r.stdout + r.stderr).splitlines() if "[pack]" in x or "ERROR" in x.upper())); say("done", len(index), "meshes")


if __name__ == "__main__": main()
