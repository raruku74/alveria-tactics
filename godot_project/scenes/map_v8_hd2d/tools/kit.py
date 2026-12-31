"""Geometry kit (as in map_k7_hd2d) (NumPy only, from biome_02_valgant_hd2d_claude): walls with real openings, mouldings, chamfered blocks, drums, cloth, rocks.

Bricks are texture (tex.py), everything that makes a silhouette or catches an edge light is geometry. Large faces are cut
into a net of about 0.3 m, because the light is baked per vertex (bake.gd).
A vertex carries position, normal, uv in metres, tint (1 = the colour of the texture), mask, texture layer."""
import json, struct, io
import numpy as np
from tex import NAMES, rgb

R = np.random.default_rng(20261225)
UP = np.array([0.0, 1.0, 0.0])
LAYER = {n: i for i, n in enumerate(NAMES)}; LAYER["glow"] = 16
STONE = [LAYER[k] for k in ("plaster", "trim", "quay", "pave", "cobble", "tile", "brick", "rock")]


def unit(v): v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def rx(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def vary(t=1.0, spread=.08, hue=.02): return np.clip(np.asarray(t, float) * np.ones(3) * R.uniform(1 - spread, 1 + spread) * (1 + R.normal(0, hue) * np.array([1, 0, -1])), .02, 1.98)


class Frame:
    """A wall plane: s to the right, y up, d out of the wall."""
    def __init__(self, o, right):
        self.o = np.asarray(o, float); self.r = unit(right); self.out = np.cross(self.r, UP); self.m = np.stack([self.r, UP, self.out], 1)

    def __call__(self, s, y, d=0.0):
        s, y, d = np.broadcast_arrays(np.asarray(s, float), np.asarray(y, float), np.asarray(d, float)); return self.o + s[..., None] * self.r + y[..., None] * UP + d[..., None] * self.out


def south(z, x=0.0): return Frame((x, 0, z), (1, 0, 0))
def north(z, x=0.0): return Frame((x, 0, z), (-1, 0, 0))
def west(x, z=0.0): return Frame((x, 0, z), (0, 0, 1))
def east(x, z=0.0): return Frame((x, 0, z), (0, 0, -1))


def _hash(q, seed): n = (q[..., 0] * 374761393 + q[..., 1] * 668265263 + q[..., 2] * 2147483647 + seed * 1274126177) & 0xffffffff; n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff; return ((n ^ (n >> 16)) & 0xffff) / 65535.0


def noise3(p, seed=0):
    p = np.asarray(p, float); i = np.floor(p).astype(np.int64); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for o in np.ndindex(2, 2, 2): out = out + _hash(i + np.array(o), seed) * np.prod(np.where(np.array(o) == 1, f, 1 - f), -1)
    return out


def fbm(p, o=3, seed=0):
    p = np.asarray(p, float); a, s, t = 1.0, 0.0, 0.0
    for k in range(o): s = s + a * noise3(p * 2 ** k + 17.3 * k, seed + k); t += a; a *= .5
    return s / t


def ears(P):
    P = np.asarray(P, float); ix = list(range(len(P))); out = []; guard = 0; cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    while len(ix) > 3 and guard < 4000:
        guard += 1
        for k in range(len(ix)):
            i, j, l = ix[k - 1], ix[k], ix[(k + 1) % len(ix)]
            if cr(P[i], P[j], P[l]) <= 1e-12 or any(m not in (i, j, l) and cr(P[i], P[j], P[m]) > -1e-12 and cr(P[j], P[l], P[m]) > -1e-12 and cr(P[l], P[i], P[m]) > -1e-12 for m in ix): continue
            out.append([i, j, l]); ix.pop(k); break
        else: ix.pop(0)
    return np.array(out + [ix[:3]])


# --- a chamfered box, cut into a net along its long sides; its topology is kept per number of cuts ------------------------------
_BOX = {}
_FACE = {"L": (0, -1), "R": (0, 1), "D": (1, -1), "U": (1, 1), "B": (2, -1), "F": (2, 1)}


def _box(nd, drop):
    key = (nd, drop)
    if key in _BOX: return _BOX[key]
    gone = {_FACE[c] for c in drop}; at = {}; S = []; T = []; F = []; NN = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            if (a, s) in gone: continue
            base = len(S)
            for i in range(nd[b] + 1):
                for j in range(nd[c] + 1):
                    k = [0] * 3; k[a], k[b], k[c] = s, i, j; at[(a, s, k[0], k[1], k[2])] = len(S); f = [0.0] * 3; t = [0.0] * 3; f[a] = s; t[b] = -1 + 2 * i / nd[b]; t[c] = -1 + 2 * j / nd[c]; S.append(f); T.append(t); n = [0.0] * 3; n[a] = s; NN.append(n)
            w = nd[c] + 1
            for i in range(nd[b]):
                for j in range(nd[c]): q = base + i * w + j; F += [[q, q + w, q + w + 1], [q, q + w + 1, q + 1]]
        for sb in (-1, 1):
            for sc in (-1, 1):
                if (b, sb) in gone or (c, sc) in gone: continue
                def v(face, i): k = [0] * 3; k[a] = i; k[b] = sb if face == b else (0 if sb < 0 else nd[b]); k[c] = sc if face == c else (0 if sc < 0 else nd[c]); return (face, sb if face == b else sc, k[0], k[1], k[2])
                _BOX.setdefault("todo", []).append([v(b, i) for i in range(nd[a] + 1)] + [None] + [v(c, i) for i in range(nd[a] + 1)])
    for row in _BOX.pop("todo", []):
        m = row.index(None); p, q = [at[x] for x in row[:m]], [at[x] for x in row[m + 1:]]
        for i in range(m - 1): F += [[p[i], p[i + 1], q[i + 1]], [p[i], q[i + 1], q[i]]]
    for s in np.ndindex(2, 2, 2):
        g = [1 if x else -1 for x in s]
        if any((a, g[a]) in gone for a in range(3)): continue
        tri = []
        for a in range(3): k = [0 if g[i] < 0 else nd[i] for i in range(3)]; k[a] = g[a]; tri.append(at[(a, g[a], *k)])
        F.append(tri)
    _BOX[key] = (np.array(S), np.array(T), np.array(NN), np.array(F)); return _BOX[key]


def _orient(v, f, n):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; flip = (np.cross(b - a, c - a) * (n[f[:, 0]] + n[f[:, 1]] + n[f[:, 2]])).sum(1) > 0; f = f.copy(); f[flip] = f[flip][:, ::-1]; return f


def _ico(n):
    t = (1 + 5 ** .5) / 2; v = unit(np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]))
    f = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    for _ in range(n):
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); m = len(v) + inv.reshape(-1).reshape(3, -1).T; v = np.concatenate([v, unit(v[u].sum(1))])
        f = np.concatenate([np.stack([f[:, 0], m[:, 0], m[:, 2]], 1), np.stack([f[:, 1], m[:, 1], m[:, 0]], 1), np.stack([f[:, 2], m[:, 2], m[:, 1]], 1), m])
    return v, f


