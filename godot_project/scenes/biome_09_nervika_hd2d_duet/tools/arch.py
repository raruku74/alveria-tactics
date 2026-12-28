"""What the builders of Nervika know: walls of grey-white granite, log bodies on stone caps, galleries, steep slate roofs with their load
of snow, icicles, frozen falls, stairs, bridges. Buildings show their south and west side and their roof: the camera never turns."""
import numpy as np
from kit import *

GRANITE, PALE, DARKSTONE, ROSY = rgb("#aeafb0"), rgb("#c6c6c5"), rgb("#8d9095"), rgb("#b3aaa4")
MORTAR, PAVE, SLATE = rgb("#74777e"), rgb("#abacae"), rgb("#5f7590")
TAR, TIMBER, OLDWOOD, BIRCHW, DECK = rgb("#5e4231"), rgb("#76583f"), rgb("#9c8468"), rgb("#d2b88e"), rgb("#8d7359")
IRON, BRASS, GOLD = rgb("#474b54"), rgb("#c48f3f"), rgb("#e6b24c")
BLUE, OCHRE, CREAM, WHITE = rgb("#28549a"), rgb("#9e3b2b"), rgb("#eee6d4"), rgb("#ffffff")
FLAMES, SMOKES = [], []                            # fires and chimneys: [place, size]; shaders/flame and smoke move them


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
    k = r.random(n)[:, None]; hue = np.where(k < .50, GRANITE, np.where(k < .72, PALE, np.where(k < .88, DARKSTONE, ROSY))) / GRANITE; return np.clip(np.asarray(base) * (1 + (hue - 1) * .80) * r.uniform(1 - spread * .75, 1 + spread * .6, (n, 1)), .02, 1)


def wall(M, fr, s0, s1, y0, y1, base=GRANITE, course=.30, brick=.62, holes=(), g="world", kind="stone", bulge=.022, mask=0.0, seed=0, spread=.11, bevel=.016, back=True, wrap=False):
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


def soffit(M, fr, A, d0, d1, tint=GRANITE, g="world", kind="stone", n=9, grow=0.0):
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
    """One side of a roof: s along the ridge, u down the slope, d out of it."""
    def __init__(self, o, along, down): self.o, self.r, self.dn = np.asarray(o, float), unit(along), unit(down); n = np.cross(self.r, self.dn); self.n = n if n[1] > 0 else -n; self.m = np.stack([self.r, -self.dn, self.n], 1); self.m = self.m if np.linalg.det(self.m) > 0 else self.m * [-1, 1, 1]
    def __call__(self, s, u, d=0.0): s, u, d = np.broadcast_arrays(np.asarray(s, float), np.asarray(u, float), np.asarray(d, float)); return self.o + s[..., None] * self.r + u[..., None] * self.dn + d[..., None] * self.n


def load(L, U, seed, lo=.45, hi=.95, over=.06):
    """How the snow lies on a slope: thick above, broken off along a ragged line, with a tongue or two that reach the eaves."""
    def cover(s, u): w = fbm(np.stack([s * .55 + seed * 5.1, 0 * s, 0 * s + seed], -1), 3, 61); w2 = fbm(np.stack([s * 1.9 + seed, 0 * s, u * 1.1], -1), 2, 62); edge = U * (lo + (hi - lo) * np.clip((w - .30) * 2.6, 0, 1)) + (w2 - .5) * .55; return (edge - u) * .82
    return cover


