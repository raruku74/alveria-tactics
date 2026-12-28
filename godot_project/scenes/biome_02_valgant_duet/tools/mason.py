"""Geometry kernel of the Valgant stage: chamfered blocks, beams, lathes, tubes, sheets, rocks, extrusions, gothic
openings and masonry walls (NumPy only). world.py lays the fortress out with it, bake.py lights the result.

Every vertex carries: position, normal, uv in metres (u along the grain), tint (sRGB), mask 0..1 and a material kind.
Everything is added to a named group; groups become chunks, moving parts or replaceable slots."""
import numpy as np

R = np.random.default_rng(20261225)
KIND = dict(stone=0, pave=1, wood=2, iron=3, brick=4, gravel=5, roof=6, coal=7, cloth=8, gold=9, glow=10, rock=11, leaf=12)
UP = np.array([0.0, 1.0, 0.0])


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def tone(base, spread=.10, hue=.022):
    base = np.asarray(base, float)
    return np.clip(base * R.uniform(1 - spread, 1 + spread) * (1 + R.uniform(-hue, hue, 3)), .01, 1)


def rx(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(d): a = np.radians(d); c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


class Frame:
    """A local wall plane: s runs to the right, y up, d out of the wall."""
    def __init__(self, o, right):
        self.o = np.asarray(o, float); self.r = unit(right); self.out = np.cross(self.r, UP)
        self.m = np.stack([self.r, UP, self.out], 1)

    def __call__(self, s, y, d=0.0):
        s, y, d = np.broadcast_arrays(s, y, d)
        return self.o + s[..., None] * self.r + y[..., None] * UP + d[..., None] * self.out


def south(x, y, z): return Frame((x, y, z), (1, 0, 0))
def west(x, y, z): return Frame((x, y, z), (0, 0, 1))
def north(x, y, z): return Frame((x, y, z), (-1, 0, 0))
def east(x, y, z): return Frame((x, y, z), (0, 0, -1))


# --- chamfered block ---------------------------------------------------------------------------------------------------
_S = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)       # 8 corners, 3 vertices each
_N = np.repeat(_S[:, None], 3, 1) * np.eye(3)[None]
_FACE = {"L": (0, -1), "R": (0, 1), "D": (1, -1), "U": (1, 1), "B": (2, -1), "F": (2, 1)}
_CACHE = {}


def _orient(v, f, n):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    flip = (np.cross(b - a, c - a) * (n[f[:, 0]] + n[f[:, 1]] + n[f[:, 2]])).sum(1) > 0      # Godot: clockwise is front
    f = f.copy(); f[flip] = f[flip][:, ::-1]
    return f


def _topology(drop):
    if drop in _CACHE: return _CACHE[drop]
    gone = {_FACE[c] for c in drop}
    idx = {tuple(s.astype(int)): i for i, s in enumerate(_S)}
    alive = lambda s, a: (a, int(s[a])) not in gone
    F = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            if (a, s) in gone: continue
            q = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]; k[a], k[b], k[c] = s, u, v; q.append(idx[tuple(k)] * 3 + a)
            F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
        for sb in (-1, 1):
            for sc in (-1, 1):
                k0 = [0, 0, 0]; k0[a], k0[b], k0[c] = -1, sb, sc; k1 = list(k0); k1[a] = 1
                if (b, sb) in gone or (c, sc) in gone: continue
                p, q = idx[tuple(k0)], idx[tuple(k1)]
                F += [[p * 3 + b, q * 3 + b, q * 3 + c], [p * 3 + b, q * 3 + c, p * 3 + c]]
    for i, s in enumerate(_S):
        if all(alive(s, a) for a in range(3)): F.append([i * 3, i * 3 + 1, i * 3 + 2])
    F = np.array(F); pos = (np.repeat(_S[:, None], 3, 1) - _S[:, None] * (1 - np.eye(3)[None]) * .1).reshape(-1, 3)
    F = _orient(pos, F, _N.reshape(-1, 3)); used, inv = np.unique(F, return_inverse=True)
    _CACHE[drop] = (used, inv.reshape(-1, 3))
    return _CACHE[drop]


