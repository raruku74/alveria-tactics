"""Geometry kernel of the stage: chamfered blocks, beams, lathes, tubes, sheets, rocks, extrusions, dry stone walls and
tiled roofs (NumPy only). world.py lays the bay out with it, bake.py lights the result.

Every vertex carries: position, normal, uv in metres (u along the grain), tint (sRGB), mask 0..1 and a material kind.
Everything is added to a named group; groups become chunks, moving parts or replaceable slots."""
import numpy as np

R = np.random.default_rng(20261225)
KIND = dict(stone=0, pave=1, wood=2, iron=3, lacquer=4, sand=5, roof=6, plaster=7, cloth=8, gold=9, glow=10, rock=11, leaf=12, bloom=13)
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


def _cube(drop):
    """A plain block for the calm version: 4 vertices a face, no chamfer."""
    if ("cube", drop) not in _CACHE:
        P, N, F = [], [], []; gone = {_FACE[c] for c in drop}
        for a in range(3):
            for s in (-1, 1):
                if (a, s) in gone: continue
                k = len(P)
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)): q = [0, 0, 0]; q[a], q[(a + 1) % 3], q[(a + 2) % 3] = s, u, v; P.append(q); n = [0, 0, 0]; n[a] = s; N.append(n)
                F += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
        _CACHE[("cube", drop)] = (np.array(P, float), np.array(N, float), np.array(F))
    return _CACHE[("cube", drop)]


