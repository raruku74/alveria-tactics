"""What the masons of Zaharia know: walls of real blocks with pale corner stones, pointed arches, glazed tiles, domes, towers, stairs."""
import numpy as np
from kit import *

STONE, ROSE, HONEY, TRIM, CREAM = rgb("#dab585"), rgb("#cf9d74"), rgb("#e4c696"), rgb("#efe0c2"), rgb("#f4ead4")
MORTAR, MUD, PLASTER, PAVE = rgb("#b8935f"), rgb("#cda06c"), rgb("#efe2ca"), rgb("#d9be92")
GOLD, BRASS, DARKBRASS, IRON = rgb("#e6b24c"), rgb("#c48f3f"), rgb("#7a5a2c"), rgb("#4a4038")
CEDAR, OLDWOOD, TEAL, INDIGO, MADDER, WHITE = rgb("#7a5236"), rgb("#a07d58"), rgb("#2a9ba6"), rgb("#28408c"), rgb("#b23c30"), rgb("#ffffff")
MEDAL, FIELD, BANDS, DOME, LATTICE = 0, 1, 2, 3, 4                                  # sheets of tiles.py
VINE, CHAIN, CHEVRON, FILLET, BRICK = (0.0, .50), (.50, .75), (.75, .875), (.875, 1.0), (1.0, 2.0)      # strips of the sheet BANDS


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
    k = r.random(n)[:, None]; hue = np.where(k < .52, STONE, np.where(k < .74, HONEY, np.where(k < .92, ROSE, TRIM * .97))) / STONE; return np.clip(np.asarray(base) * (1 + (hue - 1) * .70) * r.uniform(1 - spread * .75, 1 + spread * .6, (n, 1)), .02, 1)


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


def ring(M, fr, A, width=.26, d0=-.02, d1=.05, step=.30, base=TRIM, g="world", kind="trim", foot=True, seed=1, alt=None, bevel=.012, grow=0.0):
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


def spandrel(M, fr, A, s0, s1, y0, y1, d, kind, tint, g, uv0=(0, 0), exact=False, n=9, grow=0.0, seg=1):
    """The wall that is left between an arch and the square round it."""
    L = A.line(n, grow); mid = len(L) // 2
    for half, edge in ((L[:mid + 1], s0), (L[mid:][::-1], s1)):
        half = half[half[:, 1] >= y0 - 1e-6] if half[0, 1] < y0 else half; ys = np.unique(np.concatenate([half[:, 1], [y0, half[-1, 1]]])); ys = ys[(ys >= y0) & (ys <= y1)]; x = np.interp(ys, half[:, 1], half[:, 0]); k = np.linspace(0, 1, seg + 1)[None]; S = edge + (x[:, None] - edge) * k; Y = np.repeat(ys[:, None], seg + 1, 1); face(M, fr, S, Y, d, kind, tint, g, uv0, exact)
    if y1 > L[mid, 1]: S, Y = np.meshgrid(np.linspace(s0, s1, 2 * seg + 1), [L[mid, 1], y1]); face(M, fr, S, Y, d, kind, tint, g, uv0, exact)


def face(M, fr, S, Y, d, kind, tint, g, uv0=(0, 0), exact=False, turn=False, mask=0.0, vflip=None):
    """A grid of points on a wall as one sheet. In tile sheets v runs downwards from uv0 at the top of the grid."""
    P = fr(S, Y, d); u, v = S - S.min() + uv0[0], Y.max() - Y + uv0[1]
    if turn: u, v = Y - Y.min() + uv0[0], S - S.min() + uv0[1]
    n = nrm(fr, S); r, c = S.shape; i = np.arange(r - 1)[:, None] * c; j = np.arange(c - 1)[None]; a = i + j; f = np.concatenate([np.stack([a, a + 1, a + c + 1], -1).reshape(-1, 3), np.stack([a, a + c + 1, a + c], -1).reshape(-1, 3)]); M.add(kind, P.reshape(-1, 3), n.reshape(-1, 3), np.stack([u, v], -1).reshape(-1, 2), f, tint, mask, g, exact=exact, shadow=False)