def slates(M, sl, L, U, cover=None, course=.235, width=.24, g="world", seed=0, base=SLATE):
    """Split slates in rows, each a little askew; those deep under the snow are left out."""
    r = np.random.default_rng(seed + 900); n = int(np.ceil(U / course)); S = []; far = g != "world"
    if far: course, width, n = course * 1.7, width * 1.8, int(np.ceil(U / course / 1.7))
    for k in range(n):
        u1 = U - k * course; u0 = u1 - course * 1.25; e = np.arange(-(k % 2) * width * .5, L + width, width) + r.uniform(-.018, .018); a, b = np.clip(e[:-1], 0, L), np.clip(e[1:], 0, L); on = b - a > .05; a, b = a[on], b[on]
        if cover is not None: q = cover((a + b) / 2, np.full(len(a), max(u0, 0.0))) < .30; a, b = a[q], b[q]
        m = len(a); S.append(np.stack([a + .005, b - .005, np.full(m, max(u0, 0.0)), u1 + r.uniform(-.022, .012, m), r.uniform(.020, .038, m), r.uniform(-.006, .006, m)], 1))
    S = np.concatenate(S); K = len(S)
    if K:
        a, b, u0, u1, d, t = S.T; z = 0 * a + .004; top = np.stack([sl(a, u0, z), sl(b, u0, z), sl(b, u1, d + t), sl(a, u1, d - t)], 1); low = np.stack([sl(a, u1, d - t), sl(b, u1, d + t), sl(b, u1, 0 * a - .004), sl(a, u1, 0 * a - .004)], 1); k = r.random(K)[:, None]; c = np.where(k < .62, base, np.where(k < .80, base * [1.10, .98, 1.02], base * [.90, 1.02, .94])) * r.uniform(.78, 1.14, (K, 1)); nn = unit(sl.n + .10 * sl.dn); uv = np.stack([np.stack([a, u0], 1), np.stack([b, u0], 1), np.stack([b, u1], 1), np.stack([a, u1], 1)], 1) + np.round(r.random((K, 1, 2)) * 200) / 54
        quads(M, "slate", top, np.repeat(nn[None], 4 * K, 0), uv, c, 0.0, g, shadow=False); quads(M, "slate", low, np.repeat(sl.dn[None], 4 * K, 0), uv * [1, .1], c * .72, 0.0, g, shadow=False) if not far else None
    P = np.array([sl(0, 0, -.02), sl(L, 0, -.02), sl(L, U, -.02), sl(0, U, -.02)]); M.add("slate", P, np.repeat(sl.n[None], 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], base * .35, 0.0, g, shadow=False)


