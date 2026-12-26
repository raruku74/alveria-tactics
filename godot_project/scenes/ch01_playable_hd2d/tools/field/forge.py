"""Geometry kernel of the contest chapter: bevelled masonry, lathes, tubes, planks and SDF sculpting (NumPy only).
Every part goes into Forge.add(material, chunk, ...). world.py lays the cathedral out, bake.py lights it."""
import numpy as np

rng = np.random.default_rng(20260114)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def yaw(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def euler(x=0, y=0, z=0):
    x, z = np.radians(x), np.radians(z)
    rx = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]])
    rz = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]])
    return yaw(y) @ rx @ rz


# --- bevelled block: 24 vertices, normals of the main faces shared by the chamfers --------------------------------
_S = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
_AX = np.repeat(np.arange(3)[None], 8, 0)


def _block_topology():
    idx = lambda c, a: c * 3 + a
    corner = {tuple(s): i for i, s in enumerate(_S.astype(int))}
    quads, owner = [], []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            q = []
            for (u, v) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]; k[a] = s; k[b] = u; k[c] = v
                q.append(idx(corner[tuple(k)], a))
            quads.append(q if s > 0 else q[::-1]); owner.append((a, s))
    edges = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for sb in (-1, 1):
            for sc in (-1, 1):
                k0 = [0, 0, 0]; k0[a] = -1; k0[b] = sb; k0[c] = sc
                k1 = list(k0); k1[a] = 1
                c0, c1 = corner[tuple(k0)], corner[tuple(k1)]
                q = [idx(c0, b), idx(c1, b), idx(c1, c), idx(c0, c)]
                edges.append(q if sb * sc < 0 else q[::-1])
    tris = []
    for i, s in enumerate(_S):
        t = [idx(i, 0), idx(i, 1), idx(i, 2)]
        tris.append(t if s.prod() > 0 else t[::-1])
    return quads, owner, edges, tris


_Q, _OWN, _E, _T = _block_topology()


def _tri(quads):
    out = []
    for q in quads:
        out += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    return out


def _fix(v, f, want):
    """Orient triangles so their geometric normal agrees with the wanted vertex normals (Godot: clockwise front)."""
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    g = np.cross(b - a, c - a)
    flip = (g * (want[f[:, 0]] + want[f[:, 1]] + want[f[:, 2]])).sum(1) > 0
    f = f.copy(); f[flip] = f[flip][:, ::-1]
    return f