def tiles(M, layer, fr, s0, s1, y0, y1, d=.012, uv0=(0, 0), turn=False, g="glaze", tint=WHITE, cell=.7):
    ns, ny = max(1, int(np.ceil((s1 - s0) / (.22 if isinstance(fr, Drum) else cell)))) + 1, max(1, int(np.ceil((y1 - y0) / cell))) + 1; S, Y = np.meshgrid(np.linspace(s0, s1, ns), np.linspace(y0, y1, ny)); face(M, fr, S, Y, d, layer, tint, g, uv0, True, turn)


def strip(M, which, fr, s0, s1, y0, y1=None, d=.014, turn=False, u0=0.0, g="glaze"):
    """One strip of the sheet BANDS along a wall; turn = it climbs."""
    a, b = which; h = b - a
    if turn: tiles(M, BANDS, fr, s0, s0 + h, y0, y1, d, (u0, a), True, g)
    else: tiles(M, BANDS, fr, s0, s1, y0, y0 + h, d, (u0, a), False, g)


def ledge(M, fr, s0, s1, y, out=.10, h=.12, base=TRIM, step=.85, g="world", kind="trim", d=0.0, bevel=.02, seed=0, back=.10, chip=.12, shadow=True):
    """A string course or cap of single stones."""
    r = np.random.default_rng(int(abs(s0 * 37 + y * 91)) + seed); n = max(1, int(round((s1 - s0) / step))); e = np.linspace(s0, s1, n + 1); e[1:-1] += r.uniform(-.10, .10, n - 1) * step
    for a, b in zip(e[:-1], e[1:]):
        f = fr if not isinstance(fr, Drum) else tangent(fr, (a + b) / 2); s = (a + b) / 2 if not isinstance(fr, Drum) else 0.0; dr = -fr.taper * y if isinstance(fr, Drum) else 0.0
        M.box(kind, f(s, y + h / 2, d + dr + (out - back) / 2), (b - a - .010, h, out + back), tone(base, .055, .012), f.m, bevel=bevel, jit=.003, g=g, chip=chip, shadow=shadow)


MERLON = np.array([(-.5, 0), (.5, 0), (.5, .34), (.33, .34), (.33, .60), (.16, .60), (.16, .84), (0, 1.0), (-.16, .84), (-.16, .60), (-.33, .60), (-.33, .34), (-.5, .34)])


def merlons(M, fr, s0, s1, y, w=.46, h=.60, gap=.16, thick=.22, d=-.16, base=HONEY, g="world", inlay=False):
    """Stepped battlements."""
    n = max(1, int(round((s1 - s0 + gap) / (w + gap)))); p = (s1 - s0) / n
    for k in range(n):
        s = s0 + (k + .5) * p; f = fr if not isinstance(fr, Drum) else tangent(fr, s); s = s if not isinstance(fr, Drum) else 0.0; M.plate("trim", f, MERLON * [w, h] + [s, y], thick, tone(base, .07), d - thick, g=g, bevel=.018, back=True)
        if inlay: M.plate(FIELD, f, np.array([(-.085, .20), (.085, .20), (.085, .37), (-.085, .37)]) * [1, h / .6] + [s, y], .006, WHITE, d, g="glaze", exact=True, shadow=False)


def quoin(M, x, z, sx, sz, y0, y1, base=TRIM, h=.30, long=.46, short=.24, out=.028, g="world"):
    """Pale stones that lie across each other round an outer corner."""
    n = max(1, int(round((y1 - y0) / h))); h = (y1 - y0) / n
    for k in range(n): a, b = (long, short) if k % 2 else (short, long); a *= R.uniform(.92, 1.08); b *= R.uniform(.92, 1.08); M.box("trim", (x + sx * (out - a / 2), y0 + (k + .5) * h, z + sz * (out - b / 2)), (a, h - .012, b), tone(base, .07, .014), bevel=.018, jit=.004, g=g, chip=.16, shadow=False)