class Mason:
    """calm=True builds the same bay for the far view: every random draw stays the same, but stones close up, lose their chamfers
    and chips, neighbouring tones move together, foliage has fewer and larger leaves, and what is smaller than a far pixel is left out."""
    def __init__(self, calm=False):
        self.calm, self.mute = calm, False
        self.parts = {}
        self.at = None          # optional (rotation, offset) applied to everything that is added
        self.g = "world"        # current group
        self.shade = []         # what throws the sun's shadow: the same bodies in as few triangles as possible
        self.quiet = False      # True while the shadow body has already been noted

    def soft(self, g=None): return self.calm and (g or self.g) in ("world", "far")

    def aside(self, fn):
        """Runs fn without spending random numbers, so that both versions stay the same bay."""
        was = R.bit_generator.state
        try: fn()
        finally: R.bit_generator.state = was

    def cast(self, v, f, g=None, kind="stone", tint=None):
        """Notes a plain body for the shadow map. Things that move or can be replaced throw their own shadow."""
        if self.quiet or (g or self.g) not in ("world", "far") or kind in ("leaf", "bloom", "glow", "sand", "pave", "cloth", "gold"): return
        v = np.asarray(v, float)
        if self.at is not None: v = v @ self.at[0].T + self.at[1]
        t = np.array([.4, .4, .4]) if tint is None else np.asarray(tint, float).reshape(-1, 3).mean(0)
        self.shade.append((v.astype("f4"), np.asarray(f, int).reshape(-1, 3), t, KIND[kind]))

    def plain(self, fn, v, f, g=None, kind="stone", tint=None):
        """Runs fn, which adds the drawn body, while the plain one (v, f) stands for it in the shadow map and in the water."""
        self.cast(v, f, g, kind, tint); was, self.quiet = self.quiet, True
        try: fn()
        finally: self.quiet = was

    def add(self, kind, v, n, uv, f, tint, mask=0.0, g=None):
        if self.mute: R.random(2); return
        v = np.asarray(v, float); n = unit(n); f = np.asarray(f, int).reshape(-1, 3)
        if self.at is not None: v = v @ self.at[0].T + self.at[1]; n = n @ self.at[0].T
        if self.soft(g) and kind != "glow":
            e = np.sort(v.max(0) - v.min(0))
            if e[2] < .17 or e[1] < .055: R.random(2); return
        t = np.broadcast_to(np.asarray(tint, float), v.shape); m = np.broadcast_to(np.asarray(mask, float), (len(v),))
        uv = np.asarray(uv, float); uv = uv - np.floor(uv.min(0) / 6.4) * 6.4 + (np.round(R.random(2) * 32) / 5.0 if kind == "roof" else np.round(R.random(2) * 256) / 40.0)
        uv = np.stack([np.clip(uv[:, 0], 0, 62) + 1.0 + 64 * KIND[kind], uv[:, 1]], 1)
        self.cast(v if self.at is None else (v - self.at[1]) @ self.at[0], f, g, kind, tint)
        self.parts.setdefault(g or self.g, []).append((v.astype("f4"), n.astype("f4"), uv.astype("f4"), t.astype("f4"), m.astype("f4"), _orient(v, f, n)))

    def box(self, kind, c, size, tint, rot=None, bevel=.03, jit=0.0, drop="", mask=0.0, g=None, chip=0.0, ga=None):
        h = np.asarray(size, float) / 2; b = np.minimum(bevel, h * .45)
        co = _S * h
        if jit: co = co + R.uniform(-jit, jit, (8, 3))
        if chip and R.random() < chip:                      # a broken corner
            k = R.integers(0, 4); i = [2, 3, 6, 7][k]; co[i] -= _S[i] * np.minimum(R.uniform(.03, .11, 3), h * .8)
        if self.soft(g):
            pos, nor, f = _cube(drop); pos = pos * (h + (.008 if kind != "wood" else 0)); ga = (int(np.argmax(size)) if kind == "wood" else 0) if ga is None else ga
            ax = np.abs(nor).argmax(1); u = np.where(ax == ga, (ga + 1) % 3, ga); w = 3 - ax - u; i = np.arange(len(pos)); uv = np.stack([pos[i, u], pos[i, w]], 1)
            if rot is not None: pos, nor = pos @ np.asarray(rot).T, nor @ np.asarray(rot).T
            self.add(kind, pos + np.asarray(c, float), nor, uv, f, tint, mask, g); return
        pos = (np.repeat(co[:, None], 3, 1) - _S[:, None] * (1 - np.eye(3)[None]) * b).reshape(-1, 3); nor = _N.reshape(-1, 3)
        used, f = _topology(drop); pos, nor = pos[used], nor[used]
        if ga is None: ga = int(np.argmax(size)) if kind == "wood" else 0
        ax = np.abs(nor).argmax(1); u = np.where(ax == ga, (ga + 1) % 3, ga); w = 3 - ax - u
        i = np.arange(len(pos)); uv = np.stack([pos[i, u], pos[i, w]], 1)
        body = co if rot is None else co @ np.asarray(rot).T
        if rot is not None: pos, nor = pos @ np.asarray(rot).T, nor @ np.asarray(rot).T
        self.plain(lambda: self.add(kind, pos + np.asarray(c, float), nor, uv, f, tint, mask, g), body + np.asarray(c, float), _CUBE, g, kind, tint)

    def beam(self, kind, a, b, w, h, tint, up=UP, step=.7, bevel=.02, bend=0.0, mask=0.0, g=None, caps=True):
        """Squared timber or bar from a to b; long ones are cut so that baked light can change along them."""
        a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); d = (b - a) / max(L, 1e-6)
        up = np.asarray(up, float); s = np.cross(d, up)
        if np.linalg.norm(s) < .05: s = np.cross(d, [0.0, 0, 1])
        s = unit(s); u = np.cross(s, d); n = max(1, int(np.ceil(L / step))); t = np.linspace(0, 1, n + 1)
        x, y = w / 2, h / 2; bv = 0.0 if self.soft(g) else min(bevel, x * .6, y * .6)
        P = np.array([[-x + bv, y], [x - bv, y], [x, y - bv], [x, -y + bv], [x - bv, -y], [-x + bv, -y], [-x, -y + bv], [-x, y - bv]])
        Nn = np.array([[0, 1], [0, 1], [1, 0], [1, 0], [0, -1], [0, -1], [-1, 0], [-1, 0]], float)
        o = a + d * (t[:, None] * L) - np.outer(np.sin(np.pi * t) * bend, UP)
        v = o[:, None] + P[None, :, :1] * s + P[None, :, 1:] * u; nn = np.broadcast_to(Nn[None, :, :1] * s + Nn[None, :, 1:] * u, v.shape)
        per = np.array([-x, x, y, -y, x, -x, -y, y]); uv = np.stack(np.broadcast_arrays(t[:, None] * L, per[None]), -1)
        i = np.arange(n)[:, None] * 8; j = np.arange(0, 8, 2 if self.soft(g) else 1)[None]; k = (j + 1) % 8
        f = np.concatenate([np.stack([i + j, i + k, i + k + 8], -1).reshape(-1, 3), np.stack([i + j, i + k + 8, i + j + 8], -1).reshape(-1, 3)])
        def draw():
            self.add(kind, v.reshape(-1, 3), nn.reshape(-1, 3), uv.reshape(-1, 2), f, tint, mask, g)
            if caps:
                for q, sg in ((v[0], -1), (v[-1], 1)):
                    self.add(kind, q, np.repeat((d * sg)[None], 8, 0), P, [[0, m, m + 1] for m in range(1, 7)], np.asarray(tint) * .9, mask, g)
        few = o if bend else o[[0, -1]]; ring = np.array([[-x, -y], [x, -y], [x, y], [-x, y]]); k = np.arange(len(few) - 1)[:, None] * 4; c = np.arange(4)[None]; c1 = (c + 1) % 4
        self.plain(draw, (few[:, None] + ring[None, :, :1] * s + ring[None, :, 1:] * u).reshape(-1, 3), np.concatenate([np.stack([k + c, k + c1, k + c1 + 4], -1).reshape(-1, 3), np.stack([k + c, k + c1 + 4, k + c + 4], -1).reshape(-1, 3)]), g, kind, tint)

    def bar(self, kind, pts, w, h, tint, up=UP, bevel=.02, mask=0.0, g=None, caps=True):
        """Squared bar along a curve: w across, h along up. w and h may change from point to point."""
        pts = np.asarray(pts, float); d = unit(np.gradient(pts, axis=0)); s = unit(np.cross(d, np.asarray(up, float))); u = np.cross(s, d); n = len(pts)
        x, y = np.broadcast_to(np.asarray(w, float) / 2, (n,))[:, None], np.broadcast_to(np.asarray(h, float) / 2, (n,))[:, None]; bv = np.minimum(bevel, np.minimum(x, y) * .6); o = np.ones_like(x)
        A = np.concatenate([-x + bv, x - bv, x, x, x - bv, -x + bv, -x, -x], 1); B = np.concatenate([y, y, y - bv, -y + bv, -y, -y, -y + bv, y - bv], 1)
        Nn = np.array([[0, 1], [0, 1], [1, 0], [1, 0], [0, -1], [0, -1], [-1, 0], [-1, 0]], float); v = pts[:, None] + A[..., None] * s[:, None] + B[..., None] * u[:, None]; nn = Nn[None, :, :1] * s[:, None] + Nn[None, :, 1:] * u[:, None]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]); uv = np.stack(np.broadcast_arrays(run[:, None], A * [1, 1, 0, 0, 1, 1, 0, 0] + B * [0, 0, 1, 1, 0, 0, 1, 1]), -1)
        i = np.arange(n - 1)[:, None] * 8; j = np.arange(8)[None]; k = (j + 1) % 8; f = np.concatenate([np.stack([i + j, i + k, i + k + 8], -1).reshape(-1, 3), np.stack([i + j, i + k + 8, i + j + 8], -1).reshape(-1, 3)])
        def draw():
            self.add(kind, v.reshape(-1, 3), nn.reshape(-1, 3), uv.reshape(-1, 2), f, tint, mask, g)
            if caps:
                for q, dd, a, b in ((v[0], -d[0], A[0], B[0]), (v[-1], d[-1], A[-1], B[-1])): self.add(kind, q, np.repeat(dd[None], 8, 0), np.stack([a, b], 1), [[0, m, m + 1] for m in range(1, 7)], np.asarray(tint) * .95, mask, g)
        e = pts[[0, n // 2, -1]] if n > 2 else pts; ee = [0, n // 2, n - 1] if n > 2 else [0, n - 1]; body = np.stack([e + sx * x[ee] * s[ee] + sy * y[ee] * u[ee] for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], 1).reshape(-1, 3); k = np.arange(len(e) - 1)[:, None] * 4; c = np.arange(4)[None]; c1 = (c + 1) % 4
        self.plain(draw, body, np.concatenate([np.stack([k + c, k + c1, k + c1 + 4], -1).reshape(-1, 3), np.stack([k + c, k + c1 + 4, k + c + 4], -1).reshape(-1, 3)]), g, kind, tint)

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
        if self.soft(g): seg = min(seg, 4)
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

    def rock(self, c, size, tint, kind="rock", sub=1, rough=.32, flat=.0, mask=0.0, g=None, rot=None, top=None):
        v, f = _ICO[sub]; o = R.uniform(0, 99, 3)
        d = 1 + rough * (fbm(v * 1.5 + o, 2) - .5) * 2
        for _ in range(4):                                  # split faces
            n = unit(R.normal(size=3)); h = R.uniform(.62, .92); k = v @ n; d = np.where(k * d > h, h / np.maximum(k, .05), d)
        p = v * d[:, None] * np.asarray(size, float) / 2
        if flat: p[:, 1] = np.maximum(p[:, 1], -np.asarray(size, float)[1] / 2 * (1 - flat))
        p = p @ (ry(R.uniform(0, 360)) if rot is None else rot).T
        if top is not None: p[:, 1] = np.where(p[:, 1] > top - c[1], top - c[1] + (p[:, 1] - top + c[1]) * .06, p[:, 1])      # worn level by feet and sea
        a, b, e = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; fn = np.cross(b - a, e - a); fn *= np.sign((fn * (a + b + e)).sum(1, keepdims=True))
        n = np.zeros_like(p); [np.add.at(n, f[:, i], fn) for i in range(3)]; n = unit(n)
        t = np.clip(np.asarray(tint) * (.88 + .24 * noise3(v * 2.3 + o))[:, None], 0, 1)
        ax = np.abs(n).argmax(1); uv = np.where((ax == 1)[:, None], p[:, [0, 2]], np.where((ax == 0)[:, None], p[:, [2, 1]], p[:, [0, 1]]))
        if self.soft(g) and sub: k = len(_ICO[sub - 1][0]); draw = (p[:k] * 1.02 + np.asarray(c, float), n[:k], uv[:k], _ICO[sub - 1][1], t[:k] * .5 + t.mean(0) * .5)
        else: draw = (p + np.asarray(c, float), n, uv, f, t)
        self.plain(lambda: self.add(kind, *draw, mask, g), p[:12] + np.asarray(c, float), _ICO[0][1], g, kind, tint)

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

    # --- floors and walls ----------------------------------------------------------------------------------------------
    def flags(self, x, z, top, base, g=None, kind="pave", thick=.16, cuts=None, gap=.012, edge=.020, sink=0.0, mask=0.0, spread=.10, hue=.024, keep=False):
        """One walkable tile cut into paving stones along the tile grid, so the board can be read without an overlay."""
        P = [[(0, 0, 1, 1)], [(0, 0, .5, 1), (.5, 0, 1, 1)], [(0, 0, 1, .5), (0, .5, 1, 1)], [(0, 0, .62, .5), (.62, 0, 1, .5), (0, .5, .38, 1), (.38, .5, 1, 1)],
             [(0, 0, .5, .62), (.5, 0, 1, .38), (0, .62, .5, 1), (.5, .38, 1, 1)], [(0, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)], [(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, .5, 1), (.5, .5, 1, 1)]]
        soft, muted, seen = self.soft(g) and not keep, self.mute, []; self.mute = muted or soft
        q = P[R.choice(7, p=[.10, .12, .12, .20, .20, .14, .12])] if cuts is None else (P[cuts] if isinstance(cuts, int) else cuts)
        for a, b, c, d in q:
            l, r, n, s = (edge if a == 0 else gap), (edge if c == 1 else gap), (edge if b == 0 else gap), (edge if d == 1 else gap)
            x0, x1, z0, z1 = x + a + l, x + c - r, z + b + n, z + d - s
            y = top - thick / 2 + R.uniform(-.012, .008) - sink * R.random()
            til = rx(R.uniform(-.7, .7) + sink * R.uniform(-25, 25)) @ rz(R.uniform(-.7, .7) + sink * R.uniform(-25, 25))
            t = tone(base, spread, hue); seen.append((a, b, c, d, t))
            self.box(kind, ((x0 + x1) / 2, y, (z0 + z1) / 2), (x1 - x0, thick, z1 - z0), t, til, bevel=.026, jit=.004, drop="D", g=g, chip=.12, mask=mask)
        self.mute = muted
        if soft and not muted:                      # one plate a tile; the shader draws the tile grid as a clean line
            A = np.array([(c - a) * (d - b) for a, b, c, d, _ in seen]); mean = (np.array([k[4] for k in seen]) * A[:, None]).sum(0) / A.sum(); parts = seen if A.sum() < .97 else [(0, 0, 1, 1, mean)]
            self.aside(lambda: [self.box(kind, (x + (a + c) / 2, top - thick / 2 - .002, z + (b + d) / 2), (c - a - .016, thick, d - b - .016), t, None, drop="D", g=g, mask=mask) for a, b, c, d, t in parts])

    def ishigaki(self, fr, s0, s1, y0, y1, base, batter=.10, size=(.36, .27), g=None, mask=.15, hue=.03, spread=.17, seed=0, wet=None, bulge=.05):
        """Dry stone wall of uneven boulders (nozura-zumi): a Voronoi cut of the face, every stone a pillow; it leans inwards going up."""
        r = np.random.default_rng(int(abs(fr.o[0]) * 31 + abs(fr.o[2]) * 17 + s0 * 7 + seed) + 5); w, h = size; pts = []
        ny = max(1, int(round((y1 - y0) / h)))
        for j in range(-1, ny + 1):
            nx = int((s1 - s0) / w) + 3
            for i in range(-1, nx): pts.append((s0 + (i + .5 * (j % 2) + r.uniform(-.30, .30)) * w * r.uniform(.96, 1.04), y0 + (j + .5 + r.uniform(-.26, .26)) * (y1 - y0) / ny))
        pts = np.array(pts); d2 = ((pts[:, None] - pts[None]) ** 2 * [1, 1.35]).sum(-1); V, N, U, T, F, K = [], [], [], [], [], []
        lean = lambda y: batter * (y1 - y); tilt = unit(fr.out + UP * batter)
        for k, p in enumerate(pts):
            if not (s0 - w < p[0] < s1 + w): continue
            poly = np.array([[s0, y0], [s1, y0], [s1, y1], [s0, y1]], float)
            for q in np.argsort(d2[k])[1:14]:
                n = (pts[q] - p) * [1, 1.35]; m = (pts[q] + p) / 2; e = (poly - m) @ n; out = []
                for a in range(len(poly)):
                    b = (a + 1) % len(poly)
                    if e[a] <= 0: out.append(poly[a])
                    if e[a] * e[b] < 0: out.append(poly[a] + (poly[b] - poly[a]) * e[a] / (e[a] - e[b]))
                poly = np.array(out)
                if len(poly) < 3: break
            if len(poly) < 3: continue
            c = poly.mean(0); span = poly.max(0) - poly.min(0)
            if span.min() < .05: continue
            rad = poly - c; L = np.maximum(np.linalg.norm(rad, axis=1, keepdims=True), 1e-6); keep = np.concatenate([[True], np.linalg.norm(np.diff(poly, axis=0), axis=1) > .02]); rad, L = rad[keep], L[keep]; n = len(rad)
            if n < 3: continue
            o = c + rad * (1 - .010 / L); m = c + rad * np.clip(1 - .036 / L, .3, 1) * .97; up = r.uniform(.5, 1.25) * bulge; i = len(V)
            t = np.clip(np.asarray(base(c[0], c[1]) if callable(base) else base, float) * r.uniform(1 - spread, 1 + spread) * (1 + r.uniform(-hue, hue, 3)), .01, 1); dirs = rad / L
            if self.soft(g):                          # the stones close up into one even face
                V += list(fr(poly[:, 0], poly[:, 1], lean(poly[:, 1]) + .03)); m_ = len(poly); N += [tilt] * m_; U += list(poly); T += [t] * m_; K += [mask] * m_; F += [[i, i + a, i + a + 1] for a in range(1, m_ - 1)]; continue
            for ring, dep, lean_n, tk in ((o, -.05, 1.1, .62), (m, up, .42, 1.0)):
                P = fr(ring[:, 0], ring[:, 1], lean(ring[:, 1]) + dep); V += list(P); N += list(unit(tilt + (dirs[:, :1] * fr.r + dirs[:, 1:] * UP) * lean_n)); U += list(ring); T += [t * tk] * n; K += [mask] * n
            V.append(fr(c[0], c[1], lean(c[1]) + up * 1.25)); N.append(tilt); U.append(c); T.append(t * 1.04); K.append(mask)
            for a in range(n):
                b = (a + 1) % n; F += [[i + a, i + b, i + n + b], [i + a, i + n + b, i + n + a], [i + n + a, i + n + b, i + 2 * n]]
        T = np.array(T)
        if self.soft(g): T = T.mean(0) + (T - T.mean(0)) * .5
        if wet is not None: T = T * wet(np.array(V))[:, None]
        body = fr(np.array([s0, s1, s1, s0]), np.array([y0, y0, y1, y1]), np.array([lean(y0), lean(y0), 0, 0])); self.plain(lambda: self.add("rock", V, N, U, F, T, K, g), body, [[0, 1, 2], [0, 2, 3]], g, "rock", np.asarray(base(0, 0) if callable(base) else base) * .9)
        nx = max(2, int((s1 - s0) / .5) + 1); S, Y = np.meshgrid(np.linspace(s0, s1, nx), np.linspace(y0, y1, 3)); was, self.quiet = self.quiet, True
        self.sheet("rock", fr(S, Y, batter * (y1 - Y) - .045), np.array([.13, .125, .12]), g=g, flip=False); self.quiet = was

    def corner(self, x, z, sx, sz, y0, y1, base, batter=.10, g=None, mask=.15, h=.27):
        """Corner of two such walls: long squared stones that lie across each other in turn (sangi-zumi). sx, sz: outward side in x and z."""
        n = max(1, int(round((y1 - y0) / h))); h = (y1 - y0) / n
        for k in range(n):
            y = y0 + (k + .5) * h; o = batter * (y1 - y) + .035; a, b = (.62, .34) if k % 2 else (.34, .62); a *= R.uniform(.9, 1.1); b *= R.uniform(.9, 1.1)
            c = np.asarray(base(0, y) if callable(base) else base, float)
            self.box("rock", (x + sx * (o - a / 2), y, z + sz * (o - b / 2)), (a, h - .012, b), tone(c * 1.04, .10), bevel=.035, jit=.012, mask=mask, g=g, chip=.2)

    def coping(self, fr, s0, s1, y, base, w=.34, h=.10, over=.05, step=.62, g=None, mask=0.0, chip=.16, d=0.0):
        """A row of cap stones; they carry the bright line that marks an edge nobody can walk over."""
        n = max(1, int(round((s1 - s0) / step))); e = np.linspace(s0, s1, n + 1); e[1:-1] += R.uniform(-.10, .10, n - 1) * step
        for a, b in zip(e[:-1], e[1:]):
            self.box("stone", fr((a + b) / 2, y + h / 2 + R.uniform(-.008, .008), d + over - w / 2 + R.uniform(-.012, .012)), (b - a - .016, h, w), tone(base, .11), fr.m, bevel=.03, jit=.008, drop="", mask=mask, g=g, chip=chip)

    def kawara(self, a, b, c, d, tint, sag=0.0, lift=0.0, g=None, nu=6, nv=6, thick=.07, discs=True, under=None, col=.20):
        """Slope of smoked tiles: eave a -> b (left to right seen from outside), ridge d -> c. sag hollows it, lift raises the eave corners.
        The rows and columns come from the texture, so they fade cleanly from afar; the eave gets its row of round end tiles."""
        a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d)); wide, high = np.linalg.norm(b - a), np.linalg.norm((d + c - a - b) / 2); m = max(1, int(round(wide / col)))
        def at(u, v):
            u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)); u, v = u[..., None], v[..., None]
            p = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
            return p + UP * (lift * np.abs(2 * u - 1) ** 3 * (1 - v) ** 1.5 - sag * np.sin(np.pi * v) * (1 - .35 * v))
        u, v = np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1); P = at(u[None], v[:, None]); uv = np.stack(np.broadcast_arrays(u[None] * m * .2, -v[:, None] * round(high / .2) * .2 + 6.4), -1); t = np.asarray(tint, float)
        self.plain(lambda: self.sheet("roof", P, np.broadcast_to(t, P.shape), .3, g, uv=uv, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0), P[[0, 0, nv, nv, nv // 2, nv // 2], [0, nu, nu, 0, nu, 0]], [[0, 1, 4], [0, 4, 5], [5, 4, 2], [5, 2, 3]], g, "roof", t)
        was, self.quiet = self.quiet, True
        low = P - UP * thick; self.sheet("wood", low, np.asarray(under if under is not None else [.30, .22, .17], float), g=g, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] >= 0)
        out = unit((a - d) * [1, 0, 1])
        for r0, r1, tk in ((P[0], low[0], .62),): self.add("roof", np.concatenate([r0, r1]) + out * .004, np.repeat(out[None], 2 * (nu + 1), 0), np.concatenate([np.stack([u * wide, 0 * u], 1), np.stack([u * wide, 0 * u + thick], 1)]), [q for i in range(nu) for q in ([i, i + 1, i + nu + 2], [i, i + nu + 2, i + nu + 1])], t * tk, .3, g)
        if discs:
            for i in range(m):
                p = at((i + .5) / m, 0.0) + out * .012 - UP * .012; f = Frame(p, np.cross(UP, out)); k = np.arange(6) * np.pi / 3 + .52; self.plate("roof", f, np.stack([np.cos(k), np.sin(k)], 1) * col * .33, .035, np.clip(t * 1.35, 0, 1), g=g)
        self.quiet = was
        return at

    def ridge(self, a, b, tint, h=.20, w=.16, g=None, ends=True, sag=0.0):
        """Ridge of stacked flat tiles with a round cap and demon-tile ends (plain, without a face)."""
        a, b = np.asarray(a, float), np.asarray(b, float); t = np.asarray(tint, float)
        for k in range(2): self.beam("roof", a + UP * h * (.22 + .36 * k), b + UP * h * (.22 + .36 * k), w * (1.15 - .22 * k), h * .33, t * (1.0 + .16 * k), g=g, step=.6, bevel=.012, bend=sag)
        self.beam("roof", a + UP * h * .92, b + UP * h * .92, w * .62, w * .55, t * 1.3, g=g, step=.6, bevel=.03, bend=sag)
        if ends:
            d = unit(b - a)
            for p, s in ((a, -1), (b, 1)):
                f = Frame(p + d * s * .02, np.cross(UP, d * s)); self.plate("roof", f, np.array([(-.15, -.06), (.15, -.06), (.17, .10), (.10, .26), (.05, .36), (-.05, .36), (-.10, .26), (-.17, .10)]) * (h / .22), .06, t * .95, g=g, bevel=.012)

    def shadow(self):
        """All plain bodies as one soup: positions, triangles, colour and kind per vertex."""
        n = np.cumsum([0] + [len(q[0]) for q in self.shade])
        return np.concatenate([q[0] for q in self.shade]), np.concatenate([q[1] + o for q, o in zip(self.shade, n)]), np.concatenate([np.repeat(q[2][None], len(q[0]), 0) for q in self.shade]), np.concatenate([np.full(len(q[0]), q[3]) for q in self.shade])

    def merged(self):
        out = {}
        for key, lst in self.parts.items():
            o = 0; acc = [[] for _ in range(6)]
            for p in lst:
                for i in range(5): acc[i].append(p[i])
                acc[5].append(p[5] + o); o += len(p[0])
            out[key] = [np.concatenate(a) for a in acc]
        return out