ICO = [_ico(i) for i in range(4)]


class Hole:
    """An opening: middle, sill, width, height; pointed, round or square head."""
    def __init__(self, c, y, w, h, head="pointed"):
        self.c, self.y, self.w, self.h, self.head = c, y, w, h, head; r = w * .85 if head == "pointed" else w * .5; self.r = r; self.rise = 0 if head == "square" else np.sqrt(r * r - (r - w / 2) ** 2); self.spring = y + h - self.rise

    def top(self, s):
        if self.head == "square": return np.full_like(np.asarray(s, float), self.y + self.h)
        o = np.abs(np.asarray(s, float) - self.c); return self.spring + np.sqrt(np.clip(self.r ** 2 - (o + self.r - self.w / 2) ** 2, 0, None))

    def outline(self, n=9, sill=False):
        """From the right foot over the head to the left foot."""
        a1 = np.arctan2(self.rise, self.r - self.w / 2) if self.rise else 0; a = np.linspace(0, a1, n); r = np.stack([self.c + self.w / 2 - self.r + self.r * np.cos(a), self.spring + self.r * np.sin(a)], 1) if self.rise else np.array([[self.c + self.w / 2, self.y + self.h]])
        l = np.stack([2 * self.c - r[:, 0], r[:, 1]], 1)[::-1]; k = max(1, int((self.spring - self.y) / .4)); j = np.linspace(self.y, self.spring, k + 1)[:-1]
        rj = np.stack([0 * j + self.c + self.w / 2, j], 1); lj = np.stack([0 * j + self.c - self.w / 2, j], 1)[::-1]; return np.concatenate([rj, r, l[1:] if self.rise else l, lj])

    def grow(self, k): return Hole(self.c, self.y, self.w + 2 * k, self.h + k * (1.25 if self.head == "pointed" else 1), self.head)