# --- turned things ------------------------------------------------------------------------------------------------------------------------
def lathe_tiles(M, layer, c, prof, seg=40, repeat=None, g="glaze", tint=WHITE, a0=0.0, a1=2 * np.pi, v0=0.0, rib=0, deep=.0):
    """A turned body covered with tiles: prof = (height, radius) from below; repeat = metres of pattern round it; rib = number of ribs."""
    prof = np.asarray(prof, float); a = np.linspace(a0, a1, seg + 1); y, r = prof[:, :1], prof[:, 1:]; k = 1 + (deep * (np.abs(np.cos(a * rib / 2)) ** .7 - 1) if rib else 0 * a)[None]; P = np.stack([r * k * np.sin(a), np.repeat(y, seg + 1, 1), r * k * np.cos(a)], -1) + np.asarray(c, float); run = np.concatenate([[0], np.cumsum(np.hypot(np.diff(prof[:, 0]), np.diff(prof[:, 1])))]); L = repeat or np.round(2 * np.pi * prof[:, 1].max() / 2) * 2
    UV = np.stack(np.broadcast_arrays((a - a0)[None] / (2 * np.pi) * L, v0 + run[-1] - run[:, None]), -1); n = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); n = n * np.sign((n * (P - np.asarray(c) - UP * y.mean())).sum(-1).mean()); m = seg + 1
    # the pattern repeats every 2 m, the atlas column is 60 m wide: long rounds are fine
    i = np.arange(len(prof) - 1)[:, None] * m; j = np.arange(seg)[None]; f = np.concatenate([np.stack([i + j, i + j + 1, i + j + 1 + m], -1).reshape(-1, 3), np.stack([i + j, i + j + 1 + m, i + j + m], -1).reshape(-1, 3)]); M.add(layer, P.reshape(-1, 3), n.reshape(-1, 3), UV.reshape(-1, 2), f, tint, 0.0, g, exact=True)


def onion(r, h, neck=.93, n=15, belly=1.06):
    """Profile of a pointed dome: slightly wider than its foot, drawn out to a point."""
    t = np.linspace(0, 1, n); x = np.interp(t, [0, .10, .22, .38, .55, .72, .86, .95, 1], [neck, 1.02, belly, 1.02, .84, .56, .28, .10, .015]); from small import curve; x = curve([0, .10, .22, .38, .55, .72, .86, .95, 1], [neck, 1.02, belly, 1.02, .84, .56, .29, .11, .015])(t); return np.stack([t * h, x * r], 1)


def finial(M, c, h=.8, g="world"):
    """Golden drops on a rod: the water that this country counts."""
    p = np.array([(0, .10), (.05, .11), (.10, .05), (.16, .035), (.20, .085), (.27, .12), (.34, .085), (.38, .03), (.46, .028), (.50, .06), (.56, .078), (.63, .066), (.74, .036), (.88, .014), (1.0, .002)]); M.lathe("gold", c, p * h * [1, 1.15], GOLD, 10, g=g)


def dome(M, c, r, h, layer=DOME, ribs=0, g="glaze", gm="world", seg=48, gold=True, n=15, finial_h=None, deep=.05):
    lathe_tiles(M, layer, c, onion(r, h, n=n), seg, g=g, rib=ribs, deep=deep if ribs else 0)
    if ribs and gold:
        P = onion(r * 1.004, h, n=n)
        for k in range(ribs): a = (k + .5) * 2 * np.pi / ribs * 1.0 + (np.pi / ribs if False else 0); M.tube("gold", np.stack([P[:-1, 1] * (1 - deep) * np.sin(a) * 1.01, P[:-1, 0], P[:-1, 1] * (1 - deep) * np.cos(a) * 1.01], 1) + np.asarray(c, float), np.linspace(.024, .008, n - 1) * min(r, 1.6), GOLD, 4, g=gm)
    finial(M, np.asarray(c, float) + UP * (h - .04 * h), finial_h or .32 * r + .35, gm)


def column(M, c, h, r=.12, base=TRIM, g="world", seg=14, cap=True):
    c = np.asarray(c, float); M.lathe("trim", c, [(0, r * 1.7), (.06, r * 1.7), (.10, r * 1.35), (.15, r * 1.42), (.19, r * 1.08)], base, seg, g=g); M.lathe("trim", c + UP * .19, [(0, r), (h - .55, r * .86)], base * .98, seg, g=g, cap=(False, False)); M.lathe("trim", c + UP * (h - .36), [(0, r * .86), (.03, r * 1.1), (.06, r * .95), (.20, r * 1.55), (.24, r * 1.7)], base * 1.02, seg, g=g)
    if cap: M.box("trim", c + UP * (h - .06), (r * 4.0, .12, r * 4.0), base * 1.02, bevel=.015, g=g)


