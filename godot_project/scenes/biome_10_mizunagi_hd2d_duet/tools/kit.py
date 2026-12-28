"""Geometry kernel (NumPy only): chamfered blocks, beams, lathes, tubes, sheets, rocks, dry stone walls, roofs of real tiles,
leaf cards. world.py builds the bay with it, bake.py lights the result.

Every vertex carries position, normal, uv in metres (u along the grain), tint (sRGB), mask 0..1 and a material kind. Everything
goes into a named group. What a group means (drawn, throws shadows, may be dropped in light mode) is listed in GROUPS."""
import numpy as np
from small import noise3, fbm, flat

R = np.random.default_rng(20261226)
KIND = dict(stone=0, pave=1, wood=2, iron=3, lacquer=4, sand=5, roof=6, plaster=7, cloth=8, gold=9, glow=10, rock=11, bark=12, cedar=13, straw=14, earth=15)
#              drawn, shadow, chunk in metres
GROUPS = dict(world=(1, 1, 9), flat=(1, 0, 9), detail=(1, 0, 14), sprig=(1, 0, 14), far=(1, 0, 24), farcast=(1, 1, 18), leaf=(1, 1, 12), farleaf=(1, 1, 24), shade=(0, 1, 18))
UP = np.array([0.0, 1.0, 0.0])
TURN = 512 / 108              # metres after which a texture repeats (512 texels, two for each pixel of a figure; figures have 54 per metre)


def unit(v):
    v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def tone(base, spread=.10, hue=.022):
    base = np.asarray(base, float); return np.clip(base * R.uniform(1 - spread, 1 + spread) * (1 + R.uniform(-hue, hue, 3)), .01, 1)


def rx(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


class Frame:
    """A local wall plane: s runs to the right (seen from outside), y up, d out of the wall."""
    def __init__(self, o, right):
        self.o = np.asarray(o, float); self.r = unit(right); self.out = np.cross(self.r, UP); self.m = np.stack([self.r, UP, self.out], 1)

    def __call__(self, s, y, d=0.0):
        s, y, d = np.broadcast_arrays(s, y, d); return self.o + s[..., None] * self.r + y[..., None] * UP + d[..., None] * self.out


def south(x, y, z): return Frame((x, y, z), (1, 0, 0))
def west(x, y, z): return Frame((x, y, z), (0, 0, 1))
def north(x, y, z): return Frame((x, y, z), (-1, 0, 0))
def east(x, y, z): return Frame((x, y, z), (0, 0, -1))


# --- chamfered block ---------------------------------------------------------------------------------------------------------------
_S = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
_N = np.repeat(_S[:, None], 3, 1) * np.eye(3)[None]
_FACE = {"L": (0, -1), "R": (0, 1), "D": (1, -1), "U": (1, 1), "B": (2, -1), "F": (2, 1)}
_CUBE = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
_CACHE = {}


def _orient(v, f, n):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; flip = (np.cross(b - a, c - a) * (n[f[:, 0]] + n[f[:, 1]] + n[f[:, 2]])).sum(1) > 0      # Godot: clockwise is front
    f = f.copy(); f[flip] = f[flip][:, ::-1]; return f


def _topology(drop):
    if drop in _CACHE: return _CACHE[drop]
    gone = {_FACE[c] for c in drop}; idx = {tuple(s.astype(int)): i for i, s in enumerate(_S)}; alive = lambda s, a: (a, int(s[a])) not in gone; F = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            if (a, s) in gone: continue
            q = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)): k = [0, 0, 0]; k[a], k[b], k[c] = s, u, v; q.append(idx[tuple(k)] * 3 + a)
            F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
        for sb in (-1, 1):
            for sc in (-1, 1):
                k0 = [0, 0, 0]; k0[a], k0[b], k0[c] = -1, sb, sc; k1 = list(k0); k1[a] = 1
                if (b, sb) in gone or (c, sc) in gone: continue
                p, q = idx[tuple(k0)], idx[tuple(k1)]; F += [[p * 3 + b, q * 3 + b, q * 3 + c], [p * 3 + b, q * 3 + c, p * 3 + c]]
    for i, s in enumerate(_S):
        if all(alive(s, a) for a in range(3)): F.append([i * 3, i * 3 + 1, i * 3 + 2])
    F = np.array(F); pos = (np.repeat(_S[:, None], 3, 1) - _S[:, None] * (1 - np.eye(3)[None]) * .1).reshape(-1, 3)
    F = _orient(pos, F, _N.reshape(-1, 3)); used, inv = np.unique(F, return_inverse=True); _CACHE[drop] = (used, inv.reshape(-1, 3)); return _CACHE[drop]


def _icosphere(n):
    t = (1 + 5 ** .5) / 2; v = unit(np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]))
    f = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    for _ in range(n):
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); m = len(v) + inv.reshape(3, -1).T
        v = np.concatenate([v, unit(v[u].sum(1))]); f = np.concatenate([np.stack([f[:, 0], m[:, 0], m[:, 2]], 1), np.stack([f[:, 1], m[:, 1], m[:, 0]], 1), np.stack([f[:, 2], m[:, 2], m[:, 1]], 1), m])
    return v, f


ICO = [_icosphere(i) for i in range(5)]