# profiles of mouldings, (out, up) in units of the size
CORNICE = np.array([(0, 0), (.18, .04), (.26, .20), (.52, .34), (.62, .52), (.62, .60), (1.0, .66), (1.0, .90), (.90, 1.0), (-.6, 1.0)])
STRING = np.array([(0, 0), (.45, .25), (1.0, .42), (1.0, .72), (.35, 1.0), (0, 1.0)])
PLINTH = np.array([(1.0, -.2), (1.0, .55), (.72, .74), (.60, .78), (.32, .96), (0, 1.0)])
ROLL = np.array([(0, 0), (.0, .55), (.22, .80), (.50, 1.0), (.78, .80), (1.0, .55), (1.0, 0)])
ORDER = np.array([(0, -1.2), (0, .40), (.16, .72), (.38, .82), (.55, .70), (.62, .42), (.74, .42), (.80, .62), (.94, .62), (1.0, .30), (1.0, 0)])


class Kit:
    def __init__(self): self.parts = {}; self.at = None; self.g = "world"; self.res = .34; self.turn = False; self.coarse = False

    def add(self, mat, v, n, uv, f, tint=1.0, mask=0.0, g=None, lock=False, layer=None, blend=None):
        v = np.asarray(v, float).reshape(-1, 3); n = unit(np.asarray(n, float).reshape(-1, 3)); uv = np.array(uv, float).reshape(-1, 2); f = np.asarray(f, int).reshape(-1, 3)
        if self.at is not None: v = v @ self.at[0].T + self.at[1]; n = n @ self.at[0].T
        if not lock: uv = uv + np.round(R.random(2) * 1024) / 256
        t = np.broadcast_to(np.asarray(tint, float).reshape(-1, 1) if np.ndim(tint) == 1 and len(np.asarray(tint)) == len(v) and len(v) != 3 else np.asarray(tint, float), v.shape); m = np.broadcast_to(np.asarray(mask, float).reshape(-1) if np.ndim(mask) else mask, (len(v),)); l = LAYER[mat] if layer is None else layer
        self.parts.setdefault(g or self.g, []).append((v, n, uv, t.copy(), m.copy(), np.full(len(v), l), np.full(len(v), l if blend is None else LAYER[blend[0]]), np.zeros(len(v)) if blend is None else np.asarray(blend[1], float).reshape(-1), _orient(v, f, n)))

    def grid(self, mat, P, uv=None, tint=1.0, mask=0.0, g=None, flip=False, double=False, lock=False, n=None, keep=None, blend=None):
        P = np.asarray(P, float); r, c = P.shape[:2]
        if n is None:
            n = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); n = -n if flip or np.nanmean(n[..., 1]) < -.5 else n          # ground always faces up
        if uv is None: a = np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0); b = np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1); uv = np.stack(np.meshgrid(np.r_[0, np.cumsum(a)], np.r_[0, np.cumsum(b)]), -1)
        i = np.arange(r - 1)[:, None] * c + np.arange(c - 1)[None]
        if keep is not None: i = i[keep]
        i = i.ravel(); f = np.concatenate([np.stack([i, i + 1, i + c + 1], 1), np.stack([i, i + c + 1, i + c], 1)]); fl = lambda a: np.asarray(a, float).reshape(-1, 3) if np.ndim(a) == 3 else a; k = np.asarray(mask, float).reshape(-1) if np.ndim(mask) == 2 else mask
        for s in ((1, -1) if double else (1,)): self.add(mat, P.reshape(-1, 3), n.reshape(-1, 3) * s, np.asarray(uv).reshape(-1, 2), f, fl(tint), k, g, lock, None, blend)

    def panel(self, mat, fr, s0, s1, y0, y1, d=0.0, tint=1.0, g=None, res=None, batter=0.0, mask=0.0, uvo=None):
        """Plain piece of wall; batter = metres it leans out per metre down."""
        if s1 - s0 < 1e-3 or y1 - y0 < 1e-3: return
        res = res or self.res; S, Y = np.meshgrid(np.linspace(s0, s1, max(1, int(np.ceil((s1 - s0) / res))) + 1), np.linspace(y0, y1, max(1, int(np.ceil((y1 - y0) / res))) + 1)); D = d + batter * (y1 - Y); o = np.zeros(2) if uvo is None else np.asarray(uvo)
        n = np.broadcast_to(unit(fr.out + UP * batter), S.shape + (3,)); self.grid(mat, fr(S, Y, D), (np.stack([-Y, S], -1) if self.turn else np.stack([S, -Y], -1)) + o, tint, mask, g, n=n, lock=uvo is not None)

    def wall(self, mat, fr, s0, s1, y0, y1, holes=(), d=0.0, tint=1.0, g=None, res=None, mask=0.0, uvo=None):
        """A wall with openings; the brick pattern runs on undisturbed."""
        res = res or self.res; uvo = np.round(R.random(2) * 1024) / 256 if uvo is None else uvo; x = s0
        for h in sorted(holes, key=lambda h: h.c):
            a, b = h.c - h.w / 2, h.c + h.w / 2; self.panel(mat, fr, x, a, y0, y1, d, tint, g, res, 0, mask, uvo); x = b
            if h.y > y0 + .01: self.panel(mat, fr, a, b, y0, h.y, d, tint, g, res, 0, mask, uvo)
            k = max(6, int(h.w / res) * 2) if h.rise else max(1, int(h.w / res)); s = h.c - h.w / 2 * np.cos(np.linspace(0, np.pi, k + 1)) if h.rise else np.linspace(a, b, k + 1); lo = h.top(s); m = max(1, int(np.ceil((y1 - h.y - h.h) / res))); t = np.linspace(0, 1, m + 1)[:, None]; Y = lo[None] * (1 - t) + y1 * t; S = np.broadcast_to(s, Y.shape)
            self.grid(mat, fr(S, Y, d), (np.stack([-Y, S], -1) if self.turn else np.stack([S, -Y], -1)) + uvo, tint, mask, g, n=np.broadcast_to(fr.out, S.shape + (3,)), lock=True)
        self.panel(mat, fr, x, s1, y0, y1, d, tint, g, res, 0, mask, uvo)

    def reveal(self, mat, fr, h, d0, d1, tint=1.0, g=None, sill=True, mask=0.0):
        """The inside of an opening from depth d0 back to d1."""
        o = h.outline(); k = max(1, int(np.ceil(abs(d0 - d1) / self.res))); t = np.linspace(d0, d1, k + 1); P = fr(o[None, :, 0], o[None, :, 1], t[:, None]); e = unit(np.gradient(o, axis=0)); n = -(e[:, 1:] * fr.r - e[:, :1] * UP); run = np.r_[0, np.cumsum(np.hypot(*np.diff(o, axis=0).T))]
        self.grid(mat, P, np.stack(np.broadcast_arrays(t[:, None], -run[None]), -1), tint, mask, g, n=np.broadcast_to(n, P.shape))
        if sill: S, D = np.meshgrid(np.linspace(h.c - h.w / 2, h.c + h.w / 2, max(2, int(h.w / self.res) + 1)), t); self.grid(mat, fr(S, h.y, D), np.stack([S, D], -1), tint, mask, g, n=np.broadcast_to(UP, S.shape + (3,)))

    def fill(self, mat, fr, h, d, tint=1.0, mask=0.0, g=None, rows=None):
        """A pane or a door that closes an opening."""
        k = max(4, int(h.w / .3) * 2); s = np.linspace(h.c - h.w / 2, h.c + h.w / 2, k + 1); top = h.top(s); m = rows or max(1, int(h.h / .5)); t = np.linspace(0, 1, m + 1)[:, None]; Y = h.y + (top - h.y)[None] * t; S = np.broadcast_to(s, Y.shape); self.grid(mat, fr(S, Y, d), np.stack([-Y, S], -1) if self.turn else np.stack([S, -Y], -1), tint, mask, g, n=np.broadcast_to(fr.out, S.shape + (3,)))

    def sweep(self, mat, P, A, B, prof, size, tint=1.0, g=None, mask=0.0, closed=False, caps=False):
        """Draws a profile (out, up) along a line; A and B are the two directions of the profile at every point."""
        P, A, B = (np.asarray(x, float) for x in (P, A, B)); size = np.broadcast_to(size, (2,)); prof = np.asarray(prof, float)
        if self.coarse and len(prof) > 5: prof = prof[np.unique(np.r_[0, 1, np.arange(3, len(prof) - 1, 3), len(prof) - 1])]
        if closed: P, A, B = (np.concatenate([x, x[:1]]) for x in (P, A, B))
        L = np.linalg.norm(np.diff(P, axis=0), axis=1); Q = [[], [], []]
        for i, l in enumerate(L):
            k = max(1, int(np.ceil(l / (self.res * (3 if self.coarse else 1)))))
            for j in range(k):
                for q, x in zip(Q, (P, A, B)): q.append(x[i] + (x[i + 1] - x[i]) * j / k)
        P, A, B = (np.array(q + [x[-1]]) for q, x in zip(Q, (P, A, B))); run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; pr = np.asarray(prof, float) * size; v = 0.0; mid = pr.mean(0); area = ((pr[:, 0] * np.roll(pr[:, 1], -1)) - (np.roll(pr[:, 0], -1) * pr[:, 1])).sum(); sg = 1 if area > 0 else -1
        for j in range(len(pr) - 1):
            a, b = pr[j], pr[j + 1]; e = b - a; l = np.hypot(*e)
            if l < 1e-6: continue
            nn = np.array([e[1], -e[0]]) / l * sg; G = np.stack([P + A * a[0] + B * a[1], P + A * b[0] + B * b[1]]); N = np.broadcast_to(unit(A * nn[0] + B * nn[1]), G.shape); self.grid(mat, G, np.stack(np.broadcast_arrays(run[None], np.array([[v], [v + l]])), -1), tint, mask, g, n=N); v += l
        if caps:
            f = ears(pr)
            for i, s in ((0, -1), (-1, 1)): t = unit(np.cross(A[i], B[i])); t = t * s * np.sign((t * (P[-1] - P[0])).sum() + 1e-9); self.add(mat, P[i] + pr[:, :1] * A[i] + pr[:, 1:] * B[i], np.broadcast_to(t, (len(pr), 3)), pr, f, tint, mask, g)

    def around(self, h, fr, d=0.0, n=9):
        """Line and directions for a moulding round an opening."""
        o = h.outline(max(3, n // 2) if self.coarse else n); e = unit(np.diff(o, axis=0)); e0 = np.concatenate([e[:1], e]); e1 = np.concatenate([e, e[-1:]]); q = lambda e: np.stack([e[:, 1], -e[:, 0]], 1); a = q(e0) + q(e1); a = unit(a); a = a / np.maximum((a * q(e0)).sum(1, keepdims=True), .5); return fr(o[:, 0], o[:, 1], d), a[:, :1] * fr.r + a[:, 1:] * UP, np.broadcast_to(fr.out, (len(o), 3))

    def ledge(self, mat, pts, y, prof, size, tint=1.0, g=None, closed=False, mask=0.0, caps=True):
        """A horizontal moulding along points (x, z); its face looks to the right of the way (walking along +x: to +z)."""
        p = np.asarray(pts, float); m = len(p); q = lambda e: np.stack([-e[:, 1], e[:, 0]], 1)
        if closed: e1 = unit(np.roll(p, -1, 0) - p); e0 = np.roll(e1, 1, 0)
        else: e = unit(np.diff(p, axis=0)); e0 = np.concatenate([e[:1], e]); e1 = np.concatenate([e, e[-1:]])
        a = unit(q(e0) + q(e1)); a = a / np.maximum((a * q(e0)).sum(1, keepdims=True), .4); A = np.stack([a[:, 0], 0 * a[:, 0], a[:, 1]], 1); self.sweep(mat, np.stack([p[:, 0], np.full(m, y), p[:, 1]], 1), A, np.broadcast_to(UP, (m, 3)), prof, size, tint, g, mask, closed, caps and not closed)

    def box(self, mat, c, size, tint=1.0, rot=None, bevel=.02, jit=0.0, drop="", mask=0.0, g=None, ga=None, cut=None):
        h = np.asarray(size, float) / 2; b = min(bevel, h.min() * .45); nd = tuple(max(1, int(round(2 * x / (1.8 if self.coarse else cut or .55)))) for x in h); S, T, N, f = _box(nd, drop)
        if self.coarse and not drop: b = 0.0; f = f[:4 * (nd[0] * nd[1] + nd[1] * nd[2] + nd[2] * nd[0])]                     # far away an edge needs no bevel
        p = np.where(S != 0, S * h, T * (h - b))
        if jit: q = R.uniform(-jit, jit, (2, 2, 2, 3)); i = (p > 0).astype(int); p = p + q[i[:, 0], i[:, 1], i[:, 2]] if max(nd) == 1 else p
        ga = (int(np.argmax(size)) if mat in ("timber",) else 0) if ga is None else ga; ax = np.abs(N).argmax(1); u = np.where(ax == ga, (ga + 1) % 3, ga); w = 3 - ax - u; i = np.arange(len(p)); uv = np.stack([p[i, u], -p[i, w]], 1); n = N
        if rot is not None: p, n = p @ np.asarray(rot).T, N @ np.asarray(rot).T
        self.add(mat, p + np.asarray(c, float), n, uv, f, tint, mask, g)

    def beam(self, mat, a, b, w, h, tint=1.0, up=UP, bevel=.012, mask=0.0, g=None, drop=""):
        a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); d = (b - a) / max(L, 1e-6); s = np.cross(d, np.asarray(up, float))
        if np.linalg.norm(s) < .05: s = np.cross(d, [0.0, 0, 1])
        s = unit(s); self.box(mat, (a + b) / 2, (L, h, w), tint, np.stack([d, np.cross(s, d), s], 1), bevel, mask=mask, g=g, ga=0, drop=drop)

    def lathe(self, mat, base, prof, tint=1.0, seg=16, rot=None, mask=0.0, g=None, cap=(True, True), flat=False, phase=0.0, squash=1.0, lobes=0, deep=0.0, fine=None):
        """Turned body: prof = (height, radius). flat = faceted (towers with few sides)."""
        prof = np.asarray(prof, float); base = np.asarray(base, float); rot = np.eye(3) if rot is None else np.asarray(rot); k = 1 if not flat else 2; res = fine or self.res
        for j in range(len(prof) - 1):
            (y0, r0), (y1, r1) = prof[j], prof[j + 1]; l = np.hypot(y1 - y0, r1 - r0)
            if l < 1e-6: continue
            m = max(1, int(np.ceil(l / res))); t = np.linspace(0, 1, m + 1)[:, None]; dy, dr = (y1 - y0) / l, (r1 - r0) / l; rad = r0 + (r1 - r0) * t; yy = y0 + (y1 - y0) * t; mk = mask if np.ndim(mask) == 0 else np.broadcast_to(mask[j] + (mask[j + 1] - mask[j]) * t, (m + 1, 1))
            def ring(a, na, u):
                q = 1 + deep * (np.abs(np.cos(a * lobes / 2)) - .5) if lobes else 1.0; P = np.stack([rad * q * np.cos(a), np.broadcast_to(yy, (m + 1, len(a))), rad * q * np.sin(a) * squash], -1); n = np.stack([np.cos(na) * dy, 0 * na - dr, np.sin(na) * dy], -1); v = (y0 - prof[0, 0]) + l * t
                self.grid(mat, P @ rot.T + base, np.stack(np.broadcast_arrays(u[None], -v), -1), tint, mk if np.ndim(mk) == 0 else np.broadcast_to(mk, P.shape[:2]), g, n=np.broadcast_to(n @ rot.T, P.shape))
            rm = max(prof[:, 1].max(), .03)
            if flat:
                for i in range(seg):
                    a0, a1 = phase + 2 * np.pi * i / seg, phase + 2 * np.pi * (i + 1) / seg; w = 2 * rm * np.sin(np.pi / seg); c = max(1, int(np.ceil(w / res))); s = np.linspace(0, 1, c + 1); X = np.cos(a0) * (1 - s) + np.cos(a1) * s; Z = np.sin(a0) * (1 - s) + np.sin(a1) * s; am = (a0 + a1) / 2
                    P = np.stack([rad * X, np.broadcast_to(yy, (m + 1, c + 1)), rad * Z], -1); n = np.array([np.cos(am) * dy, -dr, np.sin(am) * dy]); v = (y0 - prof[0, 0]) + l * t; self.grid(mat, P @ rot.T + base, np.stack(np.broadcast_arrays((s * w)[None], -v), -1), tint, mask if np.ndim(mask) == 0 else 0.0, g, n=np.broadcast_to(n @ rot.T, P.shape))
            else: a = np.linspace(0, 2 * np.pi, seg + 1) + phase; ring(a, a, (a - phase) * rm)
        for row, s, on in ((0, -1, cap[0]), (-1, 1, cap[1])):
            y, r = prof[row]
            if not on or r < 1e-3: continue
            a = np.linspace(0, 2 * np.pi, seg + 1)[:-1] + phase; q = np.stack([r * np.cos(a), 0 * a + y, r * np.sin(a) * squash], -1); q = np.concatenate([q, [[0, y, 0]]]); self.add(mat, q @ rot.T + base, np.broadcast_to(np.array([0, s, 0.0]) @ rot.T, q.shape), q[:, [0, 2]], [[i, (i + 1) % seg, seg] for i in range(seg)], tint, mask if np.ndim(mask) == 0 else float(mask[row]), g)

    def tube(self, mat, pts, r, tint=1.0, seg=8, mask=0.0, g=None):
        pts = np.asarray(pts, float); r = np.broadcast_to(np.asarray(r, float), (len(pts),)); d = unit(np.gradient(pts, axis=0)); ref = UP if np.abs(d[:, 1]).mean() < .8 else np.array([1.0, 0, 0]); s = unit(np.cross(d, ref)); u = np.cross(s, d); a = np.linspace(0, 2 * np.pi, seg + 1); ring = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None]; run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        self.grid(mat, pts[:, None] + ring * r[:, None, None], np.stack(np.broadcast_arrays(run[:, None], a[None] * r.mean()), -1), tint, mask if np.ndim(mask) == 0 else np.broadcast_to(np.asarray(mask)[:, None], (len(pts), seg + 1)), g, n=ring)

    def pipe(self, mat, pts, r, tint=1.0, seg=12, g=None, flange=1.1, mask=0.0):
        """Iron pipe with rounded knees and flanges."""
        p = np.asarray(pts, float); Q = [p[0]]
        for i in range(1, len(p) - 1):
            a, b = unit(p[i - 1] - p[i]), unit(p[i + 1] - p[i]); k = min(r * 1.8, np.linalg.norm(p[i] - p[i - 1]) * .45, np.linalg.norm(p[i] - p[i + 1]) * .45); s, e = p[i] + a * k, p[i] + b * k; Q += [s * (1 - t) ** 2 + 2 * p[i] * t * (1 - t) + e * t * t for t in np.linspace(0, 1, 6)]
        Q.append(p[-1]); D = [Q[0]]
        for a, b in zip(Q, Q[1:]): n = max(1, int(np.linalg.norm(np.subtract(b, a)) / .5)); D += [np.asarray(a) + (np.asarray(b) - a) * j / n for j in range(1, n + 1)]
        self.tube(mat, D, r, tint, seg, mask, g)
        for a, b in zip(p, p[1:]):
            L = np.linalg.norm(b - a); d = (b - a) / L; n = max(1, int(L / flange))
            for j in range(n + 1): c = a + d * min(max(L * j / max(n, 1), r * 1.9), L - r * 1.9 if L > r * 4 else L * .5); self.tube("iron", [c - d * .035, c - d * .034, c + d * .034, c + d * .035], [r, r * 1.24, r * 1.24, r], np.asarray(tint) * 1.15, seg, mask, g)

    def rock(self, c, size, tint=1.0, mat="rock", sub=1, rough=.32, g=None, mask=0.0, rot=None):
        v, f = ICO[sub]; o = R.uniform(0, 99, 3); d = 1 + rough * (fbm(v * 1.5 + o, 2) - .5) * 2
        for _ in range(5): n = unit(R.normal(size=3)); h = R.uniform(.62, .92); k = v @ n; d = np.where(k * d > h, h / np.maximum(k, .05), d)
        p = v * d[:, None] * np.asarray(size, float) / 2 @ (ry(R.uniform(0, 360)) if rot is None else rot).T; a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = np.cross(b - a, e - a); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True)); n = np.zeros_like(p); [np.add.at(n, f[:, i], fn) for i in range(3)]; ax = np.abs(n).argmax(1); uv = np.where((ax == 1)[:, None], p[:, [0, 2]], np.where((ax == 0)[:, None], p[:, [2, 1]], p[:, [0, 1]])); self.add(mat, p + np.asarray(c, float), n, uv, f, tint, mask, g)

    def plate(self, mat, fr, poly, depth=0.0, tint=1.0, d0=0.0, mask=0.0, g=None, bevel=0.0, back=False):
        P = np.asarray(poly, float)
        if ((P[:, 0] * np.roll(P[:, 1], -1)) - (np.roll(P[:, 0], -1) * P[:, 1])).sum() < 0: P = P[::-1]; mask = mask if np.ndim(mask) == 0 else np.asarray(mask)[::-1]
        n = len(P); f = ears(P); e = np.roll(P, -1, 0) - P; en = unit(np.stack([e[:, 1], -e[:, 0]], 1)); top = P - unit(en + np.roll(en, 1, 0)) * bevel; self.add(mat, fr(top[:, 0], top[:, 1], d0 + depth), np.broadcast_to(fr.out, (n, 3)), P * [1, -1], f, tint, mask, g)
        if back: self.add(mat, fr(P[:, 0], P[:, 1], d0), np.broadcast_to(-fr.out, (n, 3)), P * [1, -1], f, tint, mask, g)
        if depth > 0:
            i = np.arange(n); q = np.concatenate([P, np.roll(P, -1, 0), np.roll(P, -1, 0), P]); dd = np.r_[np.full(2 * n, d0), np.full(2 * n, d0 + depth - bevel)]; nn = np.tile(en[:, :1] * fr.r + en[:, 1:] * UP, (4, 1)); L = np.linalg.norm(e, axis=1); z = np.zeros(n); uv = np.concatenate([np.stack([z, z], 1), np.stack([L, z], 1), np.stack([L, z + depth], 1), np.stack([z, z + depth], 1)]); F = np.concatenate([np.stack([i, i + n, i + 2 * n], 1), np.stack([i, i + 2 * n, i + 3 * n], 1)]); k = 0.0 if np.ndim(mask) else mask
            self.add(mat, fr(q[:, 0], q[:, 1], dd), nn, uv, F, tint, k, g)
            if bevel: q = np.concatenate([P, np.roll(P, -1, 0), np.roll(top, -1, 0), top]); dd = np.r_[np.full(2 * n, d0 + depth - bevel), np.full(2 * n, d0 + depth)]; self.add(mat, fr(q[:, 0], q[:, 1], dd), unit(nn + fr.out), uv, F, np.asarray(tint) * 1.12, k, g)

    def chain(self, a, b, tint=1.0, sag=0.0, link=.11, r=.016, g=None):
        a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(2, int(L / (link * .74))); t = (np.arange(n) + .5) / n; c = a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP); d = unit(np.gradient(c, axis=0)); k = np.linspace(0, 2 * np.pi, 9)
        for i in range(n): s = unit(np.cross(d[i], UP if abs(d[i][1]) < .9 else [1.0, 0, 0])); q = s if i % 2 else np.cross(s, d[i]); self.tube("iron", c[i] + np.cos(k)[:, None] * d[i] * link * .5 + np.sin(k)[:, None] * q * link * .27, r, tint, 4, 0, g)

    def merged(self):
        out = {}
        for key, lst in self.parts.items(): o = np.cumsum([0] + [len(p[0]) for p in lst]); out[key] = [np.concatenate([p[i] for p in lst]) for i in range(8)] + [np.concatenate([p[8] + k for p, k in zip(lst, o)])]
        return out