class Forge:
    def __init__(self):
        self.parts = {}

    def add(self, mat, v, n, f, tint, extra=0.0, chunk=None):
        """tint: rgb or per-vertex rgb (linear albedo); extra: 0..1 material mask (moss for stone)."""
        v = np.asarray(v, float); n = unit(n); f = np.asarray(f, int).reshape(-1, 3)
        t = np.broadcast_to(np.asarray(tint, float), v.shape).copy()
        e = np.broadcast_to(np.asarray(extra, float), (len(v),)).copy()
        self.parts.setdefault((mat, chunk), []).append((v, n, _fix(v, f, n), t, e))

    def block(self, mat, c, size, tint, rot=None, bevel=0.03, jitter=0.0, drop=(), extra=0.0, chunk=None):
        """drop: main faces to leave out, e.g. ('y-',)."""
        h = np.asarray(size, float) * 0.5
        b = np.minimum(bevel, h * 0.45)
        pos = np.repeat((_S * h)[:, None], 3, 1)
        if jitter:
            pos = pos + rng.uniform(-jitter, jitter, (8, 1, 3))
        inset = np.where(np.eye(3)[None] > 0, 0.0, 1.0)
        pos = pos - _S[:, None] * inset * b
        nor = _S[:, None] * np.eye(3)[None]
        v, n = pos.reshape(-1, 3), nor.reshape(-1, 3)
        names = {(0, -1): "x-", (0, 1): "x+", (1, -1): "y-", (1, 1): "y+", (2, -1): "z-", (2, 1): "z+"}
        q = [q for q, o in zip(_Q, _OWN) if names[o] not in drop]
        f = np.array(_tri(q) + _tri(_E) + _T)
        if rot is not None:
            v, n = v @ np.asarray(rot).T, n @ np.asarray(rot).T
        self.add(mat, v + np.asarray(c, float), n, f, tint, extra, chunk)

    def grid(self, mat, p, tint, extra=0.0, closed_u=False, chunk=None, flip=False):
        """Smooth surface through a (rows, cols, 3) lattice."""
        r, c = p.shape[:2]
        du = (np.roll(p, -1, 1) - np.roll(p, 1, 1)) if closed_u else np.gradient(p, axis=1)
        dv = np.gradient(p, axis=0)
        n = np.cross(du, dv)
        if flip: n = -n
        i = np.arange(r - 1)[:, None]; cols = c if closed_u else c - 1
        j = np.arange(cols)[None]
        a = i * c + j; b = i * c + (j + 1) % c; d = a + c; e = b + c
        f = np.concatenate([np.stack([a, b, e], -1).reshape(-1, 3), np.stack([a, e, d], -1).reshape(-1, 3)])
        t = np.asarray(tint, float)
        if t.ndim == 3: t = t.reshape(-1, 3)
        x = np.asarray(extra, float)
        if x.ndim == 2: x = x.reshape(-1)
        self.add(mat, p.reshape(-1, 3), n.reshape(-1, 3), f, t, x, chunk)

    def lathe(self, mat, base, prof, tint, seg=20, lobes=0, depth=0.0, power=1.0, cap=True, rot=None, extra=0.0, chunk=None, phase=0.0):
        """prof: [(y, r)], lobes/depth: clustered-shaft or fluted cross-section."""
        prof = np.asarray(prof, float)
        a = np.linspace(0, 2 * np.pi, seg, endpoint=False) + phase
        k = 1.0 + (depth * (np.abs(np.cos(a * lobes * 0.5)) ** power - 0.5) if lobes else 0.0 * a)
        y, r = prof[:, 0][:, None], prof[:, 1][:, None]
        p = np.stack([r * k * np.cos(a), np.repeat(y, seg, 1), r * k * np.sin(a)], -1)
        if rot is not None: p = p @ np.asarray(rot).T
        p = p + np.asarray(base, float)
        c = p.mean((0, 1))
        nflip = ((np.cross(np.roll(p, -1, 1) - np.roll(p, 1, 1), np.gradient(p, axis=0)) * (p - p.mean(1, keepdims=True))).sum() < 0)
        self.grid(mat, p, tint, extra, True, chunk, bool(nflip))
        if cap:
            for row, s in ((0, -1), (-1, 1)):
                if prof[row, 1] < 1e-3: continue
                ring = p[row]; m = ring.mean(0); up = np.array([0, s, 0.0])
                if rot is not None: up = np.asarray(rot) @ up
                v = np.concatenate([ring, m[None]])
                f = np.array([[i, (i + 1) % seg, seg] for i in range(seg)])
                self.add(mat, v, np.repeat(up[None], seg + 1, 0), f, tint if np.asarray(tint).ndim == 1 else np.asarray(tint).reshape(-1, 3).mean(0), extra, chunk)

    def tube(self, mat, pts, radius, tint, seg=6, extra=0.0, chunk=None):
        pts = np.asarray(pts, float); r = np.broadcast_to(np.asarray(radius, float), (len(pts),))
        d = unit(np.gradient(pts, axis=0))
        ref = np.array([0, 1, 0.0]) if abs(d[:, 1]).mean() < 0.8 else np.array([1, 0, 0.0])
        s = unit(np.cross(d, ref)); u = np.cross(s, d)
        a = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        ring = (np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * u[:, None])
        p = pts[:, None] + ring * r[:, None, None]
        i = np.arange(len(pts) - 1)[:, None]; j = np.arange(seg)[None]
        A = i * seg + j; B = i * seg + (j + 1) % seg
        f = np.concatenate([np.stack([A, B, B + seg], -1).reshape(-1, 3), np.stack([A, B + seg, A + seg], -1).reshape(-1, 3)])
        self.add(mat, p.reshape(-1, 3), ring.reshape(-1, 3), f, tint, extra, chunk)

    def sculpt(self, mat, sdf, lo, hi, cell, tint, extra=0.0, chunk=None):
        """Naive surface nets over sdf(P) < 0. tint/extra may be functions of (points, normals)."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        m = np.ceil((hi - lo) / cell).astype(int) + 1
        ax = [lo[i] + np.arange(m[i]) * cell for i in range(3)]
        g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
        d = np.empty(m, np.float32)
        for s in range(0, m[1], 24):
            d[:, s:s + 24] = sdf(g[:, s:s + 24])
        v, f = surface_nets(d)
        p = lo + v * cell
        e = cell * 0.6
        n = np.stack([sdf(p + np.eye(3)[i] * e) - sdf(p - np.eye(3)[i] * e) for i in range(3)], -1)
        n = unit(n)
        t = tint(p, n) if callable(tint) else tint
        x = extra(p, n) if callable(extra) else extra
        self.add(mat, p, n, f, t, x, chunk)
        return len(f)

    def merged(self):
        out = {}
        for key, lst in self.parts.items():
            off = 0; V, N, F, T, E = [], [], [], [], []
            for v, n, f, t, e in lst:
                V.append(v); N.append(n); F.append(f + off); T.append(t); E.append(e); off += len(v)
            out[key] = [np.concatenate(x) for x in (V, N, F, T, E)]
        return out


def surface_nets(d):
    s = d < 0
    nx, ny, nz = d.shape
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cnt = sum(s[i:nx - 1 + i, j:ny - 1 + j, k:nz - 1 + k].astype(np.int8) for i, j, k in corners)
    act = np.argwhere((cnt > 0) & (cnt < 8))
    index = np.full((nx - 1, ny - 1, nz - 1), -1, np.int64)
    index[tuple(act.T)] = np.arange(len(act))
    acc = np.zeros((len(act), 3)); num = np.zeros(len(act))
    for a in corners:
        for ax in range(3):
            if a[ax]: continue
            b = list(a); b[ax] = 1
            da = d[tuple((act + a).T)]; db = d[tuple((act + b).T)]
            cross = (da < 0) != (db < 0)
            t = np.where(cross, da / np.where(cross, da - db, 1), 0)
            p = np.repeat(np.array(a, float)[None], len(act), 0); p[:, ax] = t
            acc[cross] += p[cross]; num[cross] += 1
    v = act + acc / np.maximum(num, 1)[:, None]
    F = []
    for ax in range(3):
        o1, o2 = [(1, 2), (0, 2), (0, 1)][ax]
        sl0 = [slice(None)] * 3; sl1 = [slice(None)] * 3
        sl0[ax] = slice(0, -1); sl1[ax] = slice(1, None)
        e = np.argwhere(s[tuple(sl0)] != s[tuple(sl1)])
        e = e[(e[:, o1] > 0) & (e[:, o2] > 0) & (e[:, o1] < d.shape[o1] - 1) & (e[:, o2] < d.shape[o2] - 1)]
        q = []
        for (u, w) in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            c = e.copy(); c[:, o1] += u; c[:, o2] += w
            q.append(index[tuple(c.T)])
        q = np.stack(q, -1)
        q = q[(q >= 0).all(1)]
        F += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    return v, np.concatenate(F)


# --- noise -----------------------------------------------------------------------------------------------------------
_tab = np.random.default_rng(7).random((64, 64, 64)).astype(np.float32)


def noise3(p):
    p = np.asarray(p, float); i = np.floor(p).astype(int); f = p - i; f = f * f * (3 - 2 * f)
    out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2])
                out = out + w * _tab[(i[..., 0] + a) & 63, (i[..., 1] + b) & 63, (i[..., 2] + c) & 63]
    return out


def fbm(p, octaves=3):
    s, a, t = 0, 0.5, 0
    for _ in range(octaves):
        s = s + a * noise3(p); t += a; a *= 0.5; p = np.asarray(p) * 2.03 + 11.7
    return s / t


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def capsule(p, a, b, ra, rb=None):
    a, b = np.asarray(a, float), np.asarray(b, float); rb = ra if rb is None else rb
    pa, ba = p - a, b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)


def ellipsoid(p, c, r):
    q = (p - np.asarray(c, float)) / np.asarray(r, float)
    k = np.linalg.norm(q, axis=-1)
    return (k - 1) * min(r)


def box(p, c, h, r=0.0):
    q = np.abs(p - np.asarray(c, float)) - (np.asarray(h, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
