"""Geometry kernel (NumPy only): chamfered blocks, beams, lathes, tubes, sheets, rocks, cut-out plates, leaf cards, pillows of snow.
arch.py builds walls, roofs and stairs with it, trees.py the forest, world.py the whole village, bake.py lights the result.

Every vertex carries position, normal, uv in metres (u along the grain), tint (sRGB), mask 0..1 and a kind (which skin or which tile
sheet). Everything goes into a group; GROUPS says what a group means. A body that can be cut open puts its name in front, "store.world":
the stage gives it a material of its own. Shadows are thrown by separate plain bodies (group "shade"), so what is cut open still casts them.
The plain bodies of things with a name are kept a second time in BODIES: with them the stage finds out who is really hidden."""
import numpy as np
from small import noise3, fbm, flat

R = np.random.default_rng(20261226)
KIND = dict(stone=0, pave=1, wood=2, iron=3, paint=4, trim=5, log=6, board=7, blanket=8, gold=9, glow=10, rock=11, birch=12, thatch=13, straw=14, fabric=15, lattice=16, snow=17, slate=18, bark=19)
#              material, throws its own shadow, leaves a plain body in "shade", chunk in metres (0 = one piece), may be left out in light mode
GROUPS = dict(world=("matter", 0, 1, 9, 0), flat=("matter", 0, 0, 9, 0), detail=("matter", 0, 0, 14, 1), cloth=("cloth", 0, 1, 0, 0), field=("snow", 0, 0, 12, 0), fieldfar=("snow", 0, 0, 90, 0), snow=("snow", 0, 0, 12, 0), snowfar=("snow", 0, 0, 70, 0), rime=("rime", 0, 0, 14, 0),
              town=("matter", 0, 1, 16, 0), far=("matter", 0, 0, 90, 0), leaf=("leaf", 0, 0, 12, 0), farleaf=("leaf", 0, 0, 60, 0), sprig=("leaf", 0, 0, 14, 1), flame=("flame", 0, 0, 0, 0), smoke=("smoke", 0, 0, 0, 0), shade=("shade", 1, 0, 18, 0), shadefar=("shade", 1, 0, 18, 1))