def _icosphere(n):
    t = (1 + 5 ** .5) / 2
    v = unit(np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]))
    f = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    for _ in range(n):
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); inv = inv.reshape(-1)
        m = len(v) + inv.reshape(3, -1).T; v = np.concatenate([v, unit(v[u].sum(1))])
        f = np.concatenate([np.stack([f[:, 0], m[:, 0], m[:, 2]], 1), np.stack([f[:, 1], m[:, 1], m[:, 0]], 1), np.stack([f[:, 2], m[:, 2], m[:, 1]], 1), m])
    return v, f


_ICO = [_icosphere(i) for i in range(4)]
_CUBE = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])


def noise3(p, seed=0):
    p = np.asarray(p, float); i = np.floor(p).astype(np.int64); f = p - i; f = f * f * (3 - 2 * f)
    def h(o):
        q = i + np.array(o); n = (q[..., 0] * 374761393 + q[..., 1] * 668265263 + q[..., 2] * 2147483647 + seed * 1274126177) & 0xffffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
        return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    x, y, z = f[..., 0], f[..., 1], f[..., 2]
    l = lambda a, b, t: a + (b - a) * t
    return l(l(l(h((0, 0, 0)), h((1, 0, 0)), x), l(h((0, 1, 0)), h((1, 1, 0)), x), y), l(l(h((0, 0, 1)), h((1, 0, 1)), x), l(h((0, 1, 1)), h((1, 1, 1)), x), y), z)


def fbm(p, o=3, seed=0):
    p = np.asarray(p, float); a, s, t = 1.0, 0.0, 0.0
    for k in range(o): s = s + a * noise3(p * 2 ** k + 17.3 * k, seed + k); t += a; a *= .5
    return s / t


def ears(P):
    """Triangulates a simple polygon (counter-clockwise)."""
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
    out.append(ix[:3])
    return np.array(out)