def roof(M, ridge0, ridge1, half, drop, seed=0, g="world", thick=.24, lo=.45, hi=.95, board=BIRCHW, sides=(True, True), ice=True, over=.5):
    """A saddle roof between two ridge points; half = width of one side on the ground, drop = how far the eave lies below the ridge.
    Side 0 falls to the left hand (seen along the ridge), side 1 to the right. Returns the two slopes and the length of a side."""
    a, b = np.asarray(ridge0, float), np.asarray(ridge1, float); al = unit(b - a); L = np.linalg.norm(b - a); lf = np.cross(UP, al); U = float(np.hypot(half, drop)); out = []; near_ = g == "world"
    for k, sg in enumerate((1, -1)):
        sl = Slope(a, al, lf * sg * half - UP * drop); out.append(sl)
        if not sides[k]:                                                         # the slope no camera sees: only what looks over the edge of the gable
            M.beam("board", sl(-.03, -.10, .03), sl(-.03, U + .10, .03), .055, .20, tone(board, .05), up=sl.n, step=1.4, g=g); M.pillow(sl(-.07, 0), sl(.55, 0), sl(-.07, U + .10), thick * .85, seed + k, nu=4, nv=12 if near_ else 6, g=g, lump=.30, round_=thick * .8); continue
        cv = load(L, U, seed + 3 * k, lo, hi); slates(M, sl, L, U, cv, g=g, seed=seed + k)
        n = max(8, int(L / (.20 if near_ else .5))); m = max(8, int(U / (.20 if near_ else .5))); M.pillow(sl(-.07, 0), sl(L + .07, 0), sl(-.07, U + .10), thick, seed + k, cv, nu=n, nv=m, g=g, lump=.30, round_=thick * .85, open_=(1, 0, 0, 0))
        w = fbm(np.stack([np.linspace(0, L, 9) * .9 + seed, np.zeros(9), np.zeros(9)], -1), 2, 63)
        for i in range(8):                                                       # what is left at the eaves
            if w[i] > .50: s0, s1 = L * i / 8 + .04, L * (i + 1) / 8 + .10; q = U * .115; M.pillow(sl(s0, U - q), sl(s1, U - q), sl(s0, U + .07), .11, seed + i, nu=5 if near_ else 2, nv=4 if near_ else 2, g=g, lump=.3)
        if near_:
            S_, U_ = np.linspace(-.02, L + .02, 4), np.linspace(0, U + .04, 5); quads(M, "wood", np.array([[sl(p, u, -.055), sl(p, v, -.055), sl(q, v, -.055), sl(q, u, -.055)] for p, q in zip(S_[:-1], S_[1:]) for u, v in zip(U_[:-1], U_[1:])]), np.repeat(-np.asarray(sl.n, float)[None], 48, 0), np.array([[(u, p), (v, p), (v, q), (u, q)] for p, q in zip(S_[:-1], S_[1:]) for u, v in zip(U_[:-1], U_[1:])]), TIMBER * .95, 0.0, g, shadow=False)      # boards below the slates, seen under the overhang
            M.beam("wood", sl(0, U - .03, -.07), sl(L, U - .03, -.07), .05, .10, TIMBER, up=sl.n, g=g)
            for i in range(int(L / .55) + 1): s = .06 + i * .55; M.beam("wood", sl(s, U * .70, -.10), sl(s, U + .02, -.10), .09, .11, tone(TIMBER, .1), up=sl.n, step=9, g=g) if s < L else None
        else: M.bar("wood", np.array([sl(0, U, -.05), sl(L, U, -.05)]), .05, .14, TIMBER * .8, up=sl.n, g=g)
        if ice: M.spikes(sl(.1, U + .02, -.04), sl(L - .1, U + .02, -.04), int(L * (9 if near_ else 4)), .07, .52 if near_ else .6, .024 if near_ else .04, seed + k, seg=4 if near_ else 3)
        for e, o_ in ((0.0, -.03), (L, .03)): M.beam("board", sl(e + o_, -.10, .03), sl(e + o_, U + .10, .03), .055, .20, tone(board, .05), up=sl.n, step=1.4, g=g)
        w_ = np.linspace(0, 1, 6); [M.pillow(sl(e - .05, .02, .13), sl(e + .05, .02, .13), sl(e - .05, U + .06, .13), .07, seed + 8, nu=2, nv=9, g=g, lump=.4, cover=lambda s, u, q=e: .5 - (fbm(np.stack([u * 1.3 + q, 0 * u, 0 * u], -1), 2, 64) < .36)) for e in (0.0, L)] if near_ else None
    q = fbm(np.stack([np.linspace(0, L, 14) * 1.1 + seed, np.zeros(14), np.zeros(14)], -1), 2, 65) - .5; M.tube("snow", a + al * np.linspace(-.10, L + .10, 14)[:, None] + UP * (thick * .30 + q * .06)[:, None], (thick * 1.02 + q * .10) * np.sin(np.linspace(.35, np.pi - .35, 14)) ** .35, SNOW, 10 if near_ else 6, g=g)
    return out, L, U


def roof_body(M, ridge0, ridge1, half, drop, g="shade"):
    a, b = np.asarray(ridge0, float), np.asarray(ridge1, float); lf = np.cross(UP, unit(b - a)) * half; V = np.array([a, a + lf - UP * drop, a - lf - UP * drop, b, b + lf - UP * drop, b - lf - UP * drop]) + UP * .06; M.cast(V, [[0, 1, 2], [3, 5, 4], [0, 3, 4], [0, 4, 1], [0, 2, 5], [0, 5, 3], [1, 4, 5], [1, 5, 2]], g)


# --- timber -----------------------------------------------------------------------------------------------------------------------------------
def logs(M, fr, s0, s1, y0, y1, dia=.235, holes=(), base=TAR, half=0, ends=.20, g="world", seed=0):
    """A wall of round logs, notched at the corners, heads left long."""
    r = np.random.default_rng(seed + 31); n = int(round((y1 - y0) / dia)); d = (y1 - y0) / n
    for k in range(n + half):
        y = y0 + (k + .5 - .5 * half) * d; e = ends * r.uniform(.8, 1.2, 2)
        for a, b in spans(s0 - e[0], s1 + e[1], holes, y - d / 2 + .02, y + d / 2 - .02):
            if b - a < .1: continue
            m = max(2, int((b - a) / .9)) + 1; t = np.linspace(a, b, m); P = fr(t, y + r.normal(0, .006, m), -dia * .30 + r.normal(0, .006, m)); M.bar("log", P, d * 1.02, dia * 1.0, tone(base, .16, .03), up=fr.out, bevel=dia * .24, g=g)


