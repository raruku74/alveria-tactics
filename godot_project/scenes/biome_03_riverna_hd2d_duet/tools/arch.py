"""What the masons and carpenters of the coast know: quays of pale limestone, round arches, white lime on every wall, roofs of orange hollow
tiles, stairs, decks. Buildings show their south and west side and their roof: the camera never turns."""
import numpy as np
from kit import *

STONE, PALE, DARKSTONE, HONEY = rgb("#cfc6b0"), rgb("#e2dac6"), rgb("#a9a08c"), rgb("#d6c39a")
MORTAR, PAVE, CLAY, PLASTER = rgb("#988c74"), rgb("#c9bda4"), rgb("#d68c5e"), rgb("#faf6ed")
OAK, OLDWOOD, BOARD, DECK = rgb("#6b4e38"), rgb("#8f7658"), rgb("#ab8b63"), rgb("#a5845c")
IRON, BRASS, GOLD = rgb("#474a50"), rgb("#c48f3f"), rgb("#dcab45")
JADE, SKYBLUE, IVORY, OCHRE, WHITE, ROSE = rgb("#23877c"), rgb("#4f8fae"), rgb("#f3ecdc"), rgb("#cf9440"), rgb("#ffffff"), rgb("#a8483a")
GREEN = JADE                                         # doors, shutters, lamp posts: the jade of the republic
FLAMES, SMOKES = [], []                              # fires, chimneys: [place, size]; shaders/flame and smoke move them


class Drum:
    """A round wall. s runs along the circle at radius r (from the point that looks south, to the right seen from outside)."""
    def __init__(self, c, r, taper=0.0): self.c, self.rad, self.taper = np.asarray(c, float), r, taper
    def nrm(self, s): a = np.asarray(s, float) / self.rad; return np.stack([np.sin(a), 0 * a + self.taper, np.cos(a)], -1)
    def __call__(self, s, y, d=0.0): s, y, d = np.broadcast_arrays(np.asarray(s, float), np.asarray(y, float), np.asarray(d, float)); a = s / self.rad; r = self.rad - self.taper * y + d; return self.c + np.stack([np.sin(a) * r, y, np.cos(a) * r], -1)


def nrm(fr, s): return fr.nrm(s) if isinstance(fr, Drum) else np.broadcast_to(fr.out, np.shape(s) + (3,))


class Arch:
    """Pointed arch round the line s = c: half width w, straight up to `spring`, point at `apex`."""
    def __init__(self, c, w, spring, apex, y0=0.0): h = apex - spring; self.c, self.w, self.spring, self.apex, self.y0 = c, w, spring, apex, y0; self.k = max((h * h - w * w) / (2 * w), 0.0); self.R = w + self.k
    def half(self, y): y = np.asarray(y, float); return np.where(y < self.spring, self.w, np.maximum(np.sqrt(np.maximum(self.R ** 2 - (y - self.spring) ** 2, 0)) - self.k, 0))
    def gaps(self, a, b): return [] if a >= self.apex or b <= self.y0 else [(self.c - float(self.half(max(a, self.y0))), self.c + float(self.half(max(a, self.y0))))]

    def line(self, n=9, grow=0.0, base=None):
        """The outline from the left foot over the point to the right foot, moved outwards by grow."""
        w, R = self.w + grow, self.R + grow; top = np.arccos(np.clip(self.k / R, -1, 1)); t = np.linspace(0, top, n); x, y = R * np.cos(t) - self.k, self.spring + R * np.sin(t); b = self.y0 if base is None else base; L = np.stack([np.concatenate([[w], x]), np.concatenate([[b], y])], 1); return np.concatenate([L * [-1, 1], L[::-1][1:]]) + [self.c, 0]


class Slot:
    """A square opening."""
    def __init__(self, a, b, y0, y1): self.a, self.b, self.y0, self.y1 = a, b, y0, y1
    def gaps(self, a, b): return [] if a >= self.y1 - .01 or b <= self.y0 + .01 else [(self.a, self.b)]


def quads(M, kind, P, N, UV, tint, mask=0.0, g=None, **kw):
    """P: K x 4 x 3 corners in ring order."""
    K = len(P); i = np.arange(K)[:, None] * 4; M.add(kind, P.reshape(-1, 3), np.asarray(N).reshape(-1, 3), np.asarray(UV).reshape(-1, 2), np.concatenate([i + [0, 1, 2], i + [0, 2, 3]]), tint if np.ndim(tint) < 2 else np.repeat(tint, 4, 0), mask, g, **kw)


def spans(s0, s1, holes, a, b):
    out = [(s0, s1)]
    for h in holes:
        for p, q in h.gaps(a, b): out = [t for (u, v) in out for t in ((u, min(v, p)), (max(u, q), v)) if t[1] - t[0] > .015]
    return out


def blocktint(n, base, spread, r):
    k = r.random(n)[:, None]; hue = np.where(k < .52, STONE, np.where(k < .74, PALE, np.where(k < .87, DARKSTONE, HONEY))) / STONE; return np.clip(np.asarray(base) * (1 + (hue - 1) * .85) * r.uniform(1 - spread * .75, 1 + spread * .6, (n, 1)), .02, 1)


