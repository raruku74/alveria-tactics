"""The animals of the steppe as soft bodies: a horse one metre high at the shoulder, a sheep. One mesh serves a whole herd: shaders/beast moves its
legs, neck and tail, so every vertex knows to which limb it belongs. x forward, y up, the feet at y = 0."""
import numpy as np
from kit import *

LIMB = dict(body=0, fl=1, fr=2, hl=3, hr=4, neck=5, tail=6)             # shaders/beast.gdshader knows the same numbers
# where the limbs turn: hip or shoulder, knee or hock (x, y), as in the shader
FORE, KNEE, HIND, HOCK, WITHERS, DOCK = (.40, .66), (.425, .345), (-.40, .68), (-.50, .375), (.40, .80), (-.58, .86)


def _horse(heavy=1.07):
    q = lambda *a: np.array(a, float); z = .115; L = []                         # limb, a, b, radii, softness
    for s, n in ((-1, "f"), (1, "f")):
        l = ("fl", "fr")[s > 0]; L += [(l, q(.38, .70, s * z * .9), q(.425, .36, s * z), .105, .050), (l, q(.425, .36, s * z), q(.415, .11, s * z), .046, .033), (l, q(.415, .11, s * z), q(.455, .035, s * z), .036, .052)]
    for s in (-1, 1):
        l = ("hl", "hr")[s > 0]; L += [(l, q(-.38, .74, s * z * .8), q(-.33, .54, s * z), .155, .095), (l, q(-.33, .54, s * z), q(-.50, .375, s * z), .088, .047), (l, q(-.50, .375, s * z), q(-.455, .11, s * z), .045, .034), (l, q(-.455, .11, s * z), q(-.415, .035, s * z), .036, .052)]
    B = [("body", q(-.36, .80, 0), q(.34, .775, 0), .200 * heavy, .195 * heavy), ("body", q(-.44, .84, 0), q(-.40, .80, 0), .170, .190), ("body", q(.40, .80, 0), q(.46, .74, 0), .165, .150), ("body", q(-.05, .73, 0), q(.18, .72, 0), .205 * heavy, .205 * heavy)]
    N = [("neck", q(.42, .86, 0), q(.70, 1.20, 0), .150, .088), ("neck", q(.70, 1.22, 0), q(.985, 1.03, 0), .088, .052), ("neck", q(.72, 1.17, 0), q(.84, 1.08, 0), .080, .060), ("neck", q(.70, 1.27, -.045), q(.72, 1.40, -.052), .024, .008), ("neck", q(.70, 1.27, .045), q(.72, 1.40, .052), .024, .008)]
    return B, L, N


MANE = [("neck", (.36, 1.00, .0), (.66, 1.33, .0), .060, .050), ("neck", (.42, .98, .055), (.62, 1.22, .070), .050, .046), ("neck", (.68, 1.33, .0), (.80, 1.24, .0), .038, .018)]
TAIL = [("tail", (-.57, .88, 0), (-.72, .80, 0), .045, .060), ("tail", (-.72, .80, 0), (-.80, .54, 0), .066, .068), ("tail", (-.80, .54, 0), (-.77, .24, 0), .066, .038)]


def _field(parts, k): return lambda p: __import__("functools").reduce(lambda a, b: smin(a, b, k), [capsule(p, a, b, ra, rb) for _, a, b, ra, rb in parts])


def _limb(v, parts):
    """To which limb a vertex belongs, and how far along it lies."""
    d = np.stack([capsule(v, a, b, ra, rb) for _, a, b, ra, rb in parts]); return np.array([LIMB[p[0]] for p in parts])[d.argmin(0)]


def weights(v, limb):
    """r number of the limb / 8, g share of its first joint, b share of its second joint, a how far up the neck."""
    w = np.zeros((len(v), 4)); w[:, 0] = limb / 8.0 + .01; st = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)
    fore, hind, neck, tail = np.isin(limb, (1, 2)), np.isin(limb, (3, 4)), limb == 5, limb == 6
    w[:, 1] = np.where(fore, 1 - st(v[:, 1], .56, .80), np.where(hind, 1 - st(v[:, 1], .54, .84), 0)); w[:, 2] = np.where(fore, 1 - st(v[:, 1], .31, .39), np.where(hind, 1 - st(v[:, 1], .34, .42), 0)); w[:, 1] = np.where(tail, st(-v[:, 0] + (.9 - v[:, 1]), .58, 1.35), w[:, 1]); w[:, 3] = np.where(neck, st((v[:, 0] - .40) * .62 + (v[:, 1] - .84) * .78, -.04, .34), 0); return w