def window(M, fr, s, y, w=.40, h=.85, g="world", lattice=True, frame=TRIM, d=.0, glow=0.0, deep=.10):
    """A pointed window: pale frame, turned lattice, a sill."""
    A = Arch(s, w / 2, y + h - w * .80, y + h, y); L = A.line(6); f = fr if not isinstance(fr, Drum) else tangent(fr, s); L = L - [s, 0] if isinstance(fr, Drum) else L; q = s if not isinstance(fr, Drum) else 0.0
    if isinstance(fr, Drum): A = Arch(0.0, w / 2, y + h - w * .80, y + h, y); d = d - fr.taper * y
    M.plate("lattice" if lattice else "wood", f, L, .004, CEDAR * 1.15 if lattice else CEDAR, d + .006, g=g, shadow=False, exact=True, mask=glow)
    ring(M, f, A, .075, d - .01, d + .045, .20, frame, g=g, bevel=.010); M.box("trim", f(q, y - .035, d + .05), (w + .24, .07, .14), frame, f.m, bevel=.012, g=g, shadow=False)


def niche(M, fr, A, deep=.16, d=0.0, layer=FIELD, g="world", gt="glaze", ringw=.15, base=TRIM):
    """A shallow blind arch lined with tiles."""
    soffit(M, fr, A, d + .02, d - deep, STONE * .92, g); L = A.line(9); y = np.linspace(A.y0, A.apex, 9); hw = np.maximum(A.half(y), .004); S = A.c + np.linspace(-1, 1, 5)[None] * hw[:, None]; Y = np.repeat(y[:, None], 5, 1); face(M, fr, S, Y, d - deep, layer, WHITE, gt, (0, 0), True); ring(M, fr, A, ringw, d - .02, d + .045, .26, base, g=g)


def stairs(M, x0, x1, z0, z1, lo, hi, n=5, base=TRIM, riser=True, along="z", g="flat", side=-1):
    """A flight that climbs towards z0 (or x1 when along = "x"): pale treads over risers of glazed tiles."""
    k = np.arange(n); hs = (hi - lo) / n
    for i in k:
        y = lo + hs * (i + 1)
        if along == "z": d = (z1 - z0) / n; zc = z1 - d * (i + .5); e = np.linspace(x0, x1, int(round((x1 - x0) / 1.0)) + 1); [M.box("trim", ((a + b) / 2, y - .045, zc - .02), (b - a - .008, .09, d + .05), tone(base, .05, .012), bevel=.016, jit=.003, g=g, drop="B", chip=.18) for a, b in zip(e[:-1], e[1:])]; fr = south(x0, 0, z1 - d * i - .018)
        else: d = (x1 - x0) / n; xc = x0 + d * (i + .5); e = np.linspace(z0, z1, int(round((z1 - z0) / 1.0)) + 1); [M.box("trim", (xc + .02, y - .045, (a + b) / 2), (d + .05, .09, b - a - .008), tone(base, .05, .012), bevel=.016, jit=.003, g=g, drop="R", chip=.18) for a, b in zip(e[:-1], e[1:])]; fr = west(x0 + d * i + .018, 0, z0)
        L = (x1 - x0) if along == "z" else (z1 - z0)
        if riser: tiles(M, BANDS, fr, 0, L, y - hs, y - .085, 0.0, (0, .875 - (hs - .085)), g="floor")
        else: S, Y = np.meshgrid(np.linspace(0, L, int(L) + 1), [y - hs, y - .085]); face(M, fr, S, Y, 0.0, "stone", STONE * .85, "flat")


def paving(M, x0, x1, z0, z1, y, base=PAVE, skip=None, g="flat", spread=.075):
    for z in range(z0, z1):
        for x in range(x0, x1):
            if skip is None or not skip(x, z): M.flags(x, z, y, base, g=g, spread=spread, hue=.016, gap=.007, edge=.011)