def wall(M, fr, s0, s1, y0, y1, base=STONE, course=.30, brick=.62, holes=(), g="world", kind="stone", bulge=.022, mask=0.0, seed=0, spread=.11, bevel=.016, back=True, wrap=False):
    """Ashlar: every block a pillow of its own depth and tone, joints that never meet, a sheet of mortar behind."""
    r = np.random.default_rng(int(abs(s0 * 131 + y0 * 17 + s1 * 7)) + seed * 101 + 3); n = max(1, int(round((y1 - y0) / course))); e = np.linspace(y0, y1, n + 1); B = []; Sh = []
    for i in range(n):
        a, b = e[i], e[i + 1]; off = r.uniform(.25, .75)
        for u, v in spans(s0, s1, holes, a, b):
            Sh.append((u, v, a, b)); m = max(1, int(round((v - u) / brick))); w = r.uniform(.72, 1.28, m); w = w / w.sum() * (v - u); x = np.concatenate([[u], u + np.cumsum(w)])
            if m > 2 and i % 2: x[1:-1] = np.clip(x[1:-1] + (off - .5) * brick * .9, u + .12, v - .12); x = np.sort(x)
            B += [(p, q, a, b) for p, q in zip(x[:-1], x[1:]) if q - p > .03]
    B = np.array(B); K = len(B); gap = .0065; d = r.uniform(0, bulge, K); big = np.minimum(B[:, 1] - B[:, 0], B[:, 3] - B[:, 2]); bv = np.minimum(bevel, big * .22)
    ox = np.stack([B[:, 0] + gap, B[:, 1] - gap, B[:, 1] - gap, B[:, 0] + gap], 1); oy = np.stack([B[:, 2] + gap, B[:, 2] + gap, B[:, 3] - gap, B[:, 3] - gap], 1); sx, sy = np.array([1, -1, -1, 1]), np.array([1, 1, -1, -1]); worn = bv[:, None] * r.uniform(.7, 1.5, (K, 4)) * np.where(r.random((K, 4)) < .06, 3.2, 1); ix, iy = ox + sx * worn, oy + sy * worn
    O, I = fr(ox, oy, d[:, None] - bevel * 1.05), fr(ix, iy, d[:, None]); out = nrm(fr, ix); rt = np.cross(UP, out); lean = r.normal(0, .035, (K, 1, 2)); diag = unit(out * .9 - rt * sx[None, :, None] - UP * sy[None, :, None]); ni = unit(out + rt * (lean[..., :1]) + UP * lean[..., 1:] + (diag - out) * .16)
    V = np.concatenate([I, O], 1).reshape(-1, 3); Nn = np.concatenate([ni, diag], 1).reshape(-1, 3); ru = np.round(r.random((K, 1, 2)) * 200) / 54.0; UV = np.concatenate([np.stack([ix, iy], -1), np.stack([ox, oy], -1)], 1); UV = UV - UV[:, :1] + ru + .5; T = blocktint(K, base, spread, r); T = np.repeat(np.stack([T, T * .82], 1), 4, 1).reshape(-1, 3)
    f = np.array([[0, 1, 2], [0, 2, 3]] + [q for a in range(4) for q in ((a, 4 + a, 4 + (a + 1) % 4), (a, 4 + (a + 1) % 4, (a + 1) % 4))]); F = (np.arange(K)[:, None, None] * 8 + f[None]).reshape(-1, 3); M.add(kind, V, Nn, UV.reshape(-1, 2), F, T, mask, g, shadow=False)
    if back:
        Sh = np.array([(p, q, a, b) for u, v, a, b in Sh for p, q in (lambda x: zip(x[:-1], x[1:]))(np.linspace(u, v, max(1, int(np.ceil((v - u) / (.5 if isinstance(fr, Drum) else 1.2)))) + 1))]); px = Sh[:, [0, 1, 1, 0]]; py = Sh[:, [2, 2, 3, 3]]; quads(M, kind, fr(px, py, -.0125), nrm(fr, px), np.stack([px, py], -1), MORTAR * .80, mask, g, shadow=False)


def ring(M, fr, A, width=.26, d0=-.02, d1=.05, step=.30, base=PALE, g="world", kind="trim", foot=True, seed=1, alt=None, bevel=.012, grow=0.0):
    """Voussoirs round an arch, standing a little out of the wall. alt: a second tone for every other stone."""
    r = np.random.default_rng(seed + int(abs(A.c) * 10)); L = A.line(40, grow); run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]); i0 = 0 if foot else 1; a, b = run[i0], run[-1 - i0]; n = max(3, int(round((b - a) / step))) | 1; q = np.linspace(a, b, n + 1); at = lambda s: np.stack([np.interp(s, run, L[:, 0]), np.interp(s, run, L[:, 1])], -1)
    for k in range(n):
        u, v = q[k] + .006, q[k + 1] - .006; m = 2 if (at(u) - at(v)) @ (at(u) - at(v)) < .16 else 3; s = np.linspace(u, v, m); p = at(s); t = unit(at(s + .012) - at(s - .012)); nn = np.stack([-t[:, 1], t[:, 0]], 1)
        if n % 2 and k == n // 2: nn = np.array([[-.42, .9], [.42, .9]]) if m == 2 else np.array([[-.42, .9], [0, 1.0], [.42, .9]])
        w = width * (1.12 if k == n // 2 else 1.0); poly = np.concatenate([p, (p + nn * w)[::-1]]); c = (alt if alt is not None and k % 2 else base) * r.uniform(.92, 1.05); M.plate(kind, fr if not isinstance(fr, Drum) else tangent(fr, float(p[:, 0].mean())), poly if not isinstance(fr, Drum) else poly - [float(p[:, 0].mean()), 0], d1 - d0, c, d0, g=g, bevel=bevel, shadow=False)


def tangent(dr, s): n = dr.nrm(s) * [1, 0, 1]; return Frame(dr(s, 0.0, 0.0) + 0 * n, np.cross(UP, unit(n)))


def soffit(M, fr, A, d0, d1, tint=STONE, g="world", kind="stone", n=9, grow=0.0):
    """The inside of an arch from depth d0 (front) to d1 (back)."""
    L = A.line(n, grow); m = max(2, int(abs(d1 - d0) / .5) + 1); D = np.linspace(d0, d1, m); P = fr(L[None, :, 0], L[None, :, 1], D[:, None]); c = fr(np.array(A.c), np.array((A.y0 + A.spring) / 2), np.array((d0 + d1) / 2)); no = np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]); M.sheet(kind, P, tint, g=g, flip=bool((np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))[0, 0] @ (c - P[0, 0])) < 0), shadow=False)


def ledge(M, fr, s0, s1, y, out=.10, h=.12, base=PALE, step=.85, g="world", kind="trim", d=0.0, bevel=.02, seed=0, back=.10, chip=.12, shadow=True):
    """A string course or cap of single stones."""
    r = np.random.default_rng(int(abs(s0 * 37 + y * 91)) + seed); n = max(1, int(round((s1 - s0) / step))); e = np.linspace(s0, s1, n + 1); e[1:-1] += r.uniform(-.10, .10, n - 1) * step
    for a, b in zip(e[:-1], e[1:]):
        f = fr if not isinstance(fr, Drum) else tangent(fr, (a + b) / 2); s = (a + b) / 2 if not isinstance(fr, Drum) else 0.0; dr = -fr.taper * y if isinstance(fr, Drum) else 0.0
        M.box(kind, f(s, y + h / 2, d + dr + (out - back) / 2), (b - a - .010, h, out + back), tone(base, .055, .012), f.m, bevel=bevel, jit=.003, g=g, chip=chip, shadow=shadow)


def quoin(M, x, z, sx, sz, y0, y1, base=PALE, h=.30, long=.46, short=.24, out=.028, g="world"):
    """Pale stones that lie across each other round an outer corner."""
    n = max(1, int(round((y1 - y0) / h))); h = (y1 - y0) / n
    for k in range(n): a, b = (long, short) if k % 2 else (short, long); a *= R.uniform(.92, 1.08); b *= R.uniform(.92, 1.08); M.box("trim", (x + sx * (out - a / 2), y0 + (k + .5) * h, z + sz * (out - b / 2)), (a, h - .012, b), tone(base, .07, .014), bevel=.018, jit=.004, g=g, chip=.16, shadow=False)


def paving(M, x0, x1, z0, z1, y, base=PAVE, skip=None, g="flat", spread=.075):
    for z in range(z0, z1):
        for x in range(x0, x1):
            if skip is None or not skip(x, z): M.flags(x, z, y, base, g=g, spread=spread, hue=.016, gap=.007, edge=.011)