def boards(M, fr, s0, s1, y0, y1, w=.20, holes=(), base=BIRCHW, kind="board", g="world", seed=0, top=None, d=0.0, spread=.13):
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


def pane(M, fr, s, y, w=.42, h=.56, g="world", glow=.8, frame=BIRCHW, d=.0, shutters=None, snow=True, kind="board", fires=None, cross=True):
    """A window of small leaded panes, warm behind; a sill that carries snow."""
    near_ = g == "world"; M.plate("lattice", fr, np.array([(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]) + [s, y], .0, CREAM, d + .012, g=g, shadow=False, exact=True, mask=glow)
    for a, b, c, e in ((-w / 2 - .035, h / 2, .07, h + .14), (w / 2 + .035, h / 2, .07, h + .14), (0, h + .035, w + .10, .08), (0, -.03, w + .22, .075)) + (((0, h / 2, .035, h), (0, h * .58, w, .035)) if cross else ()): M.box(kind, fr(s + a, y + b, d + (.035 if c > .04 and e > .04 else .020)), (c, e, .075 if e != .075 else .15), tone(frame, .05), fr.m, bevel=.010, g=g, shadow=False)
    if shutters is not None: [M.box("paint", fr(s + q * (w * .75 + .07), y + h / 2, d + .025), (w * .46, h + .08, .035), tone(shutters, .06), fr.m, bevel=.008, g=g, shadow=False) for q in (-1, 1)]
    if snow: p = fr(np.array(s), np.array(y + .008), np.array(d + .065)); q = fr.m; M.pillow(p - q[:, 0] * (w / 2 + .10) - q[:, 2] * .05, p + q[:, 0] * (w / 2 + .10) - q[:, 2] * .05, p - q[:, 0] * (w / 2 + .10) + q[:, 2] * .085, .055, int(abs(s * 7 + y * 3)), nu=5 if near_ else 2, nv=2, g=g, lump=.2)
    if fires is not None and glow > .3: fires.append((fr(np.array(s), np.array(y + h * .4), np.array(d + .34)), .34 * glow, 2.7, .12))


def door(M, fr, s, w=.9, h=1.75, tint=BLUE, g="world", d=.0, arch=True, frame=BIRCHW, y0=0.0):
    """Planks, iron straps, a frame; round above when arch."""
    a = np.linspace(0, np.pi, 9); L = np.concatenate([[(w / 2, 0)], np.stack([np.cos(a) * w / 2, h - w * .32 + np.sin(a) * w * .32], 1), [(-w / 2, 0)]]) if arch else np.array([(w / 2, 0), (w / 2, h), (-w / 2, h), (-w / 2, 0.0)]); L = L + [s, y0]; M.plate("paint", fr, L, .03, tone(tint, .05), d - .01, g=g, shadow=False); m = int(w / .15)
    for k in range(1, m): x = s - w / 2 + k * w / m; M.box("wood", fr(x, y0 + (h - .14) / 2, d + .021), (.012, h - .18, .008), np.asarray(tint) * .35, fr.m, bevel=0, g=g, shadow=False)
    for y in (.32, h * .66): M.box("iron", fr(s - .05, y0 + y, d + .032), (w * .84, .065, .022), IRON, fr.m, bevel=.006, g=g, shadow=False); [M.box("iron", fr(s - w * .40 + q * w * .175, y0 + y, d + .046), (.028, .028, .014), IRON * 1.3, fr.m, bevel=.004, g=g, shadow=False) for q in range(5)]
    M.lathe("gold", fr(np.array(s + w * .32), np.array(y0 + h * .48), np.array(d + .04)), [(0, .035), (.02, .04), (.05, .018)], GOLD, 8, rot=fr.m @ rx(90), g=g)
    if frame is not None: [M.box("board", fr(s + q * (w / 2 + .05), y0 + (h - .12) / 2, d + .03), (.11, h - .10, .11), tone(frame, .04), fr.m, bevel=.014, g=g, shadow=False) for q in (-1, 1)]; M.box("board", fr(s, y0 + h + .03, d + .04), (w + .30, .13, .13), tone(frame, .04), fr.m, bevel=.016, g=g, shadow=False)


def rail(M, a, b, h=.62, n=None, base=BIRCHW, g="world", posts=True, snow=True, fancy=True, seed=0):
    """A balustrade of turned bars between two points on the floor."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = n or max(2, int(L / .17)); M.beam("wood", a + UP * h, b + UP * h, .075, .07, tone(TIMBER, .06), g=g); M.beam("wood", a + UP * .09, b + UP * .09, .05, .05, tone(TIMBER, .06), g=g)
    for k in range(n): p = a + (b - a) * (k + .5) / n; M.lathe("board", p + UP * .10, np.array([(0, .022), (.10, .030), (.24, .020), (.36, .032), (.50, .020)]) * [h / .62, 1], tone(base, .07), 5, g=g) if fancy else M.beam("wood", p + UP * .1, p + UP * (h - .02), .035, .035, tone(base, .1), step=9, g=g)
    if snow: q = unit(np.cross(UP, b - a)) * .045; M.pillow(a + UP * (h + .034) - q, b + UP * (h + .034) - q, a + UP * (h + .034) + q, .075, seed + int(L * 9), nu=max(6, int(L / .16)), nv=2, g=g, lump=.5)


def footing(M, x, z, y0, y1, g="world", r=.15, seed=0):
    """One leg of a raised store: a boulder, a post that narrows upwards, and a wide flat stone no mouse can climb round."""
    q = np.random.default_rng(seed); M.rock((x, y0 + .08, z), (.58, .34, .56), tone(GRANITE, .08), sub=2, top=y0 + .20, g=g, cuts=5); M.lathe("log", (x, y0 + .17, z), [(0, r), ((y1 - y0 - .30) * .6, r * .82), (y1 - y0 - .30, r * .70)], tone(TAR, .1), 9, g=g, phase=q.uniform(0, 1)); M.lathe("trim", (x, y1 - .135, z), [(0, .30), (.03, .37), (.09, .37), (.115, .31)], tone(PALE, .06), 11, g=g, phase=q.uniform(0, 1), wob=.05)


# --- ice -----------------------------------------------------------------------------------------------------------------------------------------
def icefall(M, fr, s0, s1, y1, y0, seed=0, deep=.16, g="rime", foot_=.34, n=None):
    """Water that froze while it fell: ribs, curtains, a swollen foot."""
    w = s1 - s0; h = y1 - y0; nu, nv = n or max(8, int(w / .055)), max(6, int(h / .10)); S, V = np.meshgrid(np.linspace(s0, s1, nu + 1), np.linspace(0, 1, nv + 1)); q = lambda a, b, k: fbm(np.stack([a, b, 0 * a + seed + k], -1), 2, 71); rib = np.abs(np.sin((S * 7.5 + 2.2 * q(S * .9, V * 1.2, 0) + .5 * V) * 1.0)) ** .7; D = .03 + deep * (.35 + .65 * rib) * (.55 + .8 * q(S * 1.6, V * .9, 1)) * np.minimum(1, V * 5 + .35) + foot_ * np.clip(V - .72, 0, 1) ** 1.6 * 5.5 * (.6 + .8 * q(S * 1.3, V * 0, 2)); e = np.clip(np.minimum(S - s0, s1 - S) / .12, 0, 1); D = D * (.25 + .75 * e ** .6); Y = y1 - h * V; P = fr(S, Y, D); P[0] = fr(S[0], np.full(nu + 1, y1 + .02), -.10 * np.ones(nu + 1)); c = nu + 1; k = np.arange(nv * c).reshape(nv, c)[:, :-1].ravel(); N = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); N = np.where((N @ (fr.out + UP * .3))[..., None] < 0, -N, N)
    M.add(0, P.reshape(-1, 3), N.reshape(-1, 3), np.stack([S - s0, V * h], -1).reshape(-1, 2), np.concatenate([np.stack([k, k + 1, k + c + 1], 1), np.stack([k, k + c + 1, k + c], 1)]), ICE * (.86 + .20 * rib.reshape(-1)[:, None]), 0.0, g); [M.heap(fr(np.array(s0 + w * (q_ + .5) / 7), np.array(y0 - .07), np.array(deep + foot_ * (.45 + .3 * (q_ % 2)))), .26 + .22 * float(q(np.array(q_ * 1.7), np.array(.3), 5)), .13 + .05 * (q_ % 3), seed * 7 + q_, squash=.75, yaw=q_ * 25, n=5, seg=12) for q_ in range(7) if g == "rime" and foot_ > .2]; M.spikes(fr(np.array(s0 + .05), np.array(y1 - .02), np.array(.12)), fr(np.array(s1 - .05), np.array(y1 - .02), np.array(.12)), int(w * 11), .12, h * .62, .030, seed, g)


def frozen(M, x, z, y, tint=ICE, g="rime", kind=1, uv=1.0):
    """A sheet of ice over a grid of spots; y(X, Z) its height."""
    X, Z = np.meshgrid(x, z); Y = y(X, Z); P = np.stack([X, Y, Z], -1); N = unit(np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1))); c = len(x); k = np.arange((len(z) - 1) * c).reshape(-1, c)[:, :-1].ravel(); M.add(kind, P.reshape(-1, 3), N.reshape(-1, 3), np.stack([X, Z], -1).reshape(-1, 2) * uv, np.concatenate([np.stack([k, k + 1, k + c + 1], 1), np.stack([k, k + c + 1, k + c], 1)]), tint, 0.0, g, exact=True)


# --- stairs, decks -----------------------------------------------------------------------------------------------------------------------------
def stairs(M, x0, x1, z0, z1, lo, hi, n=5, base=PALE, g="flat", seed=0):
    """A granite flight that climbs towards z0; snow is left on both ends of every tread."""
    d = (z1 - z0) / n; hs = (hi - lo) / n; r = np.random.default_rng(seed + 5)
    for i in range(n):
        y = lo + hs * (i + 1); zc = z1 - d * (i + .5); e = np.linspace(x0, x1, int(round((x1 - x0) / 1.0)) + 1); e[1:-1] += r.uniform(-.12, .12, len(e) - 2); [M.box("trim", ((a + b) / 2, y - .05, zc - .02), (b - a - .008, .10, d + .06), tone(base, .06, .012), bevel=.018, jit=.003, g=g, drop="B", chip=.2) for a, b in zip(e[:-1], e[1:])]; f = south(x0, 0, z1 - d * i - .018); S, Y = np.array([[0, x1 - x0, x1 - x0, 0]]), np.array([[y - hs, y - hs, y - .09, y - .09]]); quads(M, "stone", f(S, Y, 0.0), np.repeat(f.out[None], 4, 0), np.stack([S, Y], -1), GRANITE * .72, 0.0, "flat", shadow=False)
        for sd in (0, 1): w = r.uniform(.22, .62); a = x0 + .01 if sd == 0 else x1 - .01 - w; M.pillow((a, y, zc - d / 2 - .02), (a + w, y, zc - d / 2 - .02), (a, y, zc + d / 2 + .02), r.uniform(.05, .10), seed + i * 2 + sd, nu=6, nv=3, g="world", lump=.4)
    P = np.array([[x0, lo - .11, z1 + .02], [x1, lo - .11, z1 + .02], [x1, hi - .11, z0 + .02], [x0, hi - .11, z0 + .02]]); M.add("stone", P, np.repeat(unit(np.array([[0, 1.0, 1.0]])), 4, 0), np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]], MORTAR * .6, 0.0, "flat", shadow=False)


def deck(M, x0, x1, z0, z1, y, along="x", w=.19, base=DECK, g="world", seed=0, thick=.06, gap=.012):
    """Planks side by side; along = the way they run."""
    r = np.random.default_rng(seed + 13); a, b = (z0, z1) if along == "x" else (x0, x1); n = int(round((b - a) / w)); e = np.linspace(a, b, n + 1)
    for p, q in zip(e[:-1], e[1:]): j = r.uniform(-.03, .03, 2); c = tone(base, .15, .02); M.box("wood", ((x0 + x1) / 2 + j[0], y - thick / 2 + r.uniform(-.006, .004), (p + q) / 2) if along == "x" else ((p + q) / 2, y - thick / 2 + r.uniform(-.006, .004), (z0 + z1) / 2 + j[0]), (x1 - x0, thick, q - p - gap) if along == "x" else (q - p - gap, thick, z1 - z0), c, bevel=.008, g=g, shadow=False)
    M.solid(x0, y - thick, z0, x1, y - .005, z1)