def ears(P):
    """Triangulates a simple polygon."""
    P = np.asarray(P, float); n = len(P); ix = list(range(n))
    if ((P[:, 0] * np.roll(P[:, 1], -1)) - (np.roll(P[:, 0], -1) * P[:, 1])).sum() < 0: ix = ix[::-1]
    out = []; cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); guard = 0
    while len(ix) > 3 and guard < 5000:
        guard += 1
        for k in range(len(ix)):
            i, j, l = ix[k - 1], ix[k], ix[(k + 1) % len(ix)]
            if cr(P[i], P[j], P[l]) <= 1e-12: continue
            if any(m not in (i, j, l) and cr(P[i], P[j], P[m]) > -1e-12 and cr(P[j], P[l], P[m]) > -1e-12 and cr(P[l], P[i], P[m]) > -1e-12 for m in ix): continue
            out.append([i, j, l]); ix.pop(k); break
        else: ix.pop(0)
    out.append(ix[:3]); return np.array(out)


def refine(V, N, UV, T, K, F, most, rounds=5):
    """Cuts every edge longer than `most` metres in two until none is left. Neighbours agree on the cut, so no gaps open; the baked
    light can then change along large faces."""
    for _ in range(rounds):
        e = np.stack([F, np.roll(F, -1, 1)], -1); L = np.linalg.norm(V[e[..., 0]] - V[e[..., 1]], axis=-1); long = L > most
        if not long.any(): break
        key = np.sort(e, -1)[long]; u, inv = np.unique(key, axis=0, return_inverse=True); mid = np.full(F.shape, -1); mid[long] = len(V) + inv.reshape(-1); half = lambda A: np.concatenate([A, (A[u[:, 0]] + A[u[:, 1]]) / 2])
        V, UV, T, K = half(V), half(UV), half(T), half(K); N = np.concatenate([N, unit(N[u[:, 0]] + N[u[:, 1]])]); c = long.sum(1); out = [F[c == 0]]
        a = F[c == 3]; m = mid[c == 3]; out += [np.stack([a[:, 0], m[:, 0], m[:, 2]], 1), np.stack([a[:, 1], m[:, 1], m[:, 0]], 1), np.stack([a[:, 2], m[:, 2], m[:, 1]], 1), m]
        for k in range(3):
            s = (c == 1) & long[:, k]; a, b, d, q = F[s, k], F[s, (k + 1) % 3], F[s, (k + 2) % 3], mid[s, k]; out += [np.stack([a, q, d], 1), np.stack([q, b, d], 1)]
            s = (c == 2) & ~long[:, k]; a, b, d, p, q = F[s, k], F[s, (k + 1) % 3], F[s, (k + 2) % 3], mid[s, (k + 1) % 3], mid[s, (k + 2) % 3]; out += [np.stack([a, b, p], 1), np.stack([a, p, q], 1), np.stack([q, p, d], 1)]
        F = np.concatenate(out)
    return V, N, UV, T, K, F