# --- roofs -------------------------------------------------------------------------------------------------------------------------------------
class Slope:
    """One side of a roof: s along the ridge, u down the slope, d out of it. sag: how far the middle of an old roof has sunk."""
    def __init__(self, o, along, down, L=1.0, sag=0.0): self.o, self.r, self.dn = np.asarray(o, float), unit(along), unit(down); n = np.cross(self.r, self.dn); self.n = n if n[1] > 0 else -n; self.m = np.stack([self.r, -self.dn, self.n], 1); self.m = self.m if np.linalg.det(self.m) > 0 else self.m * [-1, 1, 1]; self.L, self.sag = L, sag
    def __call__(self, s, u, d=0.0): s, u, d = np.broadcast_arrays(np.asarray(s, float), np.asarray(u, float), np.asarray(d, float)); return self.o + s[..., None] * self.r + u[..., None] * self.dn + (d - self.sag * np.sin(np.pi * np.clip(s / self.L, 0, 1)))[..., None] * self.n


def tiles(M, sl, L, U, course=.165, width=.175, g="world", seed=0, base=CLAY, span=None, moss=.10):
    """Plain clay tiles with round ends, row over row, each a little askew and burnt a little differently. span(u) -> (s0, s1): the part of
    a hipped side that is there at u. Far roofs get larger, square tiles."""
    r = np.random.default_rng(seed + 900); far = g != "world"; course, width = (course * 2.1, width * 2.3) if far else (course, width); n = int(np.ceil(U / course)); S = []; span = span or (lambda u: (0.0, L))
    for k in range(n):
        u1 = U + .035 - k * course; u0 = u1 - course * 1.35; lo, hi = span(max(min(u1 - course * .5, U), 0)); e = np.arange(np.floor(lo / width) * width - (k % 2) * width * .5, hi + width, width) + r.uniform(-.008, .008); a, b = np.clip(e[:-1], lo, hi), np.clip(e[1:], lo, hi); on = b - a > .03; a, b = a[on], b[on]
        m = len(a); S.append(np.stack([a + .003, b - .003, np.full(m, max(u0, 0.0)), u1 + r.uniform(-.012, .010, m), r.uniform(.016, .030, m), r.uniform(-.005, .005, m)], 1)) if m else None
    S = np.concatenate(S); K = len(S); a, b, u0, u1, d, t = S.T; h = np.random.default_rng(seed + 5); q = h.random(K)[:, None]; patch = fbm(np.stack([a * .55 + seed * 3.1, 0 * a, u1 * .55], -1), 2, 61); hue = np.where(q < .55, CLAY, np.where(q < .72, rgb("#bb6644"), np.where(q < .86, rgb("#8f4032"), np.where(q < .95, rgb("#b4694a"), rgb("#7a4a3c"))))) / rgb("#a8513a"); c = base * hue * h.uniform(.84, 1.12, (K, 1)) * (.90 + .24 * patch[:, None]); mo = np.clip((patch - .60) * 6, 0, 1)[:, None] * moss * 6 * (h.random((K, 1)) < .5); c = c * (1 - np.clip(mo, 0, .55)) + rgb("#76803f") * np.clip(mo, 0, .55); ru = np.round(h.random((K, 1, 2)) * 200) / 54
    if far:
        z = 0 * a + .004; top = np.stack([sl(a, u0, z), sl(b, u0, z), sl(b, u1, d + t), sl(a, u1, d - t)], 1); uv = np.stack([np.stack([a, u0], 1), np.stack([b, u0], 1), np.stack([b, u1], 1), np.stack([a, u1], 1)], 1) + ru; quads(M, "tile", top, np.repeat(unit(sl.n + .10 * sl.dn)[None], 4 * K, 0), uv, c, 0.0, g, shadow=False)
    else:
        w = b - a; rd = np.minimum(.050, w * .42); ss = np.stack([a, b, b, b - w * .24, a + w * .24, a], 1); uu = np.stack([u0, u0, u1 - rd, u1, u1, u1 - rd], 1); dd = np.stack([0 * d + .004, 0 * d + .004, d + t, d + t * .5, d - t * .5, d - t], 1); P = sl(ss, uu, dd); bow = np.array([-.30, .30, .34, .16, -.16, -.34]); nn = unit(sl.n + .10 * sl.dn + bow[:, None] * sl.r); i = np.arange(K)[:, None] * 6; F = np.concatenate([i + f for f in ([0, 1, 2], [0, 2, 5], [5, 2, 3], [5, 3, 4])]); M.add("tile", P.reshape(-1, 3), np.tile(nn, (K, 1)), (np.stack([ss, uu], -1) + ru).reshape(-1, 2), F, np.repeat(c, 6, 0), 0.0, g, shadow=False)
        for i_, j_ in ((2, 3), (3, 4), (4, 5)): q_ = np.stack([P[:, i_], P[:, j_], sl(ss[:, j_], uu[:, j_], dd[:, j_] - .020), sl(ss[:, i_], uu[:, i_], dd[:, i_] - .020)], 1); quads(M, "tile", q_, np.repeat(unit(sl.dn + sl.r * {2: .7, 3: 0, 4: -.7}[i_])[None], 4 * K, 0), np.zeros((K, 4, 2)) + ru, c * .62, 0.0, g, shadow=False)
    us = np.linspace(0, U, 5); ed = np.array([span(u) for u in us]); st = np.linspace(0, 1, 5); grid = sl(ed[:, :1] + (ed[:, 1:] - ed[:, :1]) * st[None], us[:, None], -.02); M.sheet("tile", grid, base * .30, g=g, flip=np.cross(grid[0, 1] - grid[0, 0], grid[1, 0] - grid[0, 0]) @ sl.n > 0 if np.linalg.norm(grid[0, 1] - grid[0, 0]) > 1e-3 else np.cross(grid[4, 1] - grid[4, 0], grid[4, 0] - grid[3, 0]) @ sl.n > 0, shadow=False)