def horse(step=.042, far=False):
    """白馬: corners, normals, triangles, tint, limb weights."""
    B, L, N = _horse(); body = B + L + N; f0 = _field([p for p in body if p[0] in ("body", "neck")], .075); legs = {n: _field([p for p in L if p[0] == n], .035) for n in ("fl", "fr", "hl", "hr")}
    def f(p):
        d = f0(p)
        for g in legs.values(): d = smin(d, g(p), .050)
        return d
    V, F = nets(f, (-.86, -.03, -.30), (1.10, 1.46, .30), step); Nn = grad(f, V); limb = _limb(V, body); W = weights(V, limb); white = np.array([.930, .905, .850]); grey = np.array([.62, .58, .55]); T = np.repeat(white[None], len(V), 0)
    k = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)[:, None]; T = T * (1 - .10 * (1 - k(V[:, 1], .55, .85)))                                   # a little dust on belly and legs
    low = (1 - k(V[:, 1], .05, .30)); T = T * (1 - low * .35) + np.array([.66, .58, .48]) * low * .35; hoof = (V[:, 1] < .060)[:, None]; T = np.where(hoof, [.23, .20, .19], T); muz = k(V[:, 0], .86, .97) * (limb == 5)[:, None]; T = T * (1 - muz * .80) + np.array([.40, .36, .36]) * muz * .80
    eye = (np.hypot(V[:, 0] - .795, V[:, 1] - 1.19) < step * .62) & (np.abs(V[:, 2]) > .035); T[eye] = [.16, .12, .10]; out = [(V, Nn, F, T, W)]
    for parts, tint in ((MANE, np.array([.60, .585, .60])), (TAIL, np.array([.66, .64, .64]))):
        g = _field(parts, .03); v, t = nets(lambda p: g(p) + .006 * np.sin(p[:, 0] * 30 + p[:, 1] * 24 + p[:, 2] * 9), np.min([np.minimum(a, b) - .11 for _, a, b, _, _ in parts], 0), np.max([np.maximum(a, b) + .11 for _, a, b, _, _ in parts], 0), step * .95); n = grad(g, v); lb = np.full(len(v), LIMB[parts[0][0]]); out.append((v, n, t, tint * (.95 + .07 * np.sin(v[:, :1] * 30 + v[:, 1:2] * 24)), weights(v, lb)))
    o = 0; A = [[], [], [], [], []]
    for v, n, t, c, w in out: [A[i].append(q) for i, q in enumerate((v, n, t + o, c, w))]; o += len(v)
    return [np.concatenate(a) for a in A]


def thin(mesh, cell):
    """The same animal with few corners, for herds far off: everything inside one small box becomes one corner."""
    V, N_, F, T, W = mesh; limb = np.round((W[:, 0] - .01) * 8).astype(int); k = np.floor(V / [cell, cell, cell * .8] + .5).astype(int); _, a, inv = np.unique(np.concatenate([k, limb[:, None] * (np.isin(limb, (1, 2, 3, 4)))[:, None]], 1), axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); n = np.bincount(inv)[:, None]
    m = lambda q: np.stack([np.bincount(inv, q[:, i]) for i in range(q.shape[1])], 1) / n; f = inv[F]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; f = f[np.unique(np.sort(f, 1), axis=0, return_index=True)[1]]; W2 = W[a].copy(); W2[:, 1:] = m(W)[:, 1:]; return m(V), unit(m(N_)), f, m(T), W2


def sheep(step=.05):
    """草原の羊: a cushion of wool on four thin legs."""
    q = lambda *a: np.array(a, float); legs = [(n, q(x, .30, z), q(x, .03, z), .042, .030) for n, x, z in (("fl", .20, -.09), ("fr", .20, .09), ("hl", -.20, -.09), ("hr", -.20, .09))]; B = [("body", q(-.20, .42, 0), q(.18, .43, 0), .185, .180)]; N = [("neck", q(.24, .50, 0), q(.34, .58, 0), .095, .075), ("neck", q(.34, .58, 0), q(.50, .50, 0), .068, .042)]; a = B + legs + N; g = _field(a, .03); f = lambda p: g(p) - .030 * np.abs(np.sin(p[:, 0] * 24) * np.sin(p[:, 1] * 26 + 1) * np.sin(p[:, 2] * 24 + .6)) * (p[:, 1] > .27) * (p[:, 0] < .30)
    V, F = nets(f, (-.50, -.02, -.28), (.60, .74, .28), step); limb = _limb(V, a); W = weights(V * [1, 1.5, 1], limb); W[:, 3] = np.where(limb == 5, np.clip((V[:, 0] - .22) / .16, 0, 1), 0); wool = np.array([.90, .865, .785]); T = np.where((np.isin(limb, (1, 2, 3, 4)) & (V[:, 1] < .26) | (limb == 5) & (V[:, 0] > .33))[:, None], [.25, .21, .19], wool * (.84 + .30 * np.abs(np.sin(V[:, :1] * 24) * np.sin(V[:, 1:2] * 26 + 1)))); return V, grad(f, V), F, T, W


if __name__ == "__main__":
    from PIL import Image
    import sys
    im = []
    for V, N, F, T, W in (horse(), horse(.060), sheep()):
        print(len(V), "corners", len(F), "triangles"); a = np.radians(28); R_ = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); P = V @ R_.T; n = N @ R_.T; z = np.full((420, 460), -9.0); c = np.full((420, 460, 3), .35)
        for f in F:
            p = P[f]; q = np.stack([(p[:, 0] + .95) * 210, 380 - p[:, 1] * 240], 1); lo, hi = np.floor(q.min(0)).astype(int), np.ceil(q.max(0)).astype(int); X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); d = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
            if abs(d) < 1e-9: continue
            l0 = ((q[1, 1] - q[2, 1]) * (X - q[2, 0]) + (q[2, 0] - q[1, 0]) * (Y - q[2, 1])) / d; l1 = ((q[2, 1] - q[0, 1]) * (X - q[2, 0]) + (q[0, 0] - q[2, 0]) * (Y - q[2, 1])) / d; l2 = 1 - l0 - l1; m = (l0 >= 0) & (l1 >= 0) & (l2 >= 0) & (X >= 0) & (Y >= 0) & (X < 460) & (Y < 420); zz = l0 * p[0, 2] + l1 * p[1, 2] + l2 * p[2, 2]; x, y, zz, l = X[m], Y[m], zz[m], np.stack([l0, l1, l2], -1)[m]; on = zz > z[y, x]; x, y, l = x[on], y[on], l[on]; z[y, x] = zz[on]; nn = l @ n[f]; c[y, x] = (l @ T[f]) * (.35 + .75 * np.clip(nn @ unit([-.5, .7, .5]), 0, 1))[:, None]
        im.append(c)
    Image.fromarray((np.clip(np.concatenate(im, 1), 0, 1) * 255).astype("u1")).save(sys.argv[1])