class Kit:
    def __init__(self):
        self.parts, self.g, self.at, self.ghosts = {}, "world", None, []      # ghosts: plain bodies that dim the light of foliage, see bake.py

    def add(self, kind, v, n, uv, f, tint, mask=0.0, g=None, raw=False):
        v = np.asarray(v, float); n = unit(n); f = np.asarray(f, int).reshape(-1, 3); g = g or self.g
        if self.at is not None: v = v @ self.at[0].T + self.at[1]; n = n @ self.at[0].T
        t = np.broadcast_to(np.asarray(tint, float), v.shape); m = np.broadcast_to(np.asarray(mask, float), (len(v),)); uv = np.asarray(uv, float)
        if not raw:                                  # a random piece of the texture, in whole pixels of the figures (54 per metre)
            uv = uv - np.floor(uv.min(0) / TURN) * TURN + np.round(R.random(2) * 256) / 54.0; uv = np.stack([np.clip(uv[:, 0], 0, 62) + 1.0 + 64 * KIND[kind], uv[:, 1]], 1)
            f = _orient(v, f, n)
        self.parts.setdefault(g, []).append((v.astype("f4"), n.astype("f4"), uv.astype("f4"), np.clip(t, 0, 1).astype("f4"), m.astype("f4"), f))

    def cast(self, v, f, g="shade"):
        """A plain body that only throws a shadow (for walls and rocks whose stones would cost too much there)."""
        v = np.asarray(v, float); self.parts.setdefault(g, []).append(tuple(a.astype("f4") for a in (v if self.at is None else v @ self.at[0].T + self.at[1], 0 * v, v[:, :2], 0 * v, v[:, 0] * 0)) + (np.asarray(f, int).reshape(-1, 3),))

    # --- solids ----------------------------------------------------------------------------------------------------------------------
    def box(self, kind, c, size, tint, rot=None, bevel=.02, jit=0.0, drop="", mask=0.0, g=None, chip=0.0, ga=None):
        h = np.asarray(size, float) / 2; plain = g in ("far", "farcast") and h.max() < 2.5; b = np.minimum(0.0 if plain else bevel, h * .45); co = _S * h       # across the water nobody sees a chamfer
        if jit: co = co + R.uniform(-jit, jit, (8, 3))
        if chip and R.random() < chip: k = R.integers(0, 4); i = [2, 3, 6, 7][k]; co[i] -= _S[i] * np.minimum(R.uniform(.02, .08, 3), h * .7)
        pos = (np.repeat(co[:, None], 3, 1) - _S[:, None] * (1 - np.eye(3)[None]) * b).reshape(-1, 3); nor = _N.reshape(-1, 3); used, f = _topology(drop); pos, nor = pos[used], nor[used]
        if plain: f = np.asarray(f); f = f[(nor[f[:, 0]] == nor[f[:, 1]]).all(1) & (nor[f[:, 0]] == nor[f[:, 2]]).all(1)]
        if ga is None: ga = int(np.argmax(size)) if kind in ("wood", "cedar", "lacquer") else 0
        ax = np.abs(nor).argmax(1); u = np.where(ax == ga, (ga + 1) % 3, ga); w = 3 - ax - u; i = np.arange(len(pos)); uv = np.stack([pos[i, u], pos[i, w]], 1)
        if rot is not None: pos, nor = pos @ np.asarray(rot).T, nor @ np.asarray(rot).T
        self.add(kind, pos + np.asarray(c, float), nor, uv, f, tint, mask, g)

    def bar(self, kind, pts, w, h, tint, up=UP, bevel=.015, mask=0.0, g=None, caps=True):
        """Squared timber along a curve: w across, h along up; both may change from point to point."""
        pts = np.asarray(pts, float); d = unit(np.gradient(pts, axis=0)); s = np.cross(d, np.asarray(up, float))
        if np.linalg.norm(s, axis=1).min() < .05: s = np.cross(d, [0.0, 0, 1])
        s = unit(s); u = np.cross(s, d); n = len(pts); x, y = np.broadcast_to(np.asarray(w, float) / 2, (n,))[:, None], np.broadcast_to(np.asarray(h, float) / 2, (n,))[:, None]; plain = g in ("far", "farcast"); bv = np.minimum(0.0 if plain else bevel, np.minimum(x, y) * .6)
        A = np.concatenate([-x + bv, x - bv, x, x, x - bv, -x + bv, -x, -x], 1); B = np.concatenate([y, y, y - bv, -y + bv, -y, -y, -y + bv, y - bv], 1); Nn = np.array([[0, 1], [0, 1], [1, 0], [1, 0], [0, -1], [0, -1], [-1, 0], [-1, 0]], float)
        v = pts[:, None] + A[..., None] * s[:, None] + B[..., None] * u[:, None]; nn = Nn[None, :, :1] * s[:, None] + Nn[None, :, 1:] * u[:, None]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]); uv = np.stack(np.broadcast_arrays(run[:, None], A * [1, 1, 0, 0, 1, 1, 0, 0] + B * [0, 0, 1, 1, 0, 0, 1, 1]), -1)
        i = np.arange(n - 1)[:, None] * 8; j = np.arange(0, 8, 2 if plain else 1)[None]; k = (j + 1) % 8; f = np.concatenate([np.stack([i + j, i + k, i + k + 8], -1).reshape(-1, 3), np.stack([i + j, i + k + 8, i + j + 8], -1).reshape(-1, 3)])
        self.add(kind, v.reshape(-1, 3), nn.reshape(-1, 3), uv.reshape(-1, 2), f, tint, mask, g)
        if caps:
            for q, dd, a, b in ((v[0], -d[0], A[0], B[0]), (v[-1], d[-1], A[-1], B[-1])): self.add(kind, q, np.repeat(dd[None], 8, 0), np.stack([a, b], 1) * .6, [[0, 1, 3], [0, 3, 5]] if plain else [[0, m, m + 1] for m in range(1, 7)], np.asarray(tint) * .92, mask if np.ndim(mask) == 0 else 0, g)

    def beam(self, kind, a, b, w, h, tint, up=UP, step=1.2, bevel=.015, bend=0.0, mask=0.0, g=None, caps=True):
        a, b = np.asarray(a, float), np.asarray(b, float); n = max(1, int(np.ceil(np.linalg.norm(b - a) / step))) + 1; n = max(n, 5) if bend else n; t = np.linspace(0, 1, n)
        self.bar(kind, a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * bend, UP), w, h, tint, up, bevel, mask, g, caps)

    def lathe(self, kind, base, prof, tint, seg=14, rot=None, mask=0.0, g=None, cap=(True, True), phase=0.0, squash=1.0, sharp=False, wob=0.0):
        """Turned body: prof = (height, radius) from below. wob makes a trunk of it."""
        prof = np.asarray(prof, float)
        if sharp: prof = np.repeat(prof, 2, 0)[1:-1]
        a = np.linspace(0, 2 * np.pi, seg + 1) + phase; y, r = prof[:, :1], prof[:, 1:2]; k = np.ones((len(prof), seg + 1))
        if wob: o = R.uniform(0, 99); k = k + wob * 2 * (fbm(np.stack([np.cos(a)[None] * 1.4 + o + 0 * y, np.repeat(y * .8, seg + 1, 1), np.sin(a)[None] * 1.4 + 0 * y], -1), 2) - .5)
        p = np.stack([r * k * np.cos(a), np.repeat(y, seg + 1, 1), r * k * np.sin(a) * squash], -1); dr, dy = np.gradient(prof[:, 1]), np.gradient(prof[:, 0])
        if sharp: e = np.repeat(np.diff(prof[::2], axis=0) if len(prof) % 2 else prof[1::2] - prof[::2], 2, 0)[:len(prof)]; dy, dr = e[:, 0], e[:, 1]
        ln = np.maximum(np.hypot(dr, dy), 1e-9); n = np.stack([np.cos(a)[None] * (dy / ln)[:, None], np.repeat((-dr / ln)[:, None], seg + 1, 1), np.sin(a)[None] * (dy / ln)[:, None]], -1)
        run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(prof[:, 0]), np.diff(prof[:, 1])))]); round_ = (a - phase)[None] * max(prof[:, 1].mean(), .03)
        uv = np.stack(np.broadcast_arrays(run[:, None], round_), -1) if kind in ("wood", "cedar", "lacquer", "bark") else np.stack(np.broadcast_arrays(round_, run[:, None]), -1)
        m = seg + 1; i = np.arange(len(prof) - 1)[:, None] * m; j = np.arange(seg)[None]
        if sharp: i = i[::2]
        f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)])
        mk = np.asarray(mask, float); mk = (np.repeat(mk, 2)[1:-1] if sharp else mk) if mk.ndim else mk; mv = mk if mk.ndim == 0 else np.repeat(mk[:, None], m, 1).reshape(-1); rot = np.eye(3) if rot is None else np.asarray(rot); base = np.asarray(base, float)
        t = np.asarray(tint, float); t = np.repeat((np.repeat(t, 2, 0)[1:-1] if sharp else t)[:, None], m, 1).reshape(-1, 3) if t.ndim == 2 else t
        self.add(kind, p.reshape(-1, 3) @ rot.T + base, n.reshape(-1, 3) @ rot.T, uv.reshape(-1, 2), f, t, mv, g)
        for row, s, on in ((0, -1, cap[0]), (-1, 1, cap[1])):
            if not on or prof[row, 1] < 1e-3: continue
            q = p[row, :-1]; c = q.mean(0); vv = np.concatenate([q, c[None]]); tt = t if t.ndim == 1 else t[0 if row == 0 else -1]
            self.add(kind, vv @ rot.T + base, np.repeat((np.array([0, s, 0.0]) @ rot.T)[None], seg + 1, 0), vv[:, [0, 2]], [[w, (w + 1) % seg, seg] for w in range(seg)], tt, float(mk if mk.ndim == 0 else mk[row]), g)

    def tube(self, kind, pts, r, tint, seg=6, mask=0.0, g=None, wob=0.0):
        pts = np.asarray(pts, float); r = np.broadcast_to(np.asarray(r, float), (len(pts),)); d = unit(np.gradient(pts, axis=0)); ref = UP if np.abs(d[:, 1]).mean() < .8 else np.array([1.0, 0, 0]); s = unit(np.cross(d, ref)); u = np.cross(s, d)
        a = np.linspace(0, 2 * np.pi, seg + 1); ring = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None]; run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        k = 1.0
        if wob: q = pts[:, None] * .9 + ring * 1.3; k = (1 + wob * 2 * (fbm(q, 2, 5) - .5))[..., None]
        p = pts[:, None] + ring * r[:, None, None] * k; uv = np.stack(np.broadcast_arrays(run[:, None], a[None] * max(r.mean(), .02)), -1); m = seg + 1; i = np.arange(len(pts) - 1)[:, None] * m; j = np.arange(seg)[None]
        f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)]); t = np.asarray(tint, float); t = np.repeat(t[:, None], m, 1).reshape(-1, 3) if t.ndim == 2 else t
        self.add(kind, p.reshape(-1, 3), ring.reshape(-1, 3), uv.reshape(-1, 2), f, t, mask, g)

    def sheet(self, kind, p, tint, mask=0.0, g=None, flip=False, double=False, uv=None):
        r, c = p.shape[:2]; n = unit(np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0))); n = -n if flip else n
        if uv is None: su = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[0], axis=0), axis=1))]); sv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[:, 0], axis=0), axis=1))]); uv = np.stack(np.broadcast_arrays(su[None], sv[:, None]), -1)
        i = np.arange(r - 1)[:, None] * c; j = np.arange(c - 1)[None]; a = i + j; f = np.concatenate([np.stack([a, a + 1, a + c + 1], -1).reshape(-1, 3), np.stack([a, a + c + 1, a + c], -1).reshape(-1, 3)])
        t = np.asarray(tint, float); t = t.reshape(-1, 3) if t.ndim == 3 else t; k = np.asarray(mask, float); k = k.reshape(-1) if k.ndim == 2 else k
        for s in ((1, -1) if double else (1,)): self.add(kind, p.reshape(-1, 3), n.reshape(-1, 3) * s, uv.reshape(-1, 2), f, t, k, g)

    def rock(self, c, size, tint, kind="rock", sub=2, rough=.32, mask=0.0, g=None, rot=None, top=None, cuts=6, shadow=True, moss=None):
        """A boulder with split faces. In the world group only a plain body of it throws the shadow."""
        if g == "farcast" and max(-c[0], 0, c[0] - 28, -c[2], c[2] - 16) > 9: sub = max(sub - 1, 2)              # far from the board: half as fine
        v, f = ICO[sub]; o = R.uniform(0, 99, 3); d = 1 + rough * (fbm(v * 1.5 + o, 3) - .5) * 2
        for _ in range(cuts): n = unit(R.normal(size=3)); h = R.uniform(.62, .92); k = v @ n; d = np.where(k * d > h, h / np.maximum(k, .05), d)
        d = d + rough * .16 * (fbm(v * 5.0 + o, 2) - .5); p = v * d[:, None] * np.asarray(size, float) / 2; p = p @ (ry(R.uniform(0, 360)) if rot is None else rot).T; c = np.asarray(c, float)
        if top is not None: p[:, 1] = np.where(p[:, 1] > top - c[1], top - c[1] + (p[:, 1] - top + c[1]) * .06, p[:, 1])      # worn level by feet and sea
        a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = np.cross(b - a, e - a); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True)); n = np.zeros_like(p); [np.add.at(n, f[:, i], fn) for i in range(3)]; n = unit(n)
        t = np.clip(np.asarray(tint) * (.86 + .28 * noise3(v * 2.3 + o))[:, None], 0, 1); ax = np.abs(n).argmax(1); uv = np.where((ax == 1)[:, None], p[:, [0, 2]], np.where((ax == 0)[:, None], p[:, [2, 1]], p[:, [0, 1]]))
        if (g or self.g) == "world" and sub > 1: self.add(kind, p + c, n, uv, f, t, mask, "flat"); k = len(ICO[1][0]); self.cast(p[:k] * .985 + c, ICO[1][1])
        else: self.add(kind, p + c, n, uv, f, t, mask, g)

    def plate(self, kind, fr, poly, depth, tint, d0=0.0, mask=0.0, g=None, bevel=0.0, back=False):
        """A flat shape cut out of a board: poly in (s, y) of the frame, standing `depth` in front of d0."""
        P = np.asarray(poly, float)
        if ((P[:, 0] * np.roll(P[:, 1], -1)) - (np.roll(P[:, 0], -1) * P[:, 1])).sum() < 0: P = P[::-1]
        n = len(P); f = ears(P); e = np.roll(P, -1, 0) - P; en = unit(np.stack([e[:, 1], -e[:, 0]], 1)); top = P
        if bevel: vn = unit(en + np.roll(en, 1, 0)); top = P - vn * bevel
        self.add(kind, fr(top[:, 0], top[:, 1], np.full(n, d0 + depth)), np.repeat(fr.out[None], n, 0), P, f, tint, mask, g)
        if back: self.add(kind, fr(P[:, 0], P[:, 1], np.full(n, d0)), np.repeat(-fr.out[None], n, 0), P, f, tint, mask, g)
        if depth > 0:
            q = np.concatenate([P, np.roll(P, -1, 0), np.roll(P, -1, 0), P]); dd = np.concatenate([np.full(2 * n, d0), np.full(2 * n, d0 + depth - bevel)]); nn = np.tile(en[:, :1] * fr.r + en[:, 1:] * UP, (4, 1)); L = np.linalg.norm(e, axis=1); z = np.zeros(n)
            uv = np.concatenate([np.stack([z, z], 1), np.stack([L, z], 1), np.stack([L, z + depth], 1), np.stack([z, z + depth], 1)]); i = np.arange(n); fc = np.concatenate([np.stack([i, i + n, i + 2 * n], 1), np.stack([i, i + 2 * n, i + 3 * n], 1)]); self.add(kind, fr(q[:, 0], q[:, 1], dd), nn, uv, fc, tint, mask, g)
            if bevel: q = np.concatenate([P, np.roll(P, -1, 0), np.roll(top, -1, 0), top]); dd = np.concatenate([np.full(2 * n, d0 + depth - bevel), np.full(2 * n, d0 + depth)]); self.add(kind, fr(q[:, 0], q[:, 1], dd), unit(nn + fr.out), uv, fc, np.asarray(tint) * 1.08, mask, g)

    # --- floors and walls --------------------------------------------------------------------------------------------------------------
    def flags(self, x, z, top, base, g="flat", kind="pave", thick=.16, gap=.010, edge=.013, mask=0.0, spread=.10, hue=.024):
        """One tile cut into paving stones along the tile grid, so the board can be counted without an overlay."""
        P = [[(0, 0, .62, .5), (.62, 0, 1, .5), (0, .5, .38, 1), (.38, .5, 1, 1)], [(0, 0, .5, .62), (.5, 0, 1, .38), (0, .62, .5, 1), (.5, .38, 1, 1)], [(0, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)], [(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)],
             [(0, 0, .34, .5), (.34, 0, 1, .5), (0, .5, .66, 1), (.66, .5, 1, 1)], [(0, 0, .5, .34), (.5, 0, 1, .34), (0, .34, 1, .67), (0, .67, .5, 1), (.5, .67, 1, 1)]]
        for a, b, c, d in P[R.integers(0, len(P))]:
            l, r, n, s = (edge if a == 0 else gap), (edge if c == 1 else gap), (edge if b == 0 else gap), (edge if d == 1 else gap); x0, x1, z0, z1 = x + a + l, x + c - r, z + b + n, z + d - s
            self.box(kind, ((x0 + x1) / 2, top - thick / 2 + R.uniform(-.010, .006), (z0 + z1) / 2), (x1 - x0, thick, z1 - z0), tone(base, spread, hue), rx(R.uniform(-.6, .6)) @ rz(R.uniform(-.6, .6)), bevel=.016, jit=.004, drop="D", g=g, chip=.14, mask=mask)

    def ishigaki(self, fr, s0, s1, y0, y1, base, batter=.10, size=.34, g="flat", mask=.15, hue=.045, spread=.22, seed=0, bulge=.055, shadow=True):
        """Dry stone wall of uneven boulders with small stones wedged between them (nozura-zumi). A power diagram of the face: every
        stone is a pillow of three rings with a rough skin; the wall leans inwards going up."""
        r = np.random.default_rng(int(abs(fr.o[0]) * 31 + abs(fr.o[2]) * 17 + s0 * 7 + seed) + 5); pts, rad = [], []
        area = (s1 - s0 + size) * (y1 - y0 + size)
        for share, k in ((.62, 1.0), (.9, .62), (1.0, .34)):                              # large ones first, then what fits between them
            for _ in range(int(area / size ** 2 * 26 * share)):
                q = np.array([r.uniform(s0 - .10, s1 + .10), r.uniform(y0 - .10, y1 + .06)]); w = size * .5 * k * r.uniform(.85, 1.18)
                if pts and (np.hypot(*((np.array(pts) - q) * [.86, 1.12]).T) < (np.array(rad) + w) * .95).any(): continue
                pts.append(q); rad.append(w)
        pts, rad = np.array(pts), np.array(rad); d2 = ((pts[:, None] - pts[None]) ** 2).sum(-1); V, N, U, T, F, K = [], [], [], [], [], []; lean = lambda y: batter * (y1 - y); tilt = unit(fr.out + UP * batter)
        for k, p in enumerate(pts):
            poly = np.array([[s0, y0], [s1, y0], [s1, y1], [s0, y1]], float)
            for q in np.argsort(d2[k])[1:18]:
                n = pts[q] - p; L2 = n @ n; m = p + n * (.5 + (rad[k] ** 2 - rad[q] ** 2) / (2 * L2)); e = (poly - m) @ n; out = []
                for a in range(len(poly)):
                    b = (a + 1) % len(poly)
                    if e[a] <= 0: out.append(poly[a])
                    if e[a] * e[b] < 0: out.append(poly[a] + (poly[b] - poly[a]) * e[a] / (e[a] - e[b]))
                poly = np.array(out)
                if len(poly) < 3: break
            if len(poly) < 3 or (poly.max(0) - poly.min(0)).min() < .04: continue
            keep = np.linalg.norm(poly - np.roll(poly, 1, 0), axis=1) > .018; poly = poly[keep]
            if len(poly) < 3: continue
            c = poly.mean(0); cut = []                                                     # corners knocked off: two points for each
            for a in range(len(poly)): l, m, n_ = poly[a - 1], poly[a], poly[(a + 1) % len(poly)]; cut += [m + (l - m) * .24, m + (n_ - m) * .24]
            q = np.array(cut); dv = q - c; L = np.maximum(np.linalg.norm(dv, axis=1, keepdims=True), 1e-6); n = len(q); dirs = dv / L; small = min(1.0, L.mean() / .15); up = r.uniform(.6, 1.35) * bulge * small; i = len(V)
            t = np.clip(np.asarray(base(c[0], c[1]) if callable(base) else base, float) * r.uniform(1 - spread, 1 + spread) * (1 + r.uniform(-hue, hue, 3)), .01, 1); sk = np.array([r.uniform(-.35, .35), r.uniform(-.35, .35)])
            for sc, inset, dep, ln_, tk in ((1.0, .007, -.050, 1.15, .42), (1.0, .024, up * .55, .85, .92), (.66, .024, up, .30, 1.04)):
                ring = c + dv * sc * np.clip(1 - inset / L, .3, 1); rough = r.uniform(-.010, .010, n) * small * (dep > 0); P = fr(ring[:, 0], ring[:, 1], lean(ring[:, 1]) + dep + rough + (ring - c) @ sk * (dep > 0) * .25); nn = unit(tilt + (dirs[:, :1] * fr.r + dirs[:, 1:] * UP) * ln_ - (fr.r * sk[0] + UP * sk[1]) * .25)
                V += list(P); N += list(nn); U += list(ring); T += [t * tk] * n; K += [mask] * n
            V.append(fr(c[0], c[1], lean(c[1]) + up * 1.10)); N.append(tilt); U.append(c); T.append(t * 1.05); K.append(mask)
            for a in range(n):
                b = (a + 1) % n
                for o in (0, n): F += [[i + o + a, i + o + b, i + o + n + b], [i + o + a, i + o + n + b, i + o + n + a]]
                F.append([i + 2 * n + a, i + 2 * n + b, i + 3 * n])
        self.add("rock", V, N, U, F, np.array(T), K, g); nx = max(2, int((s1 - s0) / .6) + 1); S, Y = np.meshgrid(np.linspace(s0, s1, nx), np.linspace(y0, y1, 3)); P = fr(S, Y, batter * (y1 - Y) - .040)
        self.sheet("rock", P, np.array([.17, .16, .14]), g=g)
        if shadow: self.cast(fr(np.array([s0, s1, s1, s0]), np.array([y0, y0, y1, y1]), np.array([lean(y0), lean(y0), 0, 0]) + .02), [[0, 1, 2], [0, 2, 3]])

    def corner(self, x, z, sx, sz, y0, y1, base, batter=.10, g="flat", mask=.15, h=.30):
        """Corner of two such walls: long squared stones that lie across each other in turn. sx, sz: outward side in x and z."""
        n = max(1, int(round((y1 - y0) / h))); h = (y1 - y0) / n
        for k in range(n):
            y = y0 + (k + .5) * h; o = batter * (y1 - y) + .040; a, b = (.70, .36) if k % 2 else (.36, .70); a *= R.uniform(.88, 1.12); b *= R.uniform(.88, 1.12); c = np.asarray(base(0, y) if callable(base) else base, float)
            self.box("rock", (x + sx * (o - a / 2), y, z + sz * (o - b / 2)), (a, h - .010, b), tone(c * 1.06, .10), bevel=.026, jit=.014, mask=mask, g=g, chip=.3)

    def coping(self, fr, s0, s1, y, base, w=.34, h=.11, over=.05, step=.66, g="world", mask=0.0, chip=.25, d=0.0):
        """A row of cap stones; they carry the bright line that marks an edge nobody can walk over."""
        n = max(1, int(round((s1 - s0) / step))); e = np.linspace(s0, s1, n + 1); e[1:-1] += R.uniform(-.14, .14, n - 1) * step
        for a, b in zip(e[:-1], e[1:]): self.box("stone", fr((a + b) / 2, y + h / 2 + R.uniform(-.008, .008), d + over - w / 2 + R.uniform(-.012, .012)), (b - a - .012, h, w), tone(base, .12), fr.m, bevel=.020, jit=.009, mask=mask, g=g, chip=chip)

    # --- roofs --------------------------------------------------------------------------------------------------------------------------
    def kawara(self, a, b, c, d, tint, sag=0.0, lift=0.0, g=None, pitch=.25, row=.28, under=None, thick=.10, fine=True, shape=None, ends=True):
        """本瓦葺き: a slope of real tiles. Eave a -> b (left to right seen from outside), ridge d -> c. sag hollows the slope, lift
        raises the corners of the eave. Every tile has its own tone; each row lies a little over the one below."""
        a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d)); wide, high = np.linalg.norm(b - a), np.linalg.norm((d + c - a - b) / 2); m = max(1, int(round(wide / pitch))); k = max(1, int(round(high / row)))
        def at(u, v):
            if shape is not None: return shape(np.asarray(u, float), np.asarray(v, float))
            u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); u, v = u[..., None], v[..., None]
            return (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v + UP * (lift * np.abs(2 * u - 1) ** 3 * (1 - v) ** 1.5 - sag * np.sin(np.pi * v) * (1 - .35 * v))
        # one pitch: the hollow tile left and right, the round cover tile on the joint
        X = np.array([-.5, -.27, -.25, -.15, 0, .15, .25, .27, .5]) if fine else np.array([-.5, -.25, 0, .25, .5]); Y = np.array([.0, .012, .040, .088, .104, .088, .040, .012, .0]) if fine else np.array([0, .02, .10, .02, 0]); sl = np.gradient(Y, X * pitch); e = len(X)
        U = ((np.arange(m)[:, None] + .5 + X[None]) / m).reshape(-1); H = np.tile(Y, m); SL = np.tile(sl, m); q = len(U); v0 = np.arange(k) / k; v1 = v0 + 1 / k; P, Nn, Uv, Tt, F = [], [], [], [], []; tt = np.asarray(tint, float)
        for i in range(k):
            lo, hi = at(U, np.full(q, v0[i])), at(U, np.full(q, v1[i])); ud = unit(np.gradient(lo, axis=0)); vd = unit(hi - lo); nr = np.cross(ud, vd); nr = unit(nr * np.sign(nr[:, 1:2] + 1e-9)); drop = .022
            A = lo + nr * (H + drop)[:, None] - vd * (.020 if i else .03); B = hi + nr * (H * .93)[:, None]; n = unit(nr - ud * SL[:, None] * np.sign((np.cross(ud, vd) * nr).sum(1, keepdims=True)) ** 2); C = lo + nr * (H * .93 - .006)[:, None] - vd * (.020 if i else .03)
            pt = np.repeat(R.uniform(.80, 1.18, m) * np.where(R.random(m) < .06, .72, 1), e); ct = np.repeat(R.uniform(.88, 1.12, m), e); cov = np.abs(np.tile(X, m)) < .26; sh = np.where(cov, ct, pt * .88)[:, None] * (1 + np.repeat(R.uniform(-.03, .03, (m, 3)), e, 0)); o = sum(len(p) for p in P); us = U * wide; w = R.random() * 2
            P += [A, B, A, C]; Nn += [n, n, unit(-vd + nr * .3)] + [unit(-vd + nr * .1)]; Uv += [np.stack([us, 0 * us + w + i * row], 1), np.stack([us, 0 * us + w + (i + 1) * row], 1), np.stack([us, 0 * us], 1), np.stack([us, 0 * us + .03], 1)]; dk = np.where(cov, 1.0, .70)[:, None]
            Tt += [tt * sh * dk * 1.05, tt * sh * dk * .84, tt * sh * .74, tt * sh * .40]; j = np.arange(q - 1); j = j[(j + 1) % e != 0]
            F += [np.stack([o + j, o + j + 1, o + q + j + 1], 1), np.stack([o + j, o + q + j + 1, o + q + j], 1), np.stack([o + 2 * q + j, o + 2 * q + j + 1, o + 3 * q + j + 1], 1), np.stack([o + 2 * q + j, o + 3 * q + j + 1, o + 3 * q + j], 1)]
        self.add("roof", np.concatenate(P), np.concatenate(Nn), np.concatenate(Uv), np.concatenate(F), np.concatenate(Tt), .3, g)
        nu = max(2, int(wide / .8)) + 1; u, v = np.linspace(0, 1, nu), np.linspace(0, 1, 5); low = at(u[None], v[:, None]) - UP * thick; un = np.asarray(under if under is not None else [.30, .22, .17], float); fl = np.cross(low[0, 1] - low[0, 0], low[1, 0] - low[0, 0])[1] >= 0
        self.sheet("wood", low, un, g=g, flip=fl)
        eave = at(np.linspace(0, 1, nu), np.zeros(nu)); self.bar("wood", eave - UP * (thick * .55) + unit((d - a) * [1, 0, 1]) * .03, .05, thick * .8, un * 1.25, g=g)
        if ends and fine:                                                  # the round end tiles of the eave
            out = unit((a - d) * [1, 0, 1])
            for i in range(m): p = at((i + .5) / m, 0.0) + UP * .055 + out * .045; f = Frame(p, np.cross(UP, out)); w = np.arange(8) * np.pi / 4; self.plate("roof", f, np.stack([np.cos(w), np.sin(w)], 1) * .062, .022, tt * R.uniform(1.0, 1.25), g=g, bevel=.010)
        return at

    def slope(self, a, b, c, d, tint, sag=0.0, lift=0.0, g="far", nu=8, nv=5, thick=.10):
        """The same roof for places the camera never comes close to: a sheet whose tiles are only painted and bumped."""
        a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d)); wide, high = np.linalg.norm(b - a), np.linalg.norm((d + c - a - b) / 2); u, v = np.linspace(0, 1, nu + 1)[None, :, None], np.linspace(0, 1, nv + 1)[:, None, None]
        P = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v + UP * (lift * np.abs(2 * u - 1) ** 3 * (1 - v) ** 1.5 - sag * np.sin(np.pi * v)); uv = np.stack(np.broadcast_arrays(u[..., 0] * wide, -v[..., 0] * high), -1); fl = np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0
        self.sheet("roof", P, np.asarray(tint, float), .9, g, uv=uv, flip=fl); self.sheet("wood", P - UP * thick, np.array([.28, .21, .17]), g=g, flip=not fl); self.bar("wood", P[0] - UP * thick * .5, .06, thick, np.array([.34, .26, .20]), g=g)

    def ridge(self, a, b, tint, h=.30, w=.24, g=None, ends=True, sag=0.0, n=3, bend=None):
        """Ridge of stacked flat tiles under a round cap, with plain end tiles."""
        a, b = np.asarray(a, float), np.asarray(b, float); t = np.asarray(tint, float); L = np.linalg.norm(b - a); q = np.linspace(0, 1, max(2, int(L / .5) + 1)); line = a + (b - a) * q[:, None] + np.outer(sag * (2 * q - 1) ** 2, UP) if bend is None else np.asarray(bend, float)
        for k in range(n): self.bar("roof", line + UP * h * (.14 + .66 * k / n), w * (1.18 - .10 * k), h * .52 / n, t * (.86 + .12 * k), g=g, bevel=.008); self.bar("roof", line + UP * h * (.14 + .66 * (k + .5) / n), w * .80, h * .5 / n, t * .5, g=g, bevel=0.0, caps=False)
        self.tube("roof", line + UP * h * .84, w * .34, t * 1.12, 8, .3, g)
        if ends:
            for p, s in ((line[0], line[0] - line[1]), (line[-1], line[-1] - line[-2])):
                d_ = unit(s * [1, 0, 1]); f = Frame(p + d_ * .02, np.cross(UP, d_)); k = h / .30
                self.plate("roof", f, np.array([(-.24, -.10), (.24, -.10), (.27, .06), (.20, .16), (.22, .26), (.12, .34), (.07, .46), (-.07, .46), (-.12, .34), (-.22, .26), (-.20, .16), (-.27, .06)]) * k, .07, t * .92, g=g, bevel=.014, back=True); self.plate("roof", f, np.array([(np.cos(w_), np.sin(w_)) for w_ in np.arange(8) * np.pi / 4]) * .085 * k + [0, .14 * k], .10, t * 1.15, g=g, bevel=.014)

    # --- foliage --------------------------------------------------------------------------------------------------------------------------
    def cards(self, p, nrm, right, up, size, cell, tint, sway, g="leaf"):
        """Leaf cards: p centre, nrm the normal the light uses, right/up the plane, size (w, h) and cell (u0, v0, u1, v1) of the leaf sheet."""
        n = len(p); size, cell, tint, sway = (np.broadcast_to(np.asarray(a, float), s) for a, s in ((size, (n, 2)), (cell, (n, 4)), (tint, (n, 3)), (sway, (n,)))); r, u = right * size[:, :1] / 2, up * size[:, 1:] / 2
        V = np.stack([p - r - u, p + r - u, p + r + u, p - r + u], 1).reshape(-1, 3); UV = np.stack([cell[:, [0, 3]], cell[:, [2, 3]], cell[:, [2, 1]], cell[:, [0, 1]]], 1).reshape(-1, 2); i = np.arange(n)[:, None] * 4
        self.add("bark", V, np.repeat(nrm, 4, 0), UV, np.concatenate([i + [0, 1, 2], i + [0, 2, 3]]), np.repeat(tint, 4, 0), np.repeat(sway, 4), g, raw=True)

    def ghost(self, c, size, open_=.45):
        """A cushion that stands for foliage when the light is traced; open_ is the share of light that gets through."""
        v, f = ICO[1]; v = v * np.asarray(size, float) / 2 + np.asarray(c, float); self.ghosts.append((v if self.at is None else v @ self.at[0].T + self.at[1], f, open_))

    def merged(self, fine=.62, coarse=2.2):
        out = {}
        for key, lst in self.parts.items():
            o = 0; acc = [[] for _ in range(6)]
            for p in lst:
                for i in range(5): acc[i].append(p[i])
                acc[5].append(p[5] + o); o += len(p[0])
            a = [np.concatenate(q) for q in acc]
            if key not in ("shade", "leaf", "farleaf", "sprig", "detail"): a = list(refine(*[q.astype(float) for q in a[:5]], a[5], coarse if key.startswith("far") else fine))
            out[key] = a
        return out