def pantiles(M, sl, L, U, g="world", seed=0, base=CLAY, span=None, pitch=.235, course=.36):
    """Hollow clay tiles: covers bent round over darker pans, row over row, no two burnt alike. span(u) -> (s0, s1) as in tiles().
    Roofs of the town behind get the same waves with far fewer pieces."""
    h = np.random.default_rng(seed + 900); near_ = g == "world"; span = span or (lambda u: (0.0, L)); us = np.linspace(0, U, 60); ed = np.array([span(u) for u in us]); far = g == "far"
    pitch, course = (pitch, course) if near_ else (pitch * 1.45, course * 2.4); n = max(1, int(round(L / pitch))); pitch = L / n; m = max(1, int(round(U / course))); course = U / m
    st = np.linspace(0, 1, 5); u5 = np.linspace(0, U, 5); e5 = np.array([span(u) for u in u5]); grid = sl(e5[:, :1] + (e5[:, 1:] - e5[:, :1]) * st[None], u5[:, None], .004); up_ = np.cross(grid[4, 1] - grid[4, 0], grid[4, 0] - grid[3, 0]) @ sl.n < 0; M.sheet("tile", grid, base * (.66 if near_ else .78), g=g, flip=up_, shadow=False)
    c = (np.arange(n) + .5) * pitch; first = np.array([(lambda ok: us[ok[0]] if len(ok) else np.inf)(np.nonzero((ed[:, 0] <= q) & (ed[:, 1] >= q))[0]) for q in c]); C, R0 = np.meshgrid(np.arange(n), np.arange(m)); C, R0 = C.ravel(), R0.ravel(); u0, u1 = R0 * course, (R0 + 1) * course + .02; u0 = np.maximum(u0 - .05, first[C]); on = u1 - u0 > .06; C, u0, u1 = C[on], u0[on], np.minimum(u1[on], U + .05); K = len(C)
    if not K: return
    s0 = c[C] + h.uniform(-.006, .006, K) * near_; q = h.random(K)[:, None]; patch = fbm(np.stack([s0 * .5 + seed * 3.1, 0 * s0, u1 * .5], -1), 2, 61)[:, None]; hue = np.where(q < .50, CLAY, np.where(q < .70, rgb("#dc8e5e"), np.where(q < .84, rgb("#c26c49"), np.where(q < .95, rgb("#dba47a"), rgb("#b4654a"))))) / CLAY; hue = hue if near_ else 1 + (hue - 1) * .55; T = base * hue * h.uniform(.92, 1.08, (K, 1)) * (.88 + .26 * patch)
    an = np.linspace(-1.35, 1.35, 5 if near_ else 3); r_ = pitch * .36; a_ = len(an); S = s0[:, None] + np.sin(an)[None] * r_; lift = (np.cos(an)[None] - np.cos(1.35)) * r_ * 1.05 + .006; P0, P1 = sl(s0[:, None] + (S - s0[:, None]) * .88, u0[:, None], lift * .86), sl(S, u1[:, None], lift * 1.06 + .012); P = np.concatenate([P0, P1], 1); nn = unit(np.sin(an)[:, None] * sl.r + np.cos(an)[:, None] * sl.n + .06 * sl.dn); i = np.arange(K)[:, None] * 2 * a_; F = np.concatenate([i + f for j in range(a_ - 1) for f in ([j, j + 1, a_ + j + 1], [j, a_ + j + 1, a_ + j])]); ru = np.round(h.random((K, 1, 2)) * 200) / 54; uv = np.concatenate([np.stack([S, np.broadcast_to(u0[:, None], S.shape)], -1), np.stack([S, np.broadcast_to(u1[:, None], S.shape)], -1)], 1) + ru
    M.add("tile", P.reshape(-1, 3), np.tile(nn, (2 * K, 1)), uv.reshape(-1, 2), F, np.repeat(T, 2 * a_, 0), 0.0, g, shadow=False)
    if near_:                                                                    # the mouths of the lowest row and the step from tile to tile
        mid = sl(s0, u1, .004); V = np.concatenate([P1, mid[:, None]], 1); i = np.arange(K)[:, None] * (a_ + 1); M.add("tile", V.reshape(-1, 3), np.repeat(unit(sl.dn + .2 * sl.n)[None], K * (a_ + 1), 0), np.zeros((K * (a_ + 1), 2)) + 3.0, np.concatenate([i + [j, j + 1, a_] for j in range(a_ - 1)]), np.repeat(T * .60, a_ + 1, 0), 0.0, g, shadow=False)


def low_roof(M, x0, z0, x1, z1, y, pitch=.46, over=.24, kind="hip", seed=0, g="world", base=CLAY, sides="swe", body=True):
    """The flat-pitched roof of the coast over a rectangle, eaves at y. kind: hip, x (ridge along x), z (ridge along z), s (leans to the south), w (to the west)."""
    X0, X1, Z0, Z1 = x0 - over, x1 + over, z0 - over, z1 + over; w, d = X1 - X0, Z1 - Z0; cx, cz = (X0 + X1) / 2, (Z0 + Z1) / 2; sg = "shade" if g == "world" else "shadefar"; near_ = g == "world"; r_ = .080 if near_ else .12
    def eave(p, q, out): M.box("trim" if near_ else "plaster", ((p[0] + q[0]) / 2 - out[0] * .06, y - .045, (p[1] + q[1]) / 2 - out[1] * .06), (abs(q[0] - p[0]) + (.12 if out[0] else 0) or .12, .07, abs(q[1] - p[1]) + (.12 if out[1] else 0) or .12), PLASTER * .93, bevel=.01, g=g, shadow=False)
    eave((X0, Z1), (X1, Z1), (0, 1)); eave((X0, Z0), (X0, Z1), (-1, 0))
    if kind == "hip":
        h = min(w, d) / 2 * pitch; e = min(w, d) / 2; top = (max(w, d) - 2 * e) / 2; A, B = ((cx - top, cz), (cx + top, cz)) if w >= d else ((cx, cz - top), (cx, cz + top)); y1 = y + h
        for sd in sides:
            o, al, dn, L = dict(s=((X0, Z1), (1, 0, 0), (0, 1), w), w=((X0, Z0), (0, 0, 1), (-1, 0), d), e=((X1, Z1), (0, 0, -1), (1, 0), d), n=((X1, Z0), (-1, 0, 0), (0, -1), w))[sd]; flat_ = (L == w) == (w >= d); half = e; dn3 = np.array([dn[0] * half, -h, dn[1] * half]); U = float(np.linalg.norm(dn3)); o3 = np.array([o[0], y, o[1]]) - dn3; tp = 2 * top if flat_ and top > 0 else 0.0; sl = Slope(o3, al, dn3); pantiles(M, sl, L, U, g, seed + ord(sd), base, span=lambda u, L=L, U=U, tp=tp: ((L - tp) / 2 * (1 - u / U), L - (L - tp) / 2 * (1 - u / U)))
        P = [(X0, Z1, A if w >= d else B), (X1, Z1, B), (X0, Z0, A), (X1, Z0, B if w >= d else A)]
        for (a, b, t) in P: ridge(M, (t[0], y1 + .02, t[1]), (a, y + .02, b), g, seed + 3, r_, base)
        if top > .05: ridge(M, (A[0], y1 + .03, A[1]), (B[0], y1 + .03, B[1]), g, seed + 9, r_ * 1.1, base)
        if body: V = np.array([[X0, y, Z0], [X1, y, Z0], [X1, y, Z1], [X0, y, Z1], [A[0], y1, A[1]], [B[0], y1, B[1]]]); M.cast(V, [[0, 1, 2], [0, 2, 3]] + ([[0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 4], [2, 4, 3], [3, 4, 0]] if w >= d else [[0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 3], [3, 5, 4], [3, 4, 0]]), sg)
        return y1
    if kind in "xz":
        half = (d if kind == "x" else w) / 2; h = half * pitch; y1 = y + h; a, b = ((X0, y1, cz), (X1, y1, cz)) if kind == "x" else ((cx, y1, Z1), (cx, y1, Z0)); al = unit(np.array(b) - np.array(a)); L = w if kind == "x" else d; lf = np.cross(UP, al)
        for k, sgn in enumerate((1, -1)):
            sl = Slope(a, al, lf * sgn * half - UP * h); U = float(np.hypot(half, h))
            if (kind == "x" and sgn == 1) or (kind == "z" and sgn == -1): pantiles(M, Slope(a, al, unit(lf * sgn * half - UP * h) * .4), L, .4, "town" if near_ else g, seed + 5, base); continue
            pantiles(M, sl, L, U, g, seed + k, base)
        ridge(M, a, b, g, seed, r_ * 1.1, base)
        if body: roof_body(M, a, b, half, h, sg)
        return y1
    half = d if kind == "s" else w; h = half * pitch * .8; y1 = y + h; o, al, dn, L = ((X0, y1, Z0), (1, 0, 0), (0, -h, d), w) if kind == "s" else ((X1, y1, Z0), (0, 0, 1), (-w, -h, 0), d); pantiles(M, Slope(o, al, dn), L, float(np.hypot(half, h)), g, seed, base); ridge(M, o, np.array(o) + np.array(al) * L, g, seed, r_, base)
    if body: V = np.array([[X0, y, Z1], [X1, y, Z1], [X1, y1, Z0], [X0, y1, Z0]] if kind == "s" else [[X0, y, Z0], [X0, y, Z1], [X1, y1, Z1], [X1, y1, Z0]]); M.cast(V, [[0, 1, 2], [0, 2, 3]], sg)
    return y1