def tangents(V, N, UV, F):
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; u1, u2 = UV[F[:, 1]] - UV[F[:, 0]], UV[F[:, 2]] - UV[F[:, 0]]; e1, e2 = b - a, c - a; det = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]; ok = np.abs(det) > 1e-10; r = np.where(ok, 1 / np.where(ok, det, 1), 0)[:, None]; T = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) * r; B = (e2 * u1[:, :1] - e1 * u2[:, :1]) * r; T, B = unit(T) * ok[:, None], unit(B) * ok[:, None]
    t, s = np.zeros_like(V), np.zeros_like(V)
    for i in range(3):
        for k in range(3): t[:, k] += np.bincount(F[:, i], T[:, k], len(V)); s[:, k] += np.bincount(F[:, i], B[:, k], len(V))
    t = t - N * (t * N).sum(1, keepdims=True); bad = np.linalg.norm(t, axis=1) < 1e-6; t[bad] = np.cross(N[bad], [.3, .8, .5]); t = unit(t); return np.concatenate([t, np.where((np.cross(N, t) * s).sum(1) < 0, -1.0, 1.0)[:, None]], 1)


def glb(path):
    """Reads one model with one JPEG: positions, normals, uv, triangles, picture."""
    from PIL import Image
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); bin_ = b[28 + n:]; T = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}; K = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    def acc(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = K[a["type"]]; dt = np.dtype(T[a["componentType"]]); o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0); return (np.frombuffer(bin_, dt, a["count"] * k, o).reshape(-1, k) if st in (0, dt.itemsize * k) else np.stack([np.frombuffer(bin_, dt, k, o + st * q) for q in range(a["count"])])).copy()
    P = j["meshes"][0]["primitives"][0]; A = P["attributes"]; f = acc(P["indices"]).reshape(-1, 3).astype(int); v = acc(A["POSITION"]).astype(float); uv = acc(A["TEXCOORD_0"]).astype(float)
    if "NORMAL" in A: nn = acc(A["NORMAL"]).astype(float)
    else: fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); nn = np.zeros_like(v); [np.add.at(nn, f[:, i], fn) for i in range(3)]
    im = j["images"][j["textures"][j["materials"][P.get("material", 0)]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]; w = j["bufferViews"][im["bufferView"]]; return v, unit(nn), uv, f, Image.open(io.BytesIO(bin_[w.get("byteOffset", 0):w.get("byteOffset", 0) + w["byteLength"]])).convert("RGB")