BODIES = {}                  # name -> plain bodies [(corners, triangles)] of everything that can hide somebody: buildings by name, crowns of trees as "leaf"
UP = np.array([0.0, 1.0, 0.0])
SNOW, ICE = np.array([.905, .925, .965]), np.array([.74, .88, .95])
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
        self.parts, self.g, self.at, self.ghosts, self.tag = {}, "world", None, [], ""      # ghosts: plain bodies that dim the light of foliage, see bake.py

    def add(self, kind, v, n, uv, f, tint, mask=0.0, g=None, raw=False, exact=False, shadow=None):
        """raw: leaf cards. exact: uv counts from a corner that matters (tiles, carpets). shadow: False = none, (v, f) = a plainer body."""
        v = np.asarray(v, float); n = unit(n); f = np.asarray(f, int).reshape(-1, 3); g = g or self.g; k = KIND.get(kind, kind)
        if self.at is not None:
            v = v @ self.at[0].T + self.at[1]; n = n @ self.at[0].T
            if isinstance(shadow, tuple): shadow = (np.asarray(shadow[0], float) @ self.at[0].T + self.at[1], shadow[1])
        t = np.broadcast_to(np.asarray(tint, float), v.shape); m = np.broadcast_to(np.asarray(mask, float), (len(v),)); uv = np.asarray(uv, float)
        if not raw:                                  # else a random piece of the texture, in whole pixels of the figures (54 per metre)
            turn = 2.0 if exact else TURN; uv = uv - np.floor(uv.min(0) / turn) * turn + (0 if exact else np.round(R.random(2) * 256) / 54.0); uv = np.stack([np.clip(uv[:, 0], 0, 60) + 2.0 + 64 * k, uv[:, 1]], 1); f = _orient(v, f, n)
        self.parts.setdefault(self.tag + g, []).append((v.astype("f4"), n.astype("f4"), uv.astype("f4"), np.clip(t, 0, 1).astype("f4"), m.astype("f4"), f))
        if GROUPS[g][2] and shadow is not False:
            v, f = (v, f) if shadow is None else (np.asarray(shadow[0], float), np.asarray(shadow[1], int))
            if np.ptp(v, axis=0).max() > .16: self.parts.setdefault("shadefar" if g == "town" else "shade", []).append(tuple(a.astype("f4") for a in (v, 0 * v, v[:, :2], 0 * v, v[:, 0] * 0)) + (f,))

    def cast(self, v, f, g="shade", hides=True):
        """A plain body that only throws a shadow. hides: it can also stand in front of somebody (things with a name only)."""
        v = np.asarray(v, float); v = v if self.at is None else v @ self.at[0].T + self.at[1]
        if self.tag and hides: BODIES.setdefault(self.tag.rstrip("."), []).append((v, np.asarray(f, int).reshape(-1, 3)))
        self.parts.setdefault(g, []).append(tuple(a.astype("f4") for a in (v, 0 * v, v[:, :2], 0 * v, v[:, 0] * 0)) + (np.asarray(f, int).reshape(-1, 3),))

    def solid(self, x0, y0, z0, x1, y1, z1, g="shade"): self.cast(_S * [(x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2] + [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], _CUBE, g)

    # --- solids ----------------------------------------------------------------------------------------------------------------------
    def box(self, kind, c, size, tint, rot=None, bevel=.02, jit=0.0, drop="", mask=0.0, g=None, chip=0.0, ga=None, shadow=True, exact=False):
        h = np.asarray(size, float) / 2; plain = g in ("far", "town") or bevel == 0; b = np.minimum(0.0 if plain else bevel, h * .45); co = _S * h       # across the water nobody sees a chamfer
        if jit: co = co + R.uniform(-jit, jit, (8, 3))
        if chip and R.random() < chip: k = R.integers(0, 4); i = [2, 3, 6, 7][k]; co[i] -= _S[i] * np.minimum(R.uniform(.02, .08, 3), h * .7)
        pos = (np.repeat(co[:, None], 3, 1) - _S[:, None] * (1 - np.eye(3)[None]) * b).reshape(-1, 3); nor = _N.reshape(-1, 3); used, f = _topology(drop); pos, nor = pos[used], nor[used]
        if plain: f = np.asarray(f); f = f[(nor[f[:, 0]] == nor[f[:, 1]]).all(1) & (nor[f[:, 0]] == nor[f[:, 2]]).all(1)]
        if ga is None: ga = int(np.argmax(size)) if kind in ("wood", "paint", "log", "board") else 0
        ax = np.abs(nor).argmax(1); u = np.where(ax == ga, (ga + 1) % 3, ga); w = 3 - ax - u; i = np.arange(len(pos)); uv = np.stack([pos[i, u], pos[i, w]], 1)
        if rot is not None: pos, nor = pos @ np.asarray(rot).T, nor @ np.asarray(rot).T; co = co @ np.asarray(rot).T
        self.add(kind, pos + np.asarray(c, float), nor, uv, f, tint, mask, g, exact=exact, shadow=(co + np.asarray(c, float), _CUBE) if shadow else False)

    def bar(self, kind, pts, w, h, tint, up=UP, bevel=.015, mask=0.0, g=None, caps=True):
        """Squared timber along a curve: w across, h along up; both may change from point to point."""
        pts = np.asarray(pts, float); d = unit(np.gradient(pts, axis=0)); s = np.cross(d, np.asarray(up, float))
        if np.linalg.norm(s, axis=1).min() < .05: s = np.cross(d, [0.0, 0, 1])
        s = unit(s); u = np.cross(s, d); n = len(pts); x, y = np.broadcast_to(np.asarray(w, float) / 2, (n,))[:, None], np.broadcast_to(np.asarray(h, float) / 2, (n,))[:, None]; plain = g in ("far", "town"); bv = np.minimum(0.0 if plain else bevel, np.minimum(x, y) * .6)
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

    def lathe(self, kind, base, prof, tint, seg=14, rot=None, mask=0.0, g=None, cap=(True, True), phase=0.0, squash=1.0, sharp=False, wob=0.0, shadow=None):
        """Turned body: prof = (height, radius) from below. wob makes a trunk of it."""
        prof = np.asarray(prof, float)
        if sharp: prof = np.repeat(prof, 2, 0)[1:-1]
        a = np.linspace(0, 2 * np.pi, seg + 1) + phase; y, r = prof[:, :1], prof[:, 1:2]; k = np.ones((len(prof), seg + 1))
        if wob: o = R.uniform(0, 99); k = k + wob * 2 * (fbm(np.stack([np.cos(a)[None] * 1.4 + o + 0 * y, np.repeat(y * .8, seg + 1, 1), np.sin(a)[None] * 1.4 + 0 * y], -1), 2) - .5)
        p = np.stack([r * k * np.cos(a), np.repeat(y, seg + 1, 1), r * k * np.sin(a) * squash], -1); dr, dy = np.gradient(prof[:, 1]), np.gradient(prof[:, 0])
        if sharp: e = np.repeat(np.diff(prof[::2], axis=0) if len(prof) % 2 else prof[1::2] - prof[::2], 2, 0)[:len(prof)]; dy, dr = e[:, 0], e[:, 1]
        ln = np.maximum(np.hypot(dr, dy), 1e-9); n = np.stack([np.cos(a)[None] * (dy / ln)[:, None], np.repeat((-dr / ln)[:, None], seg + 1, 1), np.sin(a)[None] * (dy / ln)[:, None]], -1)
        run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(prof[:, 0]), np.diff(prof[:, 1])))]); round_ = (a - phase)[None] * max(prof[:, 1].mean(), .03)
        uv = np.stack(np.broadcast_arrays(run[:, None], round_), -1) if kind in ("wood", "paint", "log", "board") else np.stack(np.broadcast_arrays(round_, run[:, None]), -1)
        m = seg + 1; i = np.arange(len(prof) - 1)[:, None] * m; j = np.arange(seg)[None]
        if sharp: i = i[::2]
        f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)])
        mk = np.asarray(mask, float); mk = (np.repeat(mk, 2)[1:-1] if sharp else mk) if mk.ndim else mk; mv = mk if mk.ndim == 0 else np.repeat(mk[:, None], m, 1).reshape(-1); rot = np.eye(3) if rot is None else np.asarray(rot); base = np.asarray(base, float)
        t = np.asarray(tint, float); t = np.repeat((np.repeat(t, 2, 0)[1:-1] if sharp else t)[:, None], m, 1).reshape(-1, 3) if t.ndim == 2 else t
        self.add(kind, p.reshape(-1, 3) @ rot.T + base, n.reshape(-1, 3) @ rot.T, uv.reshape(-1, 2), f, t, mv, g, shadow=shadow)
        for row, s, on in ((0, -1, cap[0]), (-1, 1, cap[1])):
            if not on or prof[row, 1] < 1e-3: continue
            q = p[row, :-1]; c = q.mean(0); vv = np.concatenate([q, c[None]]); tt = t if t.ndim == 1 else t[0 if row == 0 else -1]
            self.add(kind, vv @ rot.T + base, np.repeat((np.array([0, s, 0.0]) @ rot.T)[None], seg + 1, 0), vv[:, [0, 2]], [[w, (w + 1) % seg, seg] for w in range(seg)], tt, float(mk if mk.ndim == 0 else mk[row]), g)

    def tube(self, kind, pts, r, tint, seg=6, mask=0.0, g=None, wob=0.0, shadow=None):
        pts = np.asarray(pts, float); r = np.broadcast_to(np.asarray(r, float), (len(pts),)); d = unit(np.gradient(pts, axis=0)); ref = UP if np.abs(d[:, 1]).mean() < .8 else np.array([1.0, 0, 0]); s = unit(np.cross(d, ref)); u = np.cross(s, d)
        a = np.linspace(0, 2 * np.pi, seg + 1); ring = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None]; run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        k = 1.0
        if wob: q = pts[:, None] * .9 + ring * 1.3; k = (1 + wob * 2 * (fbm(q, 2, 5) - .5))[..., None]
        p = pts[:, None] + ring * r[:, None, None] * k; uv = np.stack(np.broadcast_arrays(*((a[None] * max(r.mean(), .02), run[:, None]) if kind in ("birch", "bark", "thatch") else (run[:, None], a[None] * max(r.mean(), .02)))), -1); m = seg + 1; i = np.arange(len(pts) - 1)[:, None] * m; j = np.arange(seg)[None]
        f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)]); t = np.asarray(tint, float); t = np.repeat(t[:, None], m, 1).reshape(-1, 3) if t.ndim == 2 else t
        self.add(kind, p.reshape(-1, 3), ring.reshape(-1, 3), uv.reshape(-1, 2), f, t, mask, g, shadow=shadow)

    def sheet(self, kind, p, tint, mask=0.0, g=None, flip=False, double=False, uv=None, **kw):
        r, c = p.shape[:2]; n = unit(np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0))); n = -n if flip else n
        if uv is None: su = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[0], axis=0), axis=1))]); sv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[:, 0], axis=0), axis=1))]); uv = np.stack(np.broadcast_arrays(su[None], sv[:, None]), -1)
        i = np.arange(r - 1)[:, None] * c; j = np.arange(c - 1)[None]; a = i + j; f = np.concatenate([np.stack([a, a + 1, a + c + 1], -1).reshape(-1, 3), np.stack([a, a + c + 1, a + c], -1).reshape(-1, 3)])
        t = np.asarray(tint, float); t = t.reshape(-1, 3) if t.ndim == 3 else t; k = np.asarray(mask, float); k = k.reshape(-1) if k.ndim == 2 else k
        for s in ((1, -1) if double else (1,)): self.add(kind, p.reshape(-1, 3), n.reshape(-1, 3) * s, np.asarray(uv).reshape(-1, 2), f, t, k, g, **kw)

    # --- snow ---------------------------------------------------------------------------------------------------------------------------
    def pillow(self, a, b, d, thick, seed=0, cover=None, nu=0, nv=0, tint=None, g=None, lump=.35, round_=None, sag=0.0, open_=(0, 0, 0, 0)):
        """Snow that lies on a flat or sloping piece: a is a corner, b and d its neighbours. It ends all round in a soft roll.
        cover(s, t) in metres: how far a spot lies inside the snow (negative = bare). open_: sides (a-b, b-c, c-d, d-a) without a roll."""
        a, b, d = (np.asarray(p, float) for p in (a, b, d)); u, v = b - a, d - a; lu, lv = np.linalg.norm(u), np.linalg.norm(v); n = unit(np.cross(v, u)); n = n if n[1] > 0 else -n; rd = round_ or thick
        nu = nu or int(np.clip(lu / max(thick * 1.1, .12), 4, 60)); nv = nv or int(np.clip(lv / max(thick * 1.1, .12), 4, 60)); ease = lambda k, L, o0, o1: np.unique(np.concatenate([np.linspace(0, 1, k + 1)] + ([[rd * .12 / L, rd * .45 / L]] if not o0 else []) + ([[1 - rd * .12 / L, 1 - rd * .45 / L]] if not o1 else [])).clip(0, 1).round(5))
        S, T = np.meshgrid(ease(nu, lu, open_[3], open_[1]) * lu, ease(nv, lv, open_[0], open_[2]) * lv); big = 1e3; e = np.minimum(np.minimum(S if not open_[3] else big, lu - S if not open_[1] else big), np.minimum(T if not open_[0] else big, lv - T if not open_[2] else big))
        if cover is not None: e = np.minimum(e, cover(S, T))
        q = np.clip(e / rd, 0, 1); h = np.sqrt(np.clip(1 - (1 - q) ** 2, 0, 1)); w = fbm(np.stack([S * 1.5, 0 * S + seed * 3.7, T * 1.5], -1), 2, seed % 97); h = thick * h * (1 + lump * (w - .5) * 2) - .012 * (e <= 0)
        P = a + S[..., None] / lu * u + T[..., None] / lv * v + h[..., None] * n - (sag * np.sin(np.pi * S / lu))[..., None] * UP; c = P.shape[1]; k = np.arange((P.shape[0] - 1) * c).reshape(-1, c)[:, :-1].ravel(); N = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); N = np.where((N @ n)[..., None] < 0, -N, N); f = np.concatenate([np.stack([k, k + 1, k + c + 1], 1), np.stack([k, k + c + 1, k + c], 1)])
        if cover is not None: on = (e > -.02).ravel(); f = f[on[f].any(1)]
        if len(f): used, inv = np.unique(f, return_inverse=True); self.add("snow", P.reshape(-1, 3)[used], N.reshape(-1, 3)[used], np.stack([S, T], -1).reshape(-1, 2)[used], inv.reshape(-1, 3), SNOW if tint is None else tint, 0.0, g, shadow=False)

    def cap(self, c, w, d, thick=.10, yaw=0.0, seed=0, g=None, over=.02, n=5):
        """A cushion of snow on something small; c is the middle of its top."""
        r_ = ry(yaw); c = np.asarray(c, float); q = lambda x, z: c + np.array([x * (w / 2 + over), -.004, z * (d / 2 + over)]) @ r_.T; self.pillow(q(-1, -1), q(1, -1), q(-1, 1), thick, seed, nu=max(2, int(n * min(1, w / .3))), nv=max(2, int(n * min(1, d / .3))), g=g, lump=.18, round_=min(thick * 1.3, min(w, d) * .5 + over))

    def heap(self, c, r, h, seed=0, g=None, squash=1.0, yaw=0.0, n=7, seg=16):
        """A mound: shovelled snow, a drift, the hat on a round post."""
        t = np.linspace(0, 1, n); a = np.linspace(0, 2 * np.pi, seg + 1); R_ = ry(yaw); c = np.asarray(c, float); k = 1 + .30 * (fbm(np.stack([np.cos(a) * 1.3 + seed, np.sin(a) * 1.3, 0 * a + seed * .7], -1), 2, 7) - .5); k[-1] = k[0]; rr = np.sin(t * np.pi / 2)[:, None] * k[None] * r; y = (h * np.cos(t * np.pi / 2) ** 1.1)[:, None] * np.ones(seg + 1); P = np.stack([rr * np.cos(a), y, rr * np.sin(a) * squash], -1); y_ = .16 * h * (fbm(P / max(r, .1) * 1.7 + seed, 2, 9) - .5); P[..., 1] += y_ * np.sin(t * np.pi)[:, None]; N = unit(np.stack([np.cos(a)[None] * np.sin(t * 1.45)[:, None] / r, np.cos(t * 1.45)[:, None] / h * np.ones(seg + 1), np.sin(a)[None] * np.sin(t * 1.45)[:, None] / r / squash], -1)); m = seg + 1; i = np.arange(n - 1)[:, None] * m; j = np.arange(seg)[None]; o = i + j
        self.add("snow", (P.reshape(-1, 3) @ R_.T) + c, N.reshape(-1, 3) @ R_.T, P.reshape(-1, 3)[:, [0, 2]], np.concatenate([np.stack([o, o + 1, o + m + 1], -1).reshape(-1, 3), np.stack([o, o + m + 1, o + m], -1).reshape(-1, 3)]), SNOW, 0.0, g, shadow=False)

    def spikes(self, a, b, n=8, lo=.10, hi=.45, r=.022, seed=0, g="rime", bunch=.6, seg=4):
        """Icicles along an edge from a to b: they hang in bunches."""
        q = np.random.default_rng(seed + 11); a, b = np.asarray(a, float), np.asarray(b, float); t = np.sort(q.random(n)); w = fbm(np.stack([t * np.linalg.norm(b - a) * 1.7, 0 * t + seed, 0 * t], -1), 2, 5); L = lo + (hi - lo) * np.clip(q.random(n) ** 1.7 * (1 - bunch) + bunch * np.clip((w - .32) * 2.2, 0, 1), 0, 1)
        for ti, l in zip(t, L): p = a + (b - a) * ti; k = r * (.55 + .9 * l / hi); pr = np.array([(0, k), (-.25 * l, k * .78), (-.62 * l, k * .42), (-l, .002)])[::-1]; self.lathe(0, p, pr, ICE * q.uniform(.92, 1.05), seg, g=g, cap=(False, False), phase=q.uniform(0, 6))

    def rock(self, c, size, tint, kind="rock", sub=2, rough=.32, mask=0.0, g=None, rot=None, top=None, cuts=6, shadow=True, moss=None):
        """A boulder with split faces. In the world group only a plain body of it throws the shadow."""
        v, f = ICO[sub]; o = R.uniform(0, 99, 3); d = 1 + rough * (fbm(v * 1.5 + o, 3) - .5) * 2
        for _ in range(cuts): n = unit(R.normal(size=3)); h = R.uniform(.62, .92); k = v @ n; d = np.where(k * d > h, h / np.maximum(k, .05), d)
        d = d + rough * .16 * (fbm(v * 5.0 + o, 2) - .5); p = v * d[:, None] * np.asarray(size, float) / 2; p = p @ (ry(R.uniform(0, 360)) if rot is None else rot).T; c = np.asarray(c, float)
        if top is not None: p[:, 1] = np.where(p[:, 1] > top - c[1], top - c[1] + (p[:, 1] - top + c[1]) * .06, p[:, 1])      # worn level by feet and sea
        a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = np.cross(b - a, e - a); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True)); n = np.zeros_like(p); [np.add.at(n, f[:, i], fn) for i in range(3)]; n = unit(n)
        t = np.clip(np.asarray(tint) * (.86 + .28 * noise3(v * 2.3 + o))[:, None], 0, 1); ax = np.abs(n).argmax(1); uv = np.where((ax == 1)[:, None], p[:, [0, 2]], np.where((ax == 0)[:, None], p[:, [2, 1]], p[:, [0, 1]]))
        q = len(ICO[1][0]); self.add(kind, p + c, n, uv, f, t, mask, g, shadow=(p[:q] * .985 + c, ICO[1][1]) if sub > 1 and shadow else False)

    def plate(self, kind, fr, poly, depth, tint, d0=0.0, mask=0.0, g=None, bevel=0.0, back=False, **kw):
        """A flat shape cut out of a board: poly in (s, y) of the frame, standing `depth` in front of d0."""
        P = np.asarray(poly, float)
        if ((P[:, 0] * np.roll(P[:, 1], -1)) - (np.roll(P[:, 0], -1) * P[:, 1])).sum() < 0: P = P[::-1]
        n = len(P); f = ears(P); e = np.roll(P, -1, 0) - P; en = unit(np.stack([e[:, 1], -e[:, 0]], 1)); top = P
        if bevel: vn = unit(en + np.roll(en, 1, 0)); top = P - vn * bevel
        self.add(kind, fr(top[:, 0], top[:, 1], np.full(n, d0 + depth)), np.repeat(fr.out[None], n, 0), P, f, tint, mask, g, **kw)
        if back: self.add(kind, fr(P[:, 0], P[:, 1], np.full(n, d0)), np.repeat(-fr.out[None], n, 0), P, f, tint, mask, g, **kw)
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
            self.box(kind, ((x0 + x1) / 2, top - thick / 2 + R.uniform(-.010, .006), (z0 + z1) / 2), (x1 - x0, thick, z1 - z0), tone(base, spread, hue), rx(R.uniform(-.45, .45)) @ rz(R.uniform(-.45, .45)), bevel=.016, jit=.003, drop="D", g=g, mask=mask)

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
            kind = GROUPS[key.split(".")[-1]][0]
            if kind in ("matter", "cloth") and "detail" not in key: a = list(refine(*[q.astype(float) for q in a[:5]], a[5], 9.0 if key == "far" else coarse if key == "town" else fine))
            out[key] = a
        return out