class Mason:
    def __init__(self):
        self.parts = {}
        self.at = None          # optional (rotation, offset) applied to everything that is added
        self.g = "world"        # current group
        self.shade = []         # what throws the sun's shadow: the same bodies in as few triangles as possible
        self.quiet = False      # True while the shadow body has already been noted

    def cast(self, v, f, g=None, kind="stone"):
        """Notes a plain body for the shadow map. Things that move or can be replaced throw their own shadow."""
        if self.quiet or (g or self.g) not in ("world", "far") or kind in ("leaf", "glow", "gravel", "pave", "coal", "cloth", "gold"): return
        v = np.asarray(v, float)
        if self.at is not None: v = v @ self.at[0].T + self.at[1]
        self.shade.append((v.astype("f4"), np.asarray(f, int).reshape(-1, 3)))

    def plain(self, fn, v, f, g=None, kind="stone"):
        """Runs fn, which adds the drawn body, while the plain one (v, f) stands for it in the shadow map."""
        self.cast(v, f, g, kind); was, self.quiet = self.quiet, True
        try: fn()
        finally: self.quiet = was

    def add(self, kind, v, n, uv, f, tint, mask=0.0, g=None):
        v = np.asarray(v, float); n = unit(n); f = np.asarray(f, int).reshape(-1, 3)
        if self.at is not None: v = v @ self.at[0].T + self.at[1]; n = n @ self.at[0].T
        t = np.broadcast_to(np.asarray(tint, float), v.shape); m = np.broadcast_to(np.asarray(mask, float), (len(v),))
        uv = np.asarray(uv, float); uv = uv - np.floor(uv.min(0) / 6.4) * 6.4 + np.round(R.random(2) * 256) / 40.0
        uv = np.stack([np.clip(uv[:, 0], 0, 62) + 1.0 + 64 * KIND[kind], uv[:, 1]], 1)
        self.cast(v if self.at is None else (v - self.at[1]) @ self.at[0], f, g, kind)
        self.parts.setdefault(g or self.g, []).append((v.astype("f4"), n.astype("f4"), uv.astype("f4"), t.astype("f4"), m.astype("f4"), _orient(v, f, n)))

    def box(self, kind, c, size, tint, rot=None, bevel=.03, jit=0.0, drop="", mask=0.0, g=None, chip=0.0, ga=None):
        h = np.asarray(size, float) / 2; b = np.minimum(bevel, h * .45)
        co = _S * h
        if jit: co = co + R.uniform(-jit, jit, (8, 3))
        if chip and R.random() < chip:                      # a broken corner
            k = R.integers(0, 4); i = [2, 3, 6, 7][k]; co[i] -= _S[i] * np.minimum(R.uniform(.03, .11, 3), h * .8)
        pos = (np.repeat(co[:, None], 3, 1) - _S[:, None] * (1 - np.eye(3)[None]) * b).reshape(-1, 3); nor = _N.reshape(-1, 3)
        used, f = _topology(drop); pos, nor = pos[used], nor[used]
        if ga is None: ga = int(np.argmax(size)) if kind == "wood" else 0
        ax = np.abs(nor).argmax(1); u = np.where(ax == ga, (ga + 1) % 3, ga); w = 3 - ax - u
        i = np.arange(len(pos)); uv = np.stack([pos[i, u], pos[i, w]], 1)
        body = co if rot is None else co @ np.asarray(rot).T
        if rot is not None: pos, nor = pos @ np.asarray(rot).T, nor @ np.asarray(rot).T
        self.plain(lambda: self.add(kind, pos + np.asarray(c, float), nor, uv, f, tint, mask, g), body + np.asarray(c, float), _CUBE, g, kind)

    def beam(self, kind, a, b, w, h, tint, up=UP, step=.7, bevel=.02, bend=0.0, mask=0.0, g=None, caps=True):
        """Squared timber or bar from a to b; long ones are cut so that baked light can change along them."""
        a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); d = (b - a) / max(L, 1e-6)
        up = np.asarray(up, float); s = np.cross(d, up)
        if np.linalg.norm(s) < .05: s = np.cross(d, [0.0, 0, 1])
        s = unit(s); u = np.cross(s, d); n = max(1, int(np.ceil(L / step))); t = np.linspace(0, 1, n + 1)
        x, y = w / 2, h / 2; bv = min(bevel, x * .6, y * .6)
        P = np.array([[-x + bv, y], [x - bv, y], [x, y - bv], [x, -y + bv], [x - bv, -y], [-x + bv, -y], [-x, -y + bv], [-x, y - bv]])
        Nn = np.array([[0, 1], [0, 1], [1, 0], [1, 0], [0, -1], [0, -1], [-1, 0], [-1, 0]], float)
        o = a + d * (t[:, None] * L) - np.outer(np.sin(np.pi * t) * bend, UP)
        v = o[:, None] + P[None, :, :1] * s + P[None, :, 1:] * u; nn = np.broadcast_to(Nn[None, :, :1] * s + Nn[None, :, 1:] * u, v.shape)
        per = np.array([-x, x, y, -y, x, -x, -y, y]); uv = np.stack(np.broadcast_arrays(t[:, None] * L, per[None]), -1)
        i = np.arange(n)[:, None] * 8; j = np.arange(8)[None]; k = (j + 1) % 8
        f = np.concatenate([np.stack([i + j, i + k, i + k + 8], -1).reshape(-1, 3), np.stack([i + j, i + k + 8, i + j + 8], -1).reshape(-1, 3)])
        def draw():
            self.add(kind, v.reshape(-1, 3), nn.reshape(-1, 3), uv.reshape(-1, 2), f, tint, mask, g)
            if caps:
                for q, sg in ((v[0], -1), (v[-1], 1)):
                    self.add(kind, q, np.repeat((d * sg)[None], 8, 0), P, [[0, m, m + 1] for m in range(1, 7)], np.asarray(tint) * .9, mask, g)
        few = o if bend else o[[0, -1]]; ring = np.array([[-x, -y], [x, -y], [x, y], [-x, y]]); k = np.arange(len(few) - 1)[:, None] * 4; c = np.arange(4)[None]; c1 = (c + 1) % 4
        self.plain(draw, (few[:, None] + ring[None, :, :1] * s + ring[None, :, 1:] * u).reshape(-1, 3), np.concatenate([np.stack([k + c, k + c1, k + c1 + 4], -1).reshape(-1, 3), np.stack([k + c, k + c1 + 4, k + c + 4], -1).reshape(-1, 3)]), g, kind)

    def lathe(self, kind, base, prof, tint, seg=14, rot=None, mask=0.0, g=None, cap=(True, True), lobes=0, depth=0.0, phase=0.0, squash=1.0):
        prof = np.asarray(prof, float); a = np.linspace(0, 2 * np.pi, seg + 1) + phase
        k = 1 + (depth * (np.abs(np.cos(a * lobes / 2)) - .5) if lobes else 0 * a)
        y, r = prof[:, :1], prof[:, 1:2]; p = np.stack([r * k * np.cos(a), np.repeat(y, seg + 1, 1), r * k * np.sin(a) * squash], -1)
        dr, dy = np.gradient(prof[:, 1]), np.gradient(prof[:, 0]); ln = np.maximum(np.hypot(dr, dy), 1e-9)
        n = np.stack([np.cos(a)[None] * (dy / ln)[:, None], np.repeat((-dr / ln)[:, None], seg + 1, 1), np.sin(a)[None] * (dy / ln)[:, None]], -1)
        run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(prof[:, 0]), np.diff(prof[:, 1])))])
        uv = np.stack(np.broadcast_arrays((a - phase)[None] * max(prof[:, 1].mean(), .05), run[:, None]), -1)
        m = seg + 1; i = np.arange(len(prof) - 1)[:, None] * m; j = np.arange(seg)[None]
        f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)])
        mk = mask if np.ndim(mask) == 0 else np.repeat(np.asarray(mask)[:, None], m, 1).reshape(-1)
        rot = np.eye(3) if rot is None else np.asarray(rot); base = np.asarray(base, float)
        self.add(kind, p.reshape(-1, 3) @ rot.T + base, n.reshape(-1, 3) @ rot.T, uv.reshape(-1, 2), f, tint, mk, g)
        for row, s, on in ((0, -1, cap[0]), (-1, 1, cap[1])):
            if not on or prof[row, 1] < 1e-3: continue
            q = p[row, :-1]; c = q.mean(0); vv = np.concatenate([q, c[None]])
            self.add(kind, vv @ rot.T + base, np.repeat((np.array([0, s, 0.0]) @ rot.T)[None], seg + 1, 0), vv[:, [0, 2]], [[t, (t + 1) % seg, seg] for t in range(seg)], tint, mask if np.ndim(mask) == 0 else float(np.asarray(mask)[row]), g)

    def tube(self, kind, pts, r, tint, seg=6, mask=0.0, g=None):
        pts = np.asarray(pts, float); r = np.broadcast_to(np.asarray(r, float), (len(pts),)); d = unit(np.gradient(pts, axis=0))
        ref = UP if np.abs(d[:, 1]).mean() < .8 else np.array([1.0, 0, 0]); s = unit(np.cross(d, ref)); u = np.cross(s, d)
        a = np.linspace(0, 2 * np.pi, seg + 1); ring = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None]
        p = pts[:, None] + ring * r[:, None, None]; run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        uv = np.stack(np.broadcast_arrays(run[:, None], a[None] * r.mean()), -1); m = seg + 1
        i = np.arange(len(pts) - 1)[:, None] * m; j = np.arange(seg)[None]
        f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)])
        self.add(kind, p.reshape(-1, 3), ring.reshape(-1, 3), uv.reshape(-1, 2), f, tint, mask, g)

    def sheet(self, kind, p, tint, mask=0.0, g=None, flip=False, double=False, uv=None):
        r, c = p.shape[:2]; n = unit(np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0)))
        if flip: n = -n
        if uv is None:
            su = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[0], axis=0), axis=1))]); sv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[:, 0], axis=0), axis=1))])
            uv = np.stack(np.broadcast_arrays(su[None], sv[:, None]), -1)
        i = np.arange(r - 1)[:, None] * c; j = np.arange(c - 1)[None]; a = i + j
        f = np.concatenate([np.stack([a, a + 1, a + c + 1], -1).reshape(-1, 3), np.stack([a, a + c + 1, a + c], -1).reshape(-1, 3)])
        t = np.asarray(tint, float); t = t.reshape(-1, 3) if t.ndim == 3 else t
        k = np.asarray(mask, float); k = k.reshape(-1) if k.ndim == 2 else k
        for s in ((1, -1) if double else (1,)): self.add(kind, p.reshape(-1, 3), n.reshape(-1, 3) * s, uv.reshape(-1, 2), f, t, k, g)

    def rock(self, c, size, tint, kind="rock", sub=1, rough=.32, flat=.0, mask=0.0, g=None, rot=None):
        v, f = _ICO[sub]; o = R.uniform(0, 99, 3)
        d = 1 + rough * (fbm(v * 1.5 + o, 2) - .5) * 2
        for _ in range(4):                                  # split faces
            n = unit(R.normal(size=3)); h = R.uniform(.62, .92); k = v @ n; d = np.where(k * d > h, h / np.maximum(k, .05), d)
        p = v * d[:, None] * np.asarray(size, float) / 2
        if flat: p[:, 1] = np.maximum(p[:, 1], -np.asarray(size, float)[1] / 2 * (1 - flat))
        p = p @ (ry(R.uniform(0, 360)) if rot is None else rot).T
        a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = np.cross(b - a, e - a); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True))
        n = np.zeros_like(p); [np.add.at(n, f[:, i], fn) for i in range(3)]; n = unit(n)
        t = np.clip(np.asarray(tint) * (.88 + .24 * noise3(v * 2.3 + o))[:, None], 0, 1)
        ax = np.abs(n).argmax(1); uv = np.where((ax == 1)[:, None], p[:, [0, 2]], np.where((ax == 0)[:, None], p[:, [2, 1]], p[:, [0, 1]]))
        self.plain(lambda: self.add(kind, p + np.asarray(c, float), n, uv, f, t, mask, g), p[:12] + np.asarray(c, float), _ICO[0][1], g, kind)

    def plate(self, kind, fr, poly, depth, tint, d0=0.0, mask=0.0, g=None, bevel=0.0, back=False):
        """A flat shape cut out of a board: poly in (s, y) of the frame, standing depth in front of d0."""
        P = np.asarray(poly, float)
        if ((P[:, 0] * np.roll(P[:, 1], -1)) - (np.roll(P[:, 0], -1) * P[:, 1])).sum() < 0: P = P[::-1]
        n = len(P); f = ears(P)
        e = np.roll(P, -1, 0) - P; en = unit(np.stack([e[:, 1], -e[:, 0]], 1)); top = P
        if bevel:
            vn = unit(en + np.roll(en, 1, 0)); top = P - vn * bevel
        self.add(kind, fr(top[:, 0], top[:, 1], np.full(n, d0 + depth)), np.repeat(fr.out[None], n, 0), P, f, tint, mask, g)
        if back: self.add(kind, fr(P[:, 0], P[:, 1], np.full(n, d0)), np.repeat(-fr.out[None], n, 0), P, f, tint, mask, g)
        if depth > 0:
            q = np.concatenate([P, np.roll(P, -1, 0), np.roll(P, -1, 0), P]); dd = np.concatenate([np.full(2 * n, d0), np.full(2 * n, d0 + depth - bevel)])
            nn = np.tile(en[:, :1] * fr.r + en[:, 1:] * UP, (4, 1)); L = np.linalg.norm(e, axis=1); z = np.zeros(n)
            uv = np.concatenate([np.stack([z, z], 1), np.stack([L, z], 1), np.stack([L, z + depth], 1), np.stack([z, z + depth], 1)])
            i = np.arange(n); self.add(kind, fr(q[:, 0], q[:, 1], dd), nn, uv, np.concatenate([np.stack([i, i + n, i + 2 * n], 1), np.stack([i, i + 2 * n, i + 3 * n], 1)]), tint, mask, g)
            if bevel:
                q = np.concatenate([P, np.roll(P, -1, 0), np.roll(top, -1, 0), top]); dd = np.concatenate([np.full(2 * n, d0 + depth - bevel), np.full(2 * n, d0 + depth)])
                b1 = unit(nn + fr.out); self.add(kind, fr(q[:, 0], q[:, 1], dd), b1, uv, np.concatenate([np.stack([i, i + n, i + 2 * n], 1), np.stack([i, i + 2 * n, i + 3 * n], 1)]), np.asarray(tint) * 1.12, mask, g)

    # --- masonry -------------------------------------------------------------------------------------------------------
    def wall(self, fr, s0, s1, y0, y1, base, keep=None, course=.25, long=(.34, .66), depth=.26, rough=.014, batter=0.0, mask=0.0, g=None, chip=.10,
             kind="stone", hue=.024, spread=.13, back=True, gap=.009, tint=None):
        """Ashlar in the plane of a frame. keep(s, y, half_s, half_y) cuts openings and broken tops; batter = metres out per metre down."""
        was = self.quiet; self.quiet = was or back             # the plane behind the stones throws the shadow for them
        rows = max(1, int(round((y1 - y0) / course))); hs = R.uniform(.88, 1.12, rows); hs *= (y1 - y0) / hs.sum(); y = y0
        for k, h in enumerate(hs):
            s = s0 - (R.uniform(.12, .32) if k % 2 else 0)
            while s < s1 - .02:
                w = R.uniform(*long); a, b = max(s, s0), min(s + w, s1)
                if s1 - b < .16: b = s1
                s = b if b == s1 else s + w
                if b - a < .06: continue
                cs, cy = (a + b) / 2, y + h / 2
                if keep is not None and not keep(cs, cy, (b - a) / 2, h / 2): continue
                off = batter * (y1 - cy)
                t = tone(base if tint is None else tint(cs, cy), spread, hue)
                m = mask(cs, cy) if callable(mask) else mask
                rot = fr.m if not batter else fr.m @ rx(-np.degrees(np.arctan(batter)))
                self.box(kind, fr(cs, cy, off - depth / 2 + R.uniform(-rough, rough)), (b - a - gap * 2, h - gap * 2 + batter * .02, depth), t, rot, bevel=.026, jit=.005, drop="B", mask=m, g=g, chip=chip)
            y += h
        self.quiet = was
        if back:        # nothing may shine through the joints
            nx, ny = max(2, int((s1 - s0) / .5) + 1), max(2, int((y1 - y0) / .5) + 1); S, Y = np.meshgrid(np.linspace(s0, s1, nx), np.linspace(y0, y1, ny))
            f = []
            for i in range(ny - 1):
                for j in range(nx - 1):
                    cs, cy = (S[i, j] + S[i, j + 1]) / 2, (Y[i, j] + Y[i + 1, j]) / 2
                    if keep is None or keep(cs, cy, .25, .25): q = i * nx + j; f += [[q, q + 1, q + nx + 1], [q, q + nx + 1, q + nx]]
            if f:
                P = fr(S, Y, batter * (y1 - Y) - .07).reshape(-1, 3)
                self.add(kind, P, np.repeat(fr.out[None], len(P), 0), np.stack([S.ravel(), Y.ravel()], 1), f, np.asarray(base) * .35, 0.0, g)

    def coping(self, fr, s0, s1, y, base, w=.34, h=.10, over=.05, step=.62, g=None, mask=0.0, chip=.16, d=0.0):
        """A row of cap stones; they carry the bright line that marks an edge nobody can walk over."""
        n = max(1, int(round((s1 - s0) / step)))
        for i in range(n):
            a, b = s0 + (s1 - s0) * i / n, s0 + (s1 - s0) * (i + 1) / n
            self.box("stone", fr((a + b) / 2, y + h / 2 + R.uniform(-.006, .006), d + over - w / 2), (b - a - .016, h, w), tone(base, .09), fr.m, bevel=.026, jit=.004, drop="", mask=mask, g=g, chip=chip)

    def merlons(self, fr, s0, s1, y, base, w=.34, gap=.26, h=.30, t=.24, g=None, d=0.0, ruin=0.0):
        n = max(1, int(round((s1 - s0 + gap) / (w + gap)))); p = (s1 - s0 + gap) / n
        for i in range(n):
            a = s0 + p * i; hh = h * (1 - (R.uniform(.3, .9) if R.random() < ruin else 0))
            if hh < .06: continue
            self.box("stone", fr(a + (p - gap) / 2, y + hh / 2, d - t / 2), (p - gap - .01, hh, t), tone(base, .12), fr.m, bevel=.03, jit=.006, drop="D", g=g, chip=.3)
            if hh > h * .9: self.box("stone", fr(a + (p - gap) / 2, y + hh + .025, d - t / 2), (p - gap + .05, .06, t + .06), tone(np.asarray(base) * 1.02, .10), fr.m, bevel=.024, jit=.004, drop="", g=g, chip=.2)

    def buttress(self, fr, s, y0, y1, base, w=.30, out=.28, g=None, steps=2, mask=0.0):
        h = (y1 - y0); y = y0
        for k in range(steps):
            hh = h / steps; o = out * (1 - k / (steps + .6)); n = max(1, int(round(hh / .3)))
            for i in range(n):
                self.box("stone", fr(s, y + hh / n * (i + .5), o / 2), (w, hh / n - .014, o), tone(base, .12), fr.m, bevel=.026, jit=.005, drop="B", g=g, chip=.12, mask=mask)
            y += hh
            self.box("stone", fr(s, y + .02, o / 2 - .01), (w + .05, .07, o + .05), tone(np.asarray(base) * 1.2, .08), fr.m @ rx(24), bevel=.024, jit=.004, drop="", g=g)

    def flags(self, x, z, top, base, g=None, kind="pave", thick=.16, cuts=None, gap=.012, edge=.020, sink=0.0, mask=0.0, spread=.10, hue=.024):
        """One walkable tile cut into paving stones along the tile grid, so the board can be read without an overlay."""
        P = [[(0, 0, 1, 1)], [(0, 0, .5, 1), (.5, 0, 1, 1)], [(0, 0, 1, .5), (0, .5, 1, 1)], [(0, 0, .62, .5), (.62, 0, 1, .5), (0, .5, .38, 1), (.38, .5, 1, 1)],
             [(0, 0, .5, .62), (.5, 0, 1, .38), (0, .62, .5, 1), (.5, .38, 1, 1)], [(0, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)], [(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)]]
        q = P[R.choice(7, p=[.10, .12, .12, .20, .20, .14, .12])] if cuts is None else (P[cuts] if isinstance(cuts, int) else cuts)
        for a, b, c, d in q:
            l, r, n, s = (edge if a == 0 else gap), (edge if c == 1 else gap), (edge if b == 0 else gap), (edge if d == 1 else gap)
            x0, x1, z0, z1 = x + a + l, x + c - r, z + b + n, z + d - s
            y = top - thick / 2 + R.uniform(-.012, .008) - sink * R.random()
            til = rx(R.uniform(-.7, .7) + sink * R.uniform(-25, 25)) @ rz(R.uniform(-.7, .7) + sink * R.uniform(-25, 25))
            self.box(kind, ((x0 + x1) / 2, y, (z0 + z1) / 2), (x1 - x0, thick, z1 - z0), tone(base, spread, hue), til, bevel=.026, jit=.004, drop="D", g=g, chip=.12, mask=mask)

    def arch(self, fr, cx, y0, w, h, base, band=.18, depth=.26, d=0.0, pointed=True, n=None, g=None, jambs=True, kind="stone"):
        """Voussoirs round an opening; returns its outline (s, y)."""
        r = w * (.80 if pointed else .5); top = np.sqrt(r * r - (r - w / 2) ** 2); spring = max(y0, y0 + h - top)
        a1 = np.arctan2(top, r - w / 2); a = np.linspace(0, a1, 7)
        right = np.stack([cx + w / 2 - r + r * np.cos(a), spring + r * np.sin(a)], 1); left = np.stack([2 * cx - right[:, 0], right[:, 1]], 1)[::-1]
        out = np.concatenate([[[cx + w / 2, y0]], right, left[1:], [[cx - w / 2, y0]]])
        path = out if jambs else out[1:-1]; seg = np.linalg.norm(np.diff(path, axis=0), axis=1); s = np.concatenate([[0], np.cumsum(seg)]); n = n or max(5, int(round(s[-1] / .21)) | 1)
        for i in range(n):
            t = (i + .5) / n * s[-1]; p = np.array([np.interp(t, s, path[:, k]) for k in (0, 1)]); q = np.array([np.interp(min(t + .02, s[-1]), s, path[:, k]) for k in (0, 1)]) - np.array([np.interp(max(t - .02, 0), s, path[:, k]) for k in (0, 1)])
            u = unit(q); o = np.array([u[1], -u[0]]); c = p + o * band / 2
            self.box(kind, fr(c[0], c[1], d + depth / 2 - depth), (s[-1] / n * 1.06 - .012, band, depth), tone(base, .10), fr.m @ rz(np.degrees(np.arctan2(u[1], u[0]))), bevel=.022, jit=.004, drop="", g=g, chip=.08)
        return out

    def window(self, fr, cx, y0, w, h, base, glow, power=.8, g=None, band=.12, recess=.12, bars=True):
        o = self.arch(fr, cx, y0, w, h, base, band=band, depth=.24, d=.05, g=g)
        self.plate("glow", fr, o, 0.0, glow, d0=-recess, mask=power, g=g)
        self.box("stone", fr(cx, y0 - .05, .05), (w + band * 2 + .08, .09, .22), tone(np.asarray(base) * 1.2), fr.m, bevel=.02, g=g)
        if bars:
            ir = rgb("#2b2a30")
            self.beam("iron", fr(cx, y0, -recess + .03), fr(cx, y0 + h, -recess + .03), .045, .04, ir, up=fr.out, g=g, step=1.2, caps=False)
            for k in range(1, int(h / .30)): self.beam("iron", fr(cx - w / 2, y0 + k * .30, -recess + .03), fr(cx + w / 2, y0 + k * .30, -recess + .03), .035, .035, ir, up=fr.out, g=g, step=1.2, caps=False)
        return o

    def chain(self, a, b, tint, sag=.0, link=.13, r=.024, g=None, mask=.3):
        a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(2, int(L / (link * .74))); t = (np.arange(n) + .5) / n
        c = a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP); d = unit(np.gradient(c, axis=0))
        for i in range(n):
            s = unit(np.cross(d[i], UP if abs(d[i][1]) < .9 else [1.0, 0, 0])); u = np.cross(s, d[i]); q = s if i % 2 else u
            k = np.linspace(0, 2 * np.pi, 7); self.tube("iron", c[i] + np.cos(k)[:, None] * d[i] * link * .5 + np.sin(k)[:, None] * q * link * .27, r, tint, 4, mask, g)

    def shadow(self):
        """All plain bodies as one soup: positions, triangles."""
        n = np.cumsum([0] + [len(v) for v, _ in self.shade]); return np.concatenate([v for v, _ in self.shade]), np.concatenate([f + o for (_, f), o in zip(self.shade, n)])

    def merged(self):
        out = {}
        for key, lst in self.parts.items():
            o = 0; acc = [[] for _ in range(6)]
            for p in lst:
                for i in range(5): acc[i].append(p[i])
                acc[5].append(p[5] + o); o += len(p[0])
            out[key] = [np.concatenate(a) for a in acc]
        return out