def ridge(M, a, b, g="world", seed=0, r_=.085, base=CLAY, sag=0.0):
    """Hollow tiles along a ridge or a hip, bedded in lime."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); far = g != "world"; step = .62 if far else .30; n = max(1, int(round(L / step))); d = (b - a) / L; side = unit(np.cross(d, UP)); up = np.cross(side, d); q = np.random.default_rng(seed + 70); at = lambda t: a + (b - a) * t - UP * sag * np.sin(np.pi * t)
    for i in range(n):
        p0, p1 = at(i / n) - d * .02, at((i + 1) / n) + d * .015; k = q.uniform(.95, 1.06); an = np.linspace(-1.35, 1.35, 4 if far else 6); ring_ = np.sin(an)[:, None] * side + np.cos(an)[:, None] * up; P = np.stack([p0 + ring_ * r_ * k * .92, p1 + ring_ * r_ * k * 1.06]) - up * r_ * .30; m = len(an); f = np.concatenate([[[j, j + 1, m + j + 1], [j, m + j + 1, m + j]] for j in range(m - 1)]); M.add("tile", P.reshape(-1, 3), np.tile(ring_, (2, 1)), np.stack([np.tile(an * r_, 2), np.repeat([0, step], m)], 1), f, tone(base * 1.02, .12, .03), 0.0, g, shadow=False)
        if not far: M.add("tile", np.concatenate([P[1], [p1 - up * r_ * .5]]), np.repeat(d[None], m + 1, 0), np.zeros((m + 1, 2)), [[j, j + 1, m] for j in range(m - 1)], base * .55, 0.0, g, shadow=False)


def roof(M, ridge0, ridge1, half, drop, seed=0, g="world", sides=(True, True), over=.0, wood=OAK, sag=.04, base=CLAY, verge=True):
    """A saddle roof between two ridge points; half = width of one side on the ground, drop = how far the eave lies below the ridge.
    Side 0 falls to the left hand (seen along the ridge), side 1 to the right. sides: a slope no camera sees is left out, its edge is not."""
    a, b = np.asarray(ridge0, float), np.asarray(ridge1, float); al = unit(b - a); L = np.linalg.norm(b - a); lf = np.cross(UP, al); U = float(np.hypot(half, drop)); near_ = g == "world"; sag = sag * min(1, L / 4)
    for k, sg in enumerate((1, -1)):
        sl = Slope(a, al, lf * sg * half - UP * drop, L, sag)
        if not sides[k]:                                                         # only what looks over the ridge and the gable: a strip of tiles, the board at its end
            tiles(M, sl, L, .36, g="town", seed=seed + k, base=base * .8); [M.beam("wood", sl(e, -.02, -.05), sl(e, U + .02, -.05), .05, .17, tone(wood, .05), up=sl.n, step=1.4, g=g) for e in (-.03,)]; continue
        tiles(M, sl, L, U, g=g, seed=seed + k, base=base)
        if near_:
            S_, U_ = np.linspace(-.01, L + .01, 5), np.linspace(U * .55, U, 4); quads(M, "wood", np.array([[sl(p, u, -.050), sl(p, v, -.050), sl(q, v, -.050), sl(q, u, -.050)] for p, q in zip(S_[:-1], S_[1:]) for u, v in zip(U_[:-1], U_[1:])]), np.repeat(-np.asarray(sl.n, float)[None], 48, 0), np.array([[(u, p), (v, p), (v, q), (u, q)] for p, q in zip(S_[:-1], S_[1:]) for u, v in zip(U_[:-1], U_[1:])]), wood * .8, 0.0, g, shadow=False)
            [M.beam("wood", sl(s, U * .78, -.10), sl(s, U - .01, -.10), .075, .10, tone(wood, .1), up=sl.n, step=9, g=g, bevel=.01) for s in np.arange(.10, L, .46)]
        M.bar("wood", sl(np.linspace(0, L, 5 if near_ else 2), np.full(5 if near_ else 2, U - .02), np.full(5 if near_ else 2, -.045)), .03, .085, wood * .85, up=sl.n, g=g)
        if verge: [M.beam("wood", sl(e + o_, -.02, -.035), sl(e + o_, U + .02, -.035), .05, .16, tone(wood, .05), up=sl.n, step=1.4, g=g) for e, o_ in ((0.0, -.03), (L, .03))]
    ridge(M, a - al * .04 + UP * .015, b + al * .04 + UP * .015, g, seed, .095 if near_ else .13, base, sag)
    return U


def roof_body(M, ridge0, ridge1, half, drop, g="shade", hides=True):
    a, b = np.asarray(ridge0, float), np.asarray(ridge1, float); lf = np.cross(UP, unit(b - a)) * half; V = np.array([a, a + lf - UP * drop, a - lf - UP * drop, b, b + lf - UP * drop, b - lf - UP * drop]) + UP * .02; M.cast(V, [[0, 1, 2], [3, 5, 4], [0, 3, 4], [0, 4, 1], [0, 2, 5], [0, 5, 3], [1, 4, 5], [1, 5, 2]], g, hides)


def hip(M, c, w, d, y0, h, seed=0, g="world", top=.0, sides="swen", base=CLAY, flare=0.0):
    """A tent roof over a rectangle: middle c (x, z), eaves w x d at y0, point (or a ridge of `top` metres along x) at y0 + h. flare: the
    foot of the roof turns outwards, as on church towers."""
    x, z = c; steps = [(1.0, 0.0), (0.0, 1.0)] if not flare else [(1.0, 0.0), (1 - flare * 1.55, .13), (0.0, 1.0)]
    for i, s in enumerate(sides):
        out = dict(s=(0, 1), n=(0, -1), w=(-1, 0), e=(1, 0))[s]; al = np.array([1.0, 0, 0]) if s == "s" else np.array([-1.0, 0, 0]) if s == "n" else np.array([0, 0, 1.0]) if s == "w" else np.array([0, 0, -1.0]); span_, dep = (w, d) if s in "sn" else (d, w); tp = top if s in "sn" else 0.0
        for (k0, f0), (k1, f1) in zip(steps[1:], steps[:-1]):                      # from this height (f0) down to that (f1)
            a0, a1 = (span_ - tp) * k0 / 2 + tp / 2, (span_ - tp) * k1 / 2 + tp / 2; o0, o1 = (dep - (0 if s in "sn" else top)) * k0 / 2 + (0 if s in "sn" else top / 2), (dep - (0 if s in "sn" else top)) * k1 / 2 + (0 if s in "sn" else top / 2); p0 = np.array([x, y0 + h * f0, z]) + np.array([out[0], 0, out[1]]) * o0; dn = np.array([out[0] * (o1 - o0), -h * (f0 - f1), out[1] * (o1 - o0)]); U = float(np.linalg.norm(dn)); sl = Slope(p0 - al * a1, al, dn); tiles(M, sl, 2 * a1, U, g=g, seed=seed + i * 7 + int(f0 * 10), base=base, span=lambda u, a0=a0, a1=a1, U=U: (a1 - a0 - (a1 - a0) * u / U, a1 + a0 + (a1 - a0) * u / U))
    for sx, sz in ((-1, 1), (1, 1), (-1, -1)):
        P = [np.array([x + sx * ((w - top) * k / 2 + top / 2), y0 + h * f, z + sz * d * k / 2]) for k, f in steps]; [ridge(M, p + UP * .02, q + UP * .02, g, seed + 3, .075 if g == "world" else .11, base) for p, q in zip(P[:-1], P[1:])]
    if top: ridge(M, (x - top / 2, y0 + h + .02, z), (x + top / 2, y0 + h + .02, z), g, seed + 9, .09, base)


def hip_body(M, c, w, d, y0, h, top=0.0, g="shade"): x, z = c; V = np.array([[x - w / 2, y0, z - d / 2], [x + w / 2, y0, z - d / 2], [x + w / 2, y0, z + d / 2], [x - w / 2, y0, z + d / 2], [x - top / 2, y0 + h, z], [x + top / 2, y0 + h, z]]); M.cast(V, [[0, 1, 2], [0, 2, 3], [0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 4], [2, 4, 3], [3, 4, 0]], g)


# --- timber and plaster -------------------------------------------------------------------------------------------------------------------------
def plaster(M, fr, s0, s1, y0, y1, holes=(), g="world", top=None, tint=PLASTER, d=0.0, seed=0):
    """A coat of lime that is never quite flat. top(s) cuts it along a gable."""
    r = np.random.default_rng(seed + 11); t = tint * r.uniform(.96, 1.03) * (1 + r.uniform(-.012, .012, 3))
    if top is not None: sm = (s0 + s1) / 2; P = np.array([(s0, y0), (s1, y0), (s1, max(float(top(s1)), y0)), (sm, float(top(sm))), (s0, max(float(top(s0)), y0))]); M.add("plaster", fr(P[:, 0], P[:, 1], d), np.repeat(fr.out[None], 5, 0), P, [[0, 1, 2], [0, 2, 3], [0, 3, 4]], t, 0.0, g, shadow=False); return
    ys = sorted({y0, y1} | {float(np.clip(v, y0, y1)) for h in holes for v in ((h.y0, h.y1) if isinstance(h, Slot) else (h.y0, *(h.spring + (h.apex - h.spring) * np.array([0, .35, .62, .82, .94, 1.0]))))}); Q = [(p, q, a, b) for a, b in zip(ys[:-1], ys[1:]) if b - a > .01 for p, q in spans(s0, s1, holes, a, b)]
    if Q: Q = np.array(Q); px, py = Q[:, [0, 1, 1, 0]], Q[:, [2, 2, 3, 3]]; quads(M, "plaster", fr(px, py, d), np.repeat(fr.out[None], 4 * len(Q), 0), np.stack([px, py], -1), t, 0.0, g, exact=False, shadow=False)


def stick(M, fr, p, q, w=.13, out=.035, g="world", tint=OAK, d=0.0, seed=0, thick=.10):
    """One timber of a frame, from p to q (s, y), standing a little out of the plaster."""
    p, q = np.asarray(p, float), np.asarray(q, float); L = np.hypot(*(q - p)); a = np.degrees(np.arctan2(q[1] - p[1], q[0] - p[0])); M.box("wood", fr((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, d + out - thick / 2), (L, w, thick), tone(tint, .09, .02), fr.m @ rz(a), bevel=.012, g=g, shadow=False, ga=0, jit=.004 if g == "world" else 0)


def timber(M, fr, s0, s1, y0, y1, posts, rails=(), braces="", wins=(), g="world", tint=OAK, d=0.0, seed=0, lime=PLASTER, w=.125, plate=True, holes=()):
    """木組みの壁: sill, plate, posts, rails between them, and one letter of `braces` for every bay: / \\ X K V A leaning timbers, w window, . plain,
    - a rail in the middle, D diamond. wins: windows (s, y, w, h) that interrupt nothing but the lime."""
    plaster(M, fr, s0, s1, y0, y1, holes, g, tint=lime, d=d, seed=seed); st = lambda p, q, w_=w, o=.035: stick(M, fr, p, q, w_, o, g, tint, d, seed)
    st((s0 - .02, y0 + w * .5), (s1 + .02, y0 + w * .5), w * 1.15, .050); (st((s0 - .02, y1 - w * .5), (s1 + .02, y1 - w * .5), w * 1.1, .048) if plate else None); P = list(posts); lo, hi = y0 + w * 1.1, y1 - w * (1.05 if plate else 0)
    for x in P: st((x, lo), (x, hi), w * (1.15 if x in (P[0], P[-1]) else .95), .042)
    for i, k in enumerate(braces):
        if i + 1 >= len(P): break
        a, b = P[i] + w * .5, P[i + 1] - w * .5; m = (lo + hi) / 2; n_ = w * .78
        if k in "/X": st((a, lo), (b, hi), n_, .026)
        if k in "\\X": st((b, lo), (a, hi), n_, .030)
        if k == "K": st((a, m), (b, hi), n_, .026); st((a, m), (b, lo), n_, .026)
        if k == "V": st((a, hi), ((a + b) / 2, lo), n_, .026); st((b, hi), ((a + b) / 2, lo), n_, .026)
        if k == "A": st((a, lo), ((a + b) / 2, hi), n_, .026); st((b, lo), ((a + b) / 2, hi), n_, .026)
        if k == "D": c = (a + b) / 2; [st(p, q, n_, .026) for p, q in (((a, m), (c, hi)), ((c, hi), (b, m)), ((b, m), (c, lo)), ((c, lo), (a, m)))]
        if k in "-=": st((a, m), (b, m), n_, .030)
        if k == "=": st((a, lo), (b, m), n_ * .9, .024); st((b, lo), (a, m), n_ * .9, .026)
    for a, b, y in rails: st((a, y), (b, y), w * .85, .034)


def boards(M, fr, s0, s1, y0, y1, w=.20, holes=(), base=BOARD, kind="board", g="world", seed=0, top=None, d=0.0, spread=.13):
    """Upright boards; top(s) cuts them along a gable."""
    r = np.random.default_rng(seed + 47); n = max(1, int(round((s1 - s0) / w))); e = np.linspace(s0, s1, n + 1); V, UV, T, N_ = [], [], [], []
    for a, b in zip(e[:-1], e[1:]):
        o = r.uniform(0, .018); c = np.asarray(base) * r.uniform(1 - spread, 1 + spread * .6) * (1 + r.uniform(-.02, .02, 3)); ya, yb = (y1, y1) if top is None else (float(top(a)), float(top(b)))
        if max(ya, yb) <= y0 + .01: continue
        cut_ = [(y0, None)]
        for h in holes:
            if h.gaps(y0 + .01, y1) or True:
                g_ = h.gaps(max(getattr(h, "y0", 0), y0) + .02, max(getattr(h, "y0", 0), y0) + .04)
                if g_ and g_[0][0] < (a + b) / 2 < g_[0][1]: cut_ = [q for q in ((y0, h.y0) if h.y0 > y0 + .02 else None, (getattr(h, "y1", None) or h.apex, None)) if q]
        for p, q in cut_:
            ta, tb = (ya, yb) if q is None else (q, q)
            if max(ta, tb) - p < .02: continue
            u = r.integers(0, 200) / 54; V.append(fr(np.array([a + .004, b - .004, b - .004, a + .004]), np.array([p, p, max(tb, p), max(ta, p)]), np.full(4, d + o))); UV.append([[p + u, a], [p + u, b], [tb + u, b], [ta + u, a]]); T.append(c); N_.append(np.repeat(fr.out[None], 4, 0)); V.append(fr(np.array([a + .004, a + .004, a + .004, a + .004]), np.array([p, max(ta, p), max(ta, p), p]), np.array([d + o, d + o, d - .02, d - .02]))); UV.append([[p + u, 0], [ta + u, 0], [ta + u, .03], [p + u, .03]]); T.append(c * .7); N_.append(np.repeat(-fr.r[None], 4, 0))
    if V: quads(M, kind, np.array(V), np.array(N_), np.array(UV, float), np.array(T), 0.0, g, shadow=False)
    if top is None: quads(M, kind, fr(np.array([[s0, s1, s1, s0]]), np.array([[y0, y0, y1, y1]]), np.full((1, 4), d - .022)), np.repeat(fr.out[None], 4, 0), np.zeros((4, 2)), np.asarray(base) * .25, 0.0, g, shadow=False)
    else: q = (s0 + s1) / 2; M.add(kind, fr(np.array([s0, s1, s1, q, s0]), np.array([y0, y0, max(float(top(s1)), y0), float(top(q)), max(float(top(s0)), y0)]) - .01, np.full(5, d - .022)), np.repeat(fr.out[None], 5, 0), np.zeros((5, 2)), [[0, 1, 2], [0, 2, 3], [0, 3, 4]], np.asarray(base) * .25, 0.0, g, shadow=False)


def pane(M, fr, s, y, w=.42, h=.56, g="world", glow=.8, frame=OAK, d=.0, shutters=None, box=None, sill=True, cross=True, open_=0.0, arch=False):
    """A window of small leaded panes, warm behind; shutters laid back against the wall, a box of flowers."""
    near_ = g == "world"; a = np.linspace(0, np.pi, 7); L = np.array([(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]) if not arch else np.concatenate([[(-w / 2, 0), (w / 2, 0)], np.stack([np.cos(a) * w / 2, h - w / 2 + np.sin(a) * w / 2], 1)]); M.plate("lattice", fr, L + [s, y], .0, rgb("#d9d2bd"), d + .010, g=g, shadow=False, exact=True, mask=glow)
    bars = ((-w / 2 - .030, h / 2, .060, h + .10), (w / 2 + .030, h / 2, .060, h + .10), (0, h + .030, w + .12, .065)) if not arch else ()
    for q, b, c, e in bars + (((0, h / 2, .032, h), (0, h * .60, w, .032)) if cross else ()): M.box("wood", fr(s + q, y + b, d + (.030 if c > .04 and e > .04 else .018)), (c, e, .07 if c > .04 and e > .04 else .03), tone(frame, .05), fr.m, bevel=.010, g=g, shadow=False)
    if sill: M.box("wood" if not arch else "trim", fr(s, y - .035, d + .055), (w + .20, .065, .15), tone(frame if not arch else PALE, .05), fr.m, bevel=.012, g=g, shadow=False)
    if shutters is not None:
        for q in (-1, 1):
            c = s + q * (w * .75 + .075); M.box("paint", fr(c, y + h / 2, d + .030), (w * .48, h + .06, .030), tone(shutters, .06), fr.m, bevel=.007, g=g, shadow=False)
            if near_: [M.box("paint", fr(c, y + h * v, d + .050), (w * .44, .045, .018), tone(shutters * .82, .05), fr.m, bevel=.004, g=g, shadow=False) for v in (.16, .84)]
    if box is not None and near_: from_ = fr(s, y - .085, d + .13); M.box("wood", from_, (w + .16, .12, .13), tone(OLDWOOD, .06), fr.m, bevel=.010, g=g, shadow=False); from trees import cell, WHITE_; n = 3; c = np.stack([from_ + fr.r * q + UP * .115 + fr.out * .055 for q in np.linspace(-w * .38, w * .38, n)]); M.cards(c, np.repeat(unit(fr.out + UP)[None], n, 0), np.repeat(fr.r[None], n, 0), np.repeat(UP[None], n, 0), [[.36, .36]] * n, cell("box", np.full(n, box) + (0 * np.arange(n))), WHITE_ * R.uniform(.92, 1.10, (n, 1)), .10, "leaf")


def door(M, fr, s, w=.9, h=1.75, tint=GREEN, g="world", d=.0, arch=True, frame=OAK, y0=0.0, step=True):
    """Planks, iron straps, a frame; round above when arch."""
    a = np.linspace(0, np.pi, 9); L = np.concatenate([[(w / 2, 0)], np.stack([np.cos(a) * w / 2, h - w * .5 + np.sin(a) * w * .5], 1), [(-w / 2, 0)]]) if arch else np.array([(w / 2, 0), (w / 2, h), (-w / 2, h), (-w / 2, 0.0)]); L = L + [s, y0]; M.plate("paint", fr, L, .03, tone(tint, .05), d - .01, g=g, shadow=False); m = max(2, int(w / .15))
    for k in range(1, m): x = s - w / 2 + k * w / m; hh = h if not arch else h - w * .5 + np.sqrt(max(w * w / 4 - (x - s) ** 2, 0)); M.box("wood", fr(x, y0 + (hh - .04) / 2, d + .021), (.012, hh - .06, .008), np.asarray(tint) * .35, fr.m, bevel=0, g=g, shadow=False)
    for y in (.30, h * .62): M.box("iron", fr(s - .05, y0 + y, d + .032), (w * .84, .060, .022), IRON, fr.m, bevel=.006, g=g, shadow=False); [M.box("iron", fr(s - w * .40 + q * w * .175, y0 + y, d + .046), (.026, .026, .014), IRON * 1.3, fr.m, bevel=.004, g=g, shadow=False) for q in range(5)] if g == "world" else None
    M.lathe("gold", fr(np.array(s + w * .32), np.array(y0 + h * .46), np.array(d + .04)), [(0, .030), (.02, .036), (.05, .016)], BRASS, 8 if g == "world" else 5, rot=fr.m @ rx(90), g=g, shadow=False)
    if frame is not None and not arch: [M.box("wood", fr(s + q * (w / 2 + .05), y0 + h / 2, d + .03), (.11, h + .04, .11), tone(frame, .04), fr.m, bevel=.014, g=g, shadow=False) for q in (-1, 1)]; M.box("wood", fr(s, y0 + h + .05, d + .04), (w + .26, .13, .13), tone(frame, .04), fr.m, bevel=.016, g=g, shadow=False)
    if step: M.box("trim", fr(s, y0 - .01, d + .17), (w + .26, .10, .36), tone(PALE, .05), fr.m, bevel=.02, g=g)


def chimney(M, c, top, w=.44, seed=0, s=1.0, g="world", smoke=True):
    """A stack of stone with a cap of tiles."""
    x, y, z = c
    for fr in (south(x - w / 2, y, z + w / 2), west(x - w / 2, y, z - w / 2)): wall(M, fr, 0, w, 0, top - y, course=.15 if g == "world" else .3, brick=.23 if g == "world" else .5, seed=seed, spread=.14, bulge=.025, g=g, base=HONEY * .96)
    M.solid(x - w / 2 + .02, y, z - w / 2 + .02, x + w / 2 - .02, top, z + w / 2 - .02, "shade" if g == "world" else "shadefar"); M.box("trim", (x, top + .03, z), (w + .14, .07, w + .14), tone(PALE, .04), bevel=.016, g=g, shadow=False); M.box("stone", (x, top + .068, z), (w * .62, .01, w * .62), rgb("#241d1a"), bevel=0, g=g, shadow=False); [M.box("trim", (x + a * w * .38, top + .13, z + b * w * .38), (.08, .13, .08), tone(PALE, .05), bevel=.01, g=g, shadow=False) for a in (-1, 1) for b in (-1, 1)]
    for q in (-1, 1): M.box("tile", (x + q * w * .24, top + .26, z), (w * .66, .035, w + .10), tone(CLAY, .08), rz(-q * 26), bevel=.008, g=g, shadow=False)
    if smoke: SMOKES.append((np.array([x, top + .24, z]) if M.at is None else M.at[0] @ np.array([x, top + .24, z]) + M.at[1], s))


# --- stairs, decks -----------------------------------------------------------------------------------------------------------------------------
def stairs(M, x0, x1, z0, z1, lo, hi, n=5, base=PALE, g="flat", seed=0):
    """A flight of stone that climbs towards z0, its treads hollowed by feet."""
    d = (z1 - z0) / n; hs = (hi - lo) / n; r = np.random.default_rng(seed + 5)
    for i in range(n):
        y = lo + hs * (i + 1); zc = z1 - d * (i + .5); e = np.linspace(x0, x1, int(round((x1 - x0) / .8)) + 1); e[1:-1] += r.uniform(-.12, .12, len(e) - 2); [M.box("trim", ((a + b) / 2, y - .05, zc - .02), (b - a - .008, .10, d + .06), tone(base, .07, .014), bevel=.018, jit=.004, g=g, drop="B", chip=.25) for a, b in zip(e[:-1], e[1:])]; f = south(x0, 0, z1 - d * i - .018); S, Y = np.array([[0, x1 - x0, x1 - x0, 0]]), np.array([[y - hs, y - hs, y - .09, y - .09]]); quads(M, "stone", f(S, Y, 0.0), np.repeat(f.out[None], 4, 0), np.stack([S, Y], -1), STONE * .70, 0.0, "flat", shadow=False)
    P = np.array([[x0, lo - .11, z1 + .02], [x1, lo - .11, z1 + .02], [x1, hi - .11, z0 + .02], [x0, hi - .11, z0 + .02]]); M.add("stone", P, np.repeat(unit(np.array([[0, 1.0, 1.0]])), 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], MORTAR * .6, 0.0, "flat", shadow=False)


def coping(M, fr, s0, s1, y, seed=0, out=.08, h=.12, back=.30, base=PALE): ledge(M, fr, s0, s1, y - h, out, h, base, .72, back=back, seed=seed, shadow=False)


def rubble(M, fr, s0, s1, y0, y1, seed=0, g="world", base=STONE, tops=None): wall(M, fr, s0, s1, y0, y1, base, course=.21, brick=.34, seed=seed, spread=.20, bulge=.055, bevel=.026, g=g)


def deck(M, x0, x1, z0, z1, y, along="x", w=.19, base=DECK, g="world", seed=0, thick=.06, gap=.012):
    """Planks side by side; along = the way they run."""
    r = np.random.default_rng(seed + 13); a, b = (z0, z1) if along == "x" else (x0, x1); n = int(round((b - a) / w)); e = np.linspace(a, b, n + 1)
    for p, q in zip(e[:-1], e[1:]): j = r.uniform(-.03, .03, 2); c = tone(base, .15, .02); M.box("wood", ((x0 + x1) / 2 + j[0], y - thick / 2 + r.uniform(-.006, .004), (p + q) / 2) if along == "x" else ((p + q) / 2, y - thick / 2 + r.uniform(-.006, .004), (z0 + z1) / 2 + j[0]), (x1 - x0, thick, q - p - gap) if along == "x" else (q - p - gap, thick, z1 - z0), c, bevel=.008, g=g, shadow=False)
    M.solid(x0, y - thick, z0, x1, y - .005, z1)
