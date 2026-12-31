"""The buildings and machines of the mountain federation: cliffs, the bridge over the gorge, the engineers' fort with its tower, barracks dug half into
the terrace, a timber-framed hut, the rope bridge, and two machines that are part of the walls: the gate that holds back the rocks and the lift
with its tread wheel. Every function builds round its own origin or takes the place it stands at."""
import numpy as np
from goods import *


# --- rock -------------------------------------------------------------------------------------------------------------------------------------------
def crag(M, P, top, foot, seed=0, lean=.12, out=.42, cell=(1.05, 1.25), ds=.24, g="world", cap=.55, tint=None, tops=None, smooth=.35, shadow=True, damp=None, bench=1.7, lip=True, turf=None):
    """岩壁: a face of split granite along a line of points (x, z); the rock looks to the right hand of the way the line runs. top, foot: metres, or a function of the
    metres run. The frost has cut it into blocks: each has its own depth and tilt; ledges run through it, the lower ones stand further out."""
    r = np.random.default_rng(seed + 500); P = np.asarray(P, float); run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); L = run[-1]; n = max(3, int(L / ds)); s = np.linspace(0, L, n + 1); s = _jumps(top, s); n = len(s) - 1; at = lambda q: np.stack([np.interp(q, run, P[:, 0]), np.interp(q, run, P[:, 1])], -1)
    t = unit(np.array([at(s + smooth) - at(s - smooth)])[0]); nn = np.stack([-t[:, 1], t[:, 0]], 1); Y1 = np.broadcast_to(top(s) if callable(top) else float(top), s.shape); Y0 = np.broadcast_to(foot(s) if callable(foot) else float(foot), s.shape); m = max(2, int((Y1 - Y0).max() / ds)); v = np.linspace(0, 1, m + 1)[:, None]; Y = Y1[None] + (Y0 - Y1)[None] * v; S = np.repeat(s[None], m + 1, 0)
    wob = fbm(np.stack([S * .7, Y * .7, 0 * S + seed], -1), 2, 7) - .5; wo2 = fbm(np.stack([S * .6 + 9, Y * .6, 0 * S + seed], -1), 2, 8) - .5; lay = np.floor(Y / cell[1] / 1.9 + wo2 * .5) * .37; u, w = S / cell[0] + wob * .30 + lay, Y / cell[1] + wo2 * .34; iu, iw = np.floor(u).astype(int), np.floor(w).astype(int); J = r.random((8, 1009)); best = np.full(S.shape, 9.0); snd = best.copy(); who = np.zeros(S.shape, int); cu = np.zeros(S.shape); cw = cu.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1): k = ((iu + a) * 92837 + (iw + b) * 68921 + seed * 131) % 1009; pu, pw = iu + a + .12 + .76 * J[0][k], iw + b + .12 + .76 * J[1][k]; d = np.maximum(np.abs(u - pu) * 1.10, np.abs(w - pw)) * .88 + np.hypot(u - pu, w - pw) * .12; c_ = d < best; snd = np.where(c_, best, np.minimum(snd, d)); who = np.where(c_, k, who); cu = np.where(c_, u - pu, cu); cw = np.where(c_, w - pw, cw); best = np.where(c_, d, best)
    ta, tb = (J[3][who] - .5) * .95, (J[4][who] - .30) * .78; led = np.floor((Y1[None] - Y + 1.1 * (fbm(np.stack([S * .33, 0 * S, 0 * S + seed], -1), 2, 9) - .5) * bench) / bench); depth = out * (.04 + .96 * J[2][who]) + (ta * cu * cell[0] - tb * cw * cell[1]) * .80 + np.maximum(led, 0) * .20 + (fbm(np.stack([S * 2.3, Y * 2.3, 0 * S + seed], -1), 2, 11) - .5) * .05; seam = np.clip(1 - (snd - best) / .13, 0, 1); depth = depth - .07 * seam ** 2; depth = depth * np.clip((Y1[None] - Y) / .30 + (.25 if lip else 1), 0, 1); base_ = at(s); X = base_[None] + nn[None] * (depth + lean * (Y1[None] - Y))[..., None]; V = np.stack([X[..., 0], Y, X[..., 1]], -1)
    o3 = np.stack([nn[:, 0], 0 * s, nn[:, 1]], 1); r3 = np.stack([t[:, 0], 0 * s, t[:, 1]], 1); N = unit(o3[None] + UP * lean - r3[None] * (ta * .95)[..., None] + UP * (tb * .95)[..., None])
    rr = J[5][who][..., None]; base = rgb("#8b8e94") if tint is None else np.asarray(tint, float); hue = np.where(rr < .5, 1.0, np.where(rr < .75, np.array([1.06, 1.0, .92]), np.array([.90, .94, 1.0]))); T = base * hue * (.80 + .36 * J[6][who])[..., None] * (1 - .42 * seam ** 1.5)[..., None] * (.90 + .22 * fbm(np.stack([S * .5, Y * .22, 0 * S], -1), 2, 13))[..., None]
    if damp is not None: T = T * (1 - .38 * np.clip((damp + 1.2 - Y) / 1.6, 0, 1))[..., None]                  # the spray of the torrent keeps it dark
    if turf is not None:                                                          # turf runs out over the edge and hangs down a little
        e1 = V[0]; out3 = np.stack([nn[:, 0], 0 * s, nn[:, 1]], 1); jag = (.5 + r.random(n + 1))[:, None]; q0 = np.stack([base_[:, 0] - nn[:, 0] * cap, Y1 + (tops if tops is not None else .020), base_[:, 1] - nn[:, 1] * cap], 1); q1 = np.stack([base_[:, 0] - nn[:, 0] * .10, Y1 + .040, base_[:, 1] - nn[:, 1] * .10], 1); q2 = e1 + UP * .040 + out3 * .02; e2 = V[1]; q3 = e1 * .45 + e2 * .55 + out3 * .035 + UP * .050; q4 = e1 * (.35 - .30 * jag) + e2 * (.65 + .30 * jag) + out3 * .045 + UP * .012 * jag; qm = np.stack([base_[:, 0] - nn[:, 0] * cap * .72, Y1 + .040, base_[:, 1] - nn[:, 1] * cap * .72], 1); W_ = np.stack([q0, qm, q1, q2, q3, q4]); Nw = np.stack([np.repeat(UP[None], n + 1, 0)] * 3 + [unit(UP + out3 * .20), unit(UP + out3 * .42), unit(UP + out3 * .50)]); j = np.arange(5 * (n + 1)).reshape(-1, n + 1)[:, :-1][:, np.abs(np.diff(Y1)) < .45].ravel(); Fw = np.concatenate([np.stack([j, j + 1, j + n + 2], 1), np.stack([j, j + n + 2, j + n + 1], 1)]); from kit import _orient; turf(M, W_.reshape(-1, 3), Nw.reshape(-1, 3), _orient(W_.reshape(-1, 3), Fw, Nw.reshape(-1, 3))); lip = False
    if lip:                                                                       # the edge folds back over the ground
        q = np.stack([base_[:, 0] - nn[:, 0] * cap, Y1 + (tops if tops is not None else .015), base_[:, 1] - nn[:, 1] * cap], 1)[None]; V = np.concatenate([q, V]); N = np.concatenate([np.repeat(UP[None], n + 1, 0)[None], unit(N[:1] + UP * 1.6), N[1:]]); T = np.concatenate([T[:1] * [1.02, 1.03, .92], T]); S = np.concatenate([S[:1], S]); Y = np.concatenate([Y[:1] + cap, Y])
    # every block is one flat face: corners belong to a block, and only the strips between two blocks turn the light from one to the other
    c = n + 1; own = np.concatenate([who[:1] * 0 - 1, who]) if lip else who; i = np.arange((len(V) - 1) * c).reshape(-1, c)[:, :-1][:, np.abs(np.diff(Y1)) < .45].ravel(); F = np.concatenate([np.stack([i, i + 1, i + c + 1], 1), np.stack([i, i + c + 1, i + c], 1)]); V, N, T, own = V.reshape(-1, 3), N.reshape(-1, 3), T.reshape(-1, 3), own.ravel()
    axis = lambda q: np.abs(q * [1.0, .85, 1.0]).argmax(1); lay = lambda p, ax: np.where((ax == 1)[:, None], p[:, [0, 2]], np.where((ax == 0)[:, None], p[:, [2, 1]], p[:, [0, 1]])); ax = axis(N); own = own * 4 + ax; UV = lay(V, ax); split = (own[F[:, 0]] != own[F[:, 1]]) | (own[F[:, 1]] != own[F[:, 2]])
    e = F[split]; fn = np.cross(V[e[:, 1]] - V[e[:, 0]], V[e[:, 2]] - V[e[:, 0]]); fn = unit(fn * np.sign((fn * N[e].mean(1)).sum(1, keepdims=True))); m2 = len(V); fresh = e.ravel(); V2, N2 = np.concatenate([V, V[fresh]]), np.concatenate([N, unit(np.repeat(fn, 3, 0) + .25 * N[fresh])]); F = np.concatenate([F[~split], m2 + np.arange(len(fresh)).reshape(-1, 3)]); T = np.concatenate([T, T[fresh] * .93]); UV = np.concatenate([UV, lay(V[fresh], np.repeat(axis(fn), 3))])
    first = 1 if lip else 0; W_ = V.reshape(-1, c, 3)[first:]; Tw = T[:len(V)].reshape(-1, c, 3)[first:]           # where the top jumps, the taller face gets a side
    for q in np.nonzero(np.abs(np.diff(Y1)) >= .45)[0]:
        hi, lo = (q, q + 1) if Y1[q] > Y1[q + 1] else (q + 1, q); A = W_[:, hi]; y = A[:, 1]; B = np.stack([np.interp(y, W_[::-1, lo, 1], W_[::-1, lo, k_]) for k_ in (0, 1, 2)], 1); over = y > Y1[lo]; B[over] = np.stack([np.full(over.sum(), base_[lo, 0] - nn[lo, 0] * .6), y[over], np.full(over.sum(), base_[lo, 1] - nn[lo, 1] * .6)], 1); side = t[hi] * (1 if lo > hi else -1); k_ = len(A)
        SV = np.concatenate([A, (A + B) / 2 + np.array([side[0], 0, side[1]]) * .10 * (np.arange(k_) % 3 - 1)[:, None], B]); SN = np.repeat(np.array([[side[0], .15, side[1]]]), 3 * k_, 0); j = (np.arange(k_ - 1)[None] + np.array([[0], [k_]])).ravel(); SF = np.concatenate([np.stack([j, j + 1, j + k_ + 1], 1), np.stack([j, j + k_ + 1, j + k_], 1)]); SF = SF[np.linalg.norm(np.cross(SV[SF[:, 1]] - SV[SF[:, 0]], SV[SF[:, 2]] - SV[SF[:, 0]]), axis=1) > 1e-4]
        if len(SF): M.add("rock", SV, unit(SN), lay(SV, axis(SN)), SF, np.clip(np.tile(Tw[:, hi], (3, 1)) * .92, 0, 1), 0.0, g, shadow=False)
    used, inv = np.unique(F, return_inverse=True); M.add("rock", V2[used], N2[used], UV[used], inv.reshape(-1, 3), np.clip(T[used], 0, 1), 0.0, g, shadow=False); V = V.reshape(-1, c, 3)
    if shadow:
        a, b = np.unique(np.r_[np.arange(0, len(V), 5), len(V) - 1]), np.unique(np.r_[np.arange(0, c, 4), c - 1]); Q = V[a][:, b] - np.stack([nn[b, 0], 0 * b, nn[b, 1]], 1)[None] * .10; c2 = len(b); i = np.arange((len(a) - 1) * c2).reshape(-1, c2)[:, :-1].ravel(); M.cast(Q.reshape(-1, 3), np.concatenate([np.stack([i, i + 1, i + c2 + 1], 1), np.stack([i, i + c2 + 1, i + c2], 1)]), "shadefar" if g in ("town", "far") else "shade", hides=False)


def _jumps(top, s):
    """Where the ground above a rock face changes its level at once, two columns stand close together, so that nothing is drawn out between them."""
    if not callable(top): return s
    y = np.asarray(top(s), float) * np.ones(len(s)); more = []
    for i in np.nonzero(np.abs(np.diff(y)) > .45)[0]:
        a, b, ya = s[i], s[i + 1], y[i]; mid_ = (y[i] + y[i + 1]) / 2
        for _ in range(12): m = (a + b) / 2; ym = float(np.asarray(top(np.array([m]))).ravel()[0]); a, b = (m, b) if (ym > mid_) == (ya > mid_) else (a, m)
        more += [a - .002, b + .002]
    return np.unique(np.concatenate([s, more])) if more else s


def ledge_rock(M, c=(0, 0, 0), w=3.0, d=1.6, h=1.0, seed=0, plants=True):
    """岩棚: a shelf of rock one step high with a flat back, for a map that climbs."""
    x, y, z = c; P = soft_line([(x - w / 2 + .2, z - d), (x - w / 2, z - .25), (x - w / 2 + .3, z), (x + w / 2 - .3, z), (x + w / 2, z - .3), (x + w / 2 - .15, z - d)]); crag(M, P, y + h, y - .3, seed, .05, .22, (.62, .55), .16, cap=.45); M.box("rock", (x, y + h - .03, z - d / 2), (w - .5, .06, d - .1), rgb("#8b8e94"), bevel=0, g="flat", shadow=False); M.solid(x - w / 2 + .1, y - .2, z - d, x + w / 2 - .1, y + h - .03, z - .05)


def soft_line(P, n=2):
    P = np.asarray(P, float)
    for _ in range(n): q = np.stack([P[:-1] * .75 + P[1:] * .25, P[:-1] * .25 + P[1:] * .75], 1).reshape(-1, 2); P = np.concatenate([P[:1], q[1:-1], P[-1:]])
    return P


# --- walls -------------------------------------------------------------------------------------------------------------------------------------------
def bankwall(M, fr, s0, s1, top, foot=-.9, seed=0, g="world", lip=.07):
    """花崗岩の石垣: heavy courses, every block rough in the face, cap stones cut square."""
    wall(M, fr, s0, s1, foot, top - .15, STONE, course=.31 if g == "world" else .6, brick=.62 if g == "world" else 1.2, seed=seed, spread=.12, bulge=.055, bevel=.028, g=g); ledge(M, fr, s0, s1, top - .15, lip, .16, PALE, .80, g=g, back=.34, seed=seed, shadow=False, bevel=.030, chip=.14)


def parapet(M, a, b, y, h=.40, t=.24, seed=0, base=None, shadow=True):
    """胸壁: a low wall of single blocks with a sloping cap, never higher than a figure's hip."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.hypot(*(b - a)); yaw = -np.degrees(np.arctan2(b[1] - a[1], b[0] - a[0])); r = np.random.default_rng(seed + 31)
    with Put(M, (a[0], y, a[1]), yaw):
        n = max(1, int(round(L / .66))); e = np.linspace(0, L, n + 1); e[1:-1] += r.uniform(-.08, .08, n - 1)
        for p, q in zip(e[:-1], e[1:]): M.box("stone", ((p + q) / 2, h / 2 - .04, 0), (q - p - .008, h - .02, t), tone(STONE if base is None else base, .08), bevel=.024, jit=.005, shadow=False)
        n = max(1, int(round(L / .85))); e = np.linspace(0, L, n + 1); e[1:-1] += r.uniform(-.08, .08, n - 1)
        for p, q in zip(e[:-1], e[1:]): M.box("trim", ((p + q) / 2, h, 0), (q - p - .006, .10, t + .10), tone(PALE, .05), bevel=.030, jit=.004, chip=.15, shadow=False)
        if shadow: M.solid(0, -.05, -t / 2, L, h + .04, t / 2) if M.at is None else M.cast(np.array([(x, yy, zz) for x in (0, L) for yy in (-.05, h + .04) for zz in (-t / 2, t / 2)]), [[0, 1, 3], [0, 3, 2], [4, 5, 7], [4, 7, 6], [0, 1, 5], [0, 5, 4], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 3, 7], [1, 7, 5]])


def flight(M, x0, x1, z0, z1, lo, hi, seed=1, n=5, cheeks=True):
    """石段: steps between two cheeks of squared granite."""
    stairs(M, x0, x1, z0, z1, lo, hi, n, seed=seed); f = lambda x: Frame((x, 0, 0), (0, 0, 1)) if False else west(x, 0, 0)
    n_ = max(2, round((x1 - x0) / .95)); [M.box("trim", (x0 + (i + .5) * (x1 - x0) / n_, lo - .02, z1 - .02), ((x1 - x0) / n_ - .012, .12, .44), tone(PALE, .06), bevel=.02, jit=.004, g="flat", shadow=False) for i in range(n_)]          # the sill at the foot
    if not cheeks: n_ = max(2, round((x1 - x0) / .95)); [M.box("trim", (x0 + (i + .5) * (x1 - x0) / n_, hi - .03, z0 - .26), ((x1 - x0) / n_ - .012, .12, .50), tone(PALE, .06), bevel=.02, jit=.004, g="flat", shadow=False) for i in range(n_)]          # the landing at the top
    for x in ((x0 - .10, x1 + .10) if cheeks else ()): M.plate("trim", Frame((x - .10, 0, 0), (0, 0, 1)), [(z0 - .02, lo - .1), (z1 + .16, lo - .1), (z1 + .16, lo + .30), (z1 - .04, lo + .34), (z0 + .10, hi + .30), (z0 - .02, hi + .30)], .20, tone(PALE, .04), -.20, bevel=.02, shadow=False)


def slot_window(M, fr, s, y, w=.16, h=.62, g="world", d=0.0, glow=.34):
    """銃眼窓: a narrow opening between two dressed stones, light behind it."""
    M.box("lattice", fr(s, y + h / 2, d - .06), (w, h, .02), rgb("#d8dde4"), fr.m, bevel=0, mask=glow, g=g, shadow=False, exact=True); [M.box("trim", fr(s + q * (w / 2 + .055), y + h / 2, d + .005), (.11, h + .02, .15), tone(PALE, .05), fr.m, bevel=.014, g=g, shadow=False) for q in (-1, 1)]; [M.box("trim", fr(s, yy, d + .012), (w + .30, .12, .17), tone(PALE, .05), fr.m, bevel=.016, g=g, shadow=False) for yy in (y - .06, y + h + .06)]


def house_window(M, fr, s, y, w=.44, h=.52, g="world", d=0.0, glow=.9, shutter=None, flowers=False):
    """A small window with a mullion, a sill, a shutter folded back, now and then a box of alpine flowers."""
    M.box("lattice", fr(s, y + h / 2, d - .02), (w, h, .02), rgb("#d8dde4"), fr.m, bevel=0, mask=glow, g=g, shadow=False, exact=True); [M.box("wood", fr(s + q * (w / 2 + .03), y + h / 2, d + .02), (.06, h + .10, .07), tone(OAK, .05), fr.m, bevel=.008, g=g, shadow=False) for q in (-1, 1)]; [M.box("wood", fr(s, yy, d + .025), (w + .18, .06, .09), tone(OAK, .05), fr.m, bevel=.008, g=g, shadow=False) for yy in (y - .02, y + h + .03)]; M.box("wood", fr(s, y + h / 2, d + .01), (.035, h, .04), tone(OAK, .05), fr.m, bevel=0, g=g, shadow=False)
    if shutter is not None: [M.box("paint", fr(s + q * (w / 2 + .06 + w * .26), y + h / 2, d + .035), (w * .50, h + .02, .03), tone(shutter, .06), fr.m, bevel=.006, g=g, shadow=False) for q in (-1, 1)]
    if flowers: M.box("wood", fr(s, y - .12, d + .12), (w + .20, .13, .17), tone(OLDWOOD, .06), fr.m, bevel=.01, g=g, shadow=False); k = np.linspace(-.5, .5, 4) * w; M.cards(fr(s + k, y + .02, d + .15), np.repeat(unit(UP + fr.out)[None], 4, 0), np.repeat(fr.r[None], 4, 0), np.repeat(UP[None], 4, 0), [.26, .24], cell("flower", [2, 2, 0, 2]), WHITE_ * 1.05, .10, "leaf")


def portal(M, fr, s, w=1.0, h=1.75, tint=JADE, g="world", y0=0.0, d=0.0, step=True, relief=False):
    """A round-arched door under a ring of dressed stones."""
    A = Arch(s, w / 2, y0 + h - w / 2, y0 + h, y0); door(M, fr, s, w, h, tint, g, d - .05, True, None, y0, step); ring(M, fr, A, .22, d0=d - .08, d1=d + .055, step=.27, g=g, seed=int(abs(s * 10)))
    if relief: M.box("trim", fr(s, y0 + h + .62, d + .02), (.72, .66, .08), tone(PALE, .03), fr.m, bevel=.03, g=g, shadow=False); [M.plate("trim", fr, P + [s + .02, y0 + h + .64], .035, MOON * (1.0 if k else 1.03), d + .06, g=g, bevel=.006, shadow=False) for k, (P, c) in enumerate(ibex(.50))]


def stone_roof(M, ridge0, ridge1, half, drop, seed=0, sides=(True, True), g="world", weights=True, over=.0, base=CLAY):
    """石置き屋根: thick slates, battens across them, and field stones that hold the battens down in the winter storms."""
    U = roof(M, ridge0, ridge1, half, drop, seed, g, sides, base=base, sag=.03); a, b = np.asarray(ridge0, float), np.asarray(ridge1, float); al = unit(b - a); L = np.linalg.norm(b - a); lf = np.cross(UP, al); r = np.random.default_rng(seed + 77)
    if weights and g == "world":
        for k, sg in enumerate((1, -1)):
            if not sides[k]: continue
            sl = Slope(a, al, lf * sg * half - UP * drop, L, .03)
            for u in np.arange(.42, U - .1, .62):
                M.beam("wood", sl(.04, u, .065), sl(L - .04, u, .065), .055, .05, tone(OLDWOOD, .06), up=sl.n, step=1.4, g=g, caps=False); [M.rock(sl(s, u - .07, .10), r.uniform(.15, .24, 3) * [1.2, .7, 1.0], tone(STONE * .95, .12), sub=1, cuts=4, shadow=False) for s in np.arange(.22 + r.uniform(0, .2), L - .1, .58) + r.uniform(-.06, .06)]
    return U


# --- the bridge over the gorge ---------------------------------------------------------------------------------------------------------------------
class Below:
    """The part of a wall below a line is open."""
    def __init__(self, arches): self.A = arches; self.y0 = -99; self.y1 = 99
    def gaps(self, a, b): return [q for A in self.A for q in A.gaps(a, b)]


def soffit_(M, x, w, spring, foot, z0, z1, seed=0):
    """The inside of a round arch and of the piers below it, looked at from the south and the west."""
    a = np.linspace(0, np.pi, 15); P = np.stack([np.stack([x - np.cos(a) * w, spring + np.sin(a) * w, 0 * a + z], 1) for z in np.linspace(z0, z1, 5)]); M.sheet("stone", P, np.where(np.arange(15)[None, :, None] % 2, STONE * .86, STONE * .78) * np.ones((5, 1, 1)), flip=(np.cross(P[0, 8] - P[0, 7], P[1, 7] - P[0, 7])[1] > 0), shadow=False)


def viaduct(M, x0=7.0, x1=13.0, z0=7.0, z1=9.0, y=1.02, n=2, foot=-6.1, pier=.96, seed=0, tag="", parapets=True, pave=True, ends=True, bays=True):
    """多連アーチの花崗岩橋: round arches of dressed stone on tall slim piers that stand in the torrent, pointed towards it. n spans between x0 and x1."""
    M.tag = tag; L = (x1 - x0) / n; w = (L - pier) / 2; spring = y - .62 - w; zs, zn = z1 + .16, z0 - .16; f = south(0, 0, zs); A = [Arch(x0 + L * (i + .5), w, spring, spring + w, foot - 1) for i in range(n)]
    wall(M, f, x0, x1, spring - .05, y - .16, STONE, course=.27, brick=.50, holes=A, seed=seed + 7, spread=.12, bulge=.040, bevel=.024); [ring(M, f, Arch(a.c, w, spring, spring + w, spring - .02), .34, d0=-.03, d1=.075, step=.29, foot=False, seed=seed + i, alt=STONE * 1.03) for i, a in enumerate(A)]; [soffit_(M, a.c, w, spring, foot, zn, zs - .02, seed) for a in A]
    ledge(M, f, x0, x1, y - .17, .10, .17, PALE, .70, back=.30, seed=seed, shadow=False, bevel=.028)
    for i in range(n + 1):                                                       # piers: battered, a string course where the arch springs
        c = x0 + L * i; end = i in (0, n); a, b = max(c - pier / 2, x0) if end else c - pier / 2, min(c + pier / 2, x1) if end else c + pier / 2
        if end and not ends: continue
        tall = spring - foot; bat = .030; m = int(round(tall / .31)); r = np.random.default_rng(seed + i * 9)
        for k in range(m):                                                       # course by course, each a little wider than the one above
            yb, yt = foot + tall * k / m, foot + tall * (k + 1) / m; g_ = bat * (spring - yt); aa, bb = a - (g_ if not (end and i == 0) else 0), b + (g_ if not (end and i == n) else 0); zz = zs + g_; nb = 2 if (bb - aa) > .7 else 1; q = np.linspace(aa, bb, nb + 1); q[1:-1] += (.16 if k % 2 else -.16) if nb > 1 else 0; dk = .80 if yb < -4.6 else 1.0
            for u, v in zip(q[:-1], q[1:]): M.box("stone", ((u + v) / 2, (yb + yt) / 2, zz - .22), (v - u - .010, yt - yb - .010, .44 + r.uniform(0, .05)), tone(STONE * dk, .10), bevel=.026, jit=.005, shadow=False)
            if not (end and i == 0):                                          # the west flank of the pier
                e = np.linspace(zn - g_ + .02, zz - .40, 4); e[1:-1] += .22 * (1 if k % 2 else -1) * .5
                for u, v in zip(e[:-1], e[1:]): M.box("stone", (aa + .13, (yb + yt) / 2, (u + v) / 2), (.26 + r.uniform(0, .04), yt - yb - .010, v - u - .010), tone(STONE * dk * .97, .10), bevel=.022, jit=.004, shadow=False)
        if not end:                                                              # cutwater against the ice of spring
            hi = foot + tall * .46; q = 6
            for k in range(q): yb, yt = foot + (hi - foot) * k / q, foot + (hi - foot) * (k + 1) / q; p = np.array([(a - .04, zs + .06), (c, zs + .62), (b + .04, zs + .06)]); fr_ = [Frame((*p[0][:1], 0, p[0][1]), (p[1][0] - p[0][0], 0, p[1][1] - p[0][1])), Frame((*p[1][:1], 0, p[1][1]), (p[2][0] - p[1][0], 0, p[2][1] - p[1][1]))]; l = np.hypot(*(p[1] - p[0])); [M.box("stone", ff(l / 2, (yb + yt) / 2, -.12), (l - .005, yt - yb - .010, .26), tone(STONE * (.84 if yb < -4.6 else 1.0), .08), ff.m, bevel=.024, jit=.004, shadow=False) for ff in fr_]
            V = np.array([(a - .06, hi, zs + .04), (c, hi, zs + .66), (b + .06, hi, zs + .04), (c, hi + .55, zs - .02)]); [M.add("trim", V[q_], np.repeat(unit(np.cross(V[q_[1]] - V[q_[0]], V[q_[2]] - V[q_[0]]) * np.sign(np.cross(V[q_[1]] - V[q_[0]], V[q_[2]] - V[q_[0]])[1]))[None], 3, 0), V[q_][:, [0, 1]], [[0, 1, 2]], PALE * .95, shadow=False) for q_ in ([0, 1, 3], [1, 2, 3])]
        M.box("trim", ((a + b) / 2, spring - .02, (zs + zn) / 2 + .02), (b - a + .16, .17, zs - zn + .16), tone(PALE, .04), bevel=.03, shadow=False); M.solid(a - .05, foot, zn, b + .05, spring, zs)
    M.solid(x0, y - .55, zn, x1, y - .03, zs)
    for i in range(n * 8):                                                        # the arch throws its own shadow
        a0 = A[i // 8].c - w + 2 * w * (i % 8) / 8; h_ = np.sqrt(max(w * w - (abs(a0 + w / 8 - A[i // 8].c)) ** 2, 0)); M.solid(a0, spring + h_, zn, a0 + w / 4, y - .5, zs)
    if parapets:
        for zz, s in ((zs - .10, 1), (zn + .10, 2)): parapet(M, (x0 - .02, zz), (x1 + .02, zz), y - .02, .36, .22, seed + s)
    if bays and n > 1:                                                          # a place to step aside over every inner pier
        for i in range(1, n): c = x0 + L * i; M.box("trim", (c, y + .12, zs + .10), (.74, .62, .30), tone(STONE, .04), bevel=.04, jit=.005); M.box("trim", (c, y + .45, zs + .08), (.84, .11, .44), tone(PALE, .04), bevel=.03); [M.box("trim", (c, y - .30 - .20 * k, zs + .14 - .05 * k), (.62 - .14 * k, .20, .28 - .06 * k), tone(PALE, .05), bevel=.025, shadow=False) for k in range(3)]
    if pave: paving(M, int(np.floor(x0)), int(np.ceil(x1)), int(z0), int(z1), y, PAVE * 1.04, spread=.05); M.box("stone", ((x0 + x1) / 2, y - .10, (z0 + z1) / 2), (x1 - x0, .04, z1 - z0), MORTAR * .8, bevel=0, g="flat", shadow=False)
    M.tag = ""


# --- the rope bridge --------------------------------------------------------------------------------------------------------------------------------
def rope_bridge(M, x0=7.0, x1=13.0, z=14.5, y=.03, sag=.34, w=.84, seed=0, posts=True):
    """吊り橋: planks on two cables, hand ropes tied to them, a frame of squared pine at either end, anchored in blocks of granite."""
    r = np.random.default_rng(seed + 3); L = x1 - x0; xm = (x0 + x1) / 2; f = lambda x: y - sag * (1 - ((np.asarray(x, float) - xm) / (L / 2 + .05)) ** 2); n = int(L / .19); e = np.linspace(x0 + .02, x1 - .02, n + 1)
    for a, b in zip(e[:-1], e[1:]): m = (a + b) / 2; ang = np.degrees(np.arctan2(f(b) - f(a), b - a)); M.box("wood", (m, f(m) - .025 + r.uniform(-.006, .006), z + r.uniform(-.02, .02)), (b - a - .022, .045, w * r.uniform(.96, 1.04)), tone(DECK * 1.06, .13), rz(ang) @ ry(r.uniform(-1.5, 1.5)), bevel=.008, ga=2, shadow=False)
    xs = np.linspace(x0 - .10, x1 + .10, 17); hand = lambda x: f(x) + .52 + .26 * ((np.asarray(x, float) - xm) / (L / 2)) ** 2
    for s in (-1, 1):
        zz = z + s * w * .46; M.tube("straw", np.stack([xs, f(xs) - .06, 0 * xs + zz], 1), .026, ROPE * .92, 6, shadow=False); M.tube("straw", np.stack([xs, hand(xs), 0 * xs + zz + s * .05], 1), .020, ROPE, 6, shadow=False)
        [M.tube("straw", [(x, float(f(x)) - .05, zz), (x, float(hand(x)), zz + s * .05)], .009, ROPE, 4, shadow=False) for x in np.linspace(x0 + .3, x1 - .3, int(L / .48))]
        if posts:
            for x, q in ((x0 - .12, -1), (x1 + .12, 1)): M.box("wood", (x, y + .58, z + s * (w * .5 + .10)), (.16, 1.30, .16), tone(OAK, .05), bevel=.022, ga=1); M.box("iron", (x, y + .94, z + s * (w * .5 + .10)), (.18, .07, .18), IRON, bevel=.008, shadow=False); M.lathe("trim", (x, y + 1.22, z + s * (w * .5 + .10)), [(0, .15), (.03, .15), (.12, .02)], tone(CLAY, .05), 4, phase=np.pi / 4, sharp=True, shadow=False); rope(M, (x, y + .92, z + s * (w * .5 + .10)), (x + q * .92, y + .12, z + s * (w * .5 + .22)), .03, .018); M.box("trim", (x + q * .96, y + .07, z + s * (w * .5 + .22)), (.36, .26, .34), tone(STONE, .06), bevel=.04, jit=.006)
    P = np.array([(x, float(f(x)), z + s * w / 2) for x in np.linspace(x0, x1, 9) for s in (-1, 1)]); M.cast(P, [q for i in range(0, 16, 2) for q in ([i, i + 2, i + 3], [i, i + 3, i + 1])], hides=False)


# --- the fort ----------------------------------------------------------------------------------------------------------------------------------------
def fort_hall(M, x0=13.0, x1=21.0, z0=0.0, z1=2.0, y0=2.0, seed=2, tag="hall."):
    """工兵砦の本棟: granite below, a storey of timber frame above that stands out over the court, a steep roof of slate with the smoke of the forge."""
    M.tag = tag; L, D = x1 - x0, z1 - z0; h1, h2 = 1.95, 1.35; j = .22; s, w = south(x0, y0, z1), west(x0, y0, z0); doors_ = (1.45, 6.10); A = [Arch(q, .54, 1.24, 1.78, 0) for q in doors_]; big = Arch(3.80, .82, 1.0, 1.82, 0)
    wall(M, s, 0, L, 0, h1, STONE, course=.30, brick=.60, holes=[*A, big], seed=seed, spread=.12, bulge=.050, bevel=.026); wall(M, w, 0, D, -.1, h1, STONE, course=.30, brick=.60, seed=seed + 1, spread=.12, bulge=.050, bevel=.026); quoin(M, x0, z1, 1 * -1, 1, y0, y0 + h1, h=.31, long=.52, short=.30)
    [portal(M, s, q, 1.02, 1.76, (JADE, ROSE)[i], relief=False) for i, q in enumerate(doors_)]; ring(M, s, big, .27, d0=-.05, d1=.075, step=.30, seed=5); M.box("stone", s(3.80, .9, -.62), (3.6, 1.86, .04), STONE * .22, bevel=0, shadow=False); M.box("pave", s(3.80, -.03, -.36), (3.4, .08, .60), STONE * .60, bevel=0, shadow=False); M.box("glow", s(4.05, .42, -.48), (.62, .30, .14), rgb("#ff9a4a"), bevel=.02, mask=1.25, shadow=False); M.box("stone", s(4.05, .20, -.40), (.92, .40, .42), tone(DARKSTONE, .05), bevel=.03, shadow=False); M.box("iron", s(3.36, .28, -.16), (.40, .14, .20), IRON, bevel=.02, shadow=False); M.lathe("wood", s(3.36, 0, -.16), [(0, .15), (.21, .14)], tone(OAK, .05), 9, shadow=False); lamp(s(4.0, .72, -.10), 1.9, 4.6, .12)
    [slot_window(M, s, q, .72, .15, .60) for q in (.52, 2.42, 5.20, 7.05, 7.60)]; slot_window(M, w, .62, .74, .15, .60); slot_window(M, w, 1.40, .74, .15, .60); ledge(M, s, -.02, L, h1 - .06, .09, .13, PALE, .80, seed=3, shadow=False); ledge(M, w, 0, D, h1 - .06, .09, .13, PALE, .80, seed=4, shadow=False)
    f2, w2 = south(x0 - .02, y0 + h1, z1 + j), west(x0 - j, y0 + h1, z0); [M.beam("wood", s(q, h1 - .02, -.1), s(q, h1 - .02, j + .10), .13, .15, tone(OAK, .05), step=9, shadow=False) if False else M.box("wood", s(q, h1 + .02, j * .5), (.13, .15, j + .30), tone(OAK, .05), s.m, bevel=.012, shadow=False) for q in np.arange(.20, L, .52)]; [M.box("wood", w(q, h1 + .02, j * .5), (.13, .15, j + .30), tone(OAK, .05), w.m, bevel=.012, shadow=False) for q in np.arange(.2, D, .52)]
    P = [.0, .92, 1.84, 2.76, 3.68, 4.60, 5.52, 6.44, 7.24, L]; timber(M, f2, 0, L, .10, .10 + h2, P, [], "/.\\./.\\./", seed=seed, w=.135, fill=BOARD); timber(M, w2, 0, D + j, .10, .10 + h2, [0, .74, 1.48, D + j], [], "/.\\", seed=seed + 5, w=.135, fill=BOARD); [house_window(M, f2, q, .54, .46, .50, shutter=JADE * 1.1) for q in (1.38, 3.22, 5.06, 6.84)]; house_window(M, w2, 1.11, .54, .42, .50); [stick(M, f2, (a, .74), (b, .74), .10, .03, seed=1) for a, b in ((.92, 1.84), (2.76, 3.68), (4.6, 5.52))] if False else None
    yr = y0 + h1 + h2 + .10; half = D / 2 + j + .26; rise = 1.72; top = yr + rise - .02; zm = (z0 + z1 + j) / 2 - .05; stone_roof(M, (x0 - j - .22, top, zm), (x1 + .02, top, zm), half, rise + .20, seed, (False, True), weights=False)
    g_ = lambda q: .10 + h2 + (np.minimum(np.asarray(q, float) - (-.0), D + j - np.asarray(q, float) + .0)) * (rise / ((D + j) / 2)) * .98; plaster(M, w2, 0, D + j, .10 + h2, 0, top=g_, tint=PLASTER); m_ = (D + j) / 2; [stick(M, w2, p, q, .13, .035) for p, q in (((m_, h2 + .1), (m_, h2 + rise)), ((.30, h2 + .55), (D + j - .30, h2 + .55)), ((m_, h2 + 1.35), (.55, h2 + .2)), ((m_, h2 + 1.35), (D + j - .55, h2 + .2)))]
    for q in (1.9, 5.6):                                                         # dormers with a hatch for hoisting
        c = np.array([x0 + q, yr + .30, z1 + j + .02]); fd = south(c[0] - .40, c[1], c[2] - .28); boards(M, fd, 0, .80, 0, .62, .16, [Slot(.20, .60, .10, .52)], BOARD * .9, seed=int(q)); M.box("lattice", fd(.40, .31, -.04), (.40, .42, .02), rgb("#d8dde4"), bevel=0, mask=.9, shadow=False, exact=True); roof(M, (c[0], c[1] + 1.02, c[2] - 1.30), (c[0], c[1] + 1.02, c[2] - .14), .58, .46, seed + int(q), "world", sag=0); plaster(M, fd, 0, .80, .62, 0, top=lambda s_: .62 + (.40 - np.abs(np.asarray(s_, float) - .40)) * .80, tint=PLASTER)
        V = c + np.array([(-.55, .55, -.2), (.55, .55, -.2), (0, 1.0, -.2), (-.55, .55, -1.3), (.55, .55, -1.3), (0, 1.0, -1.3)]); M.cast(V, [[0, 1, 2], [0, 2, 5], [0, 5, 3], [1, 2, 5], [1, 5, 4]])
    chimney(M, (x0 + 3.95, top - .75, zm - .32), top + .72, .52, 3); chimney(M, (x0 + 7.1, top - .6, zm - .30), top + .50, .42, 4, smoke=False)
    lamps([sconce(M, s, q, 1.62) for q in (.98 - .46, 5.55 + 1.2)], 1.25, 4.6, .07); banner(M, f2, 2.30 + .46 * 0, 1.30, .54, 1.25, d=.10, sway=.4) if False else None; banner(M, s, 2.42 + .50, 1.88 + .0, .50, 1.18, d=.32, sway=.4) if False else None
    M.solid(x0, y0, z0, x1, y0 + h1, z1 - .01); M.solid(x0 - j, y0 + h1, z0, x1, yr, z1 + j - .01); roof_body(M, (x0 - j - .2, top, zm), (x1, top, zm), half, rise + .20); M.tag = ""


def fort_tower(M, c=(22.5, 1.5), y0=2.0, a=3.0, h=5.0, seed=4, tag="tower.", roof_h=2.7, foot=None):
    """砦の角塔: a battered foot, granite up to the eaves, and round the top a gallery of timber that stands out on brackets, for those who throw stones."""
    M.tag = tag; x, z = c; hw = a / 2; s, w = south(x - hw, y0, z + hw), west(x - hw, y0, z - hw)
    for f in (s, w):
        wall(M, f, 0, a, -.1, h, STONE, course=.31, brick=.62, holes=[Arch(1.5, .50, 1.20, 1.70, 0)] if f is s else [], seed=seed + (f is s), spread=.12, bulge=.055, bevel=.028); n = 5                                                     # the foot leans out
        for k in range(n): hh = .24; d = .26 * (1 - (k + .5) / n); q = np.array([0, a * .31, a * .69, a]) if f is s else np.linspace(-0, a, 4); [M.box("stone", f((p + v) / 2, hh * (k + .5), d / 2), (v - p - .01, hh - .01, d + .05), tone(STONE, .09), f.m, bevel=.03, jit=.006, shadow=False) for p, v in zip(q[:-1], q[1:]) if not (f is s and p > .5 and v < a - .5)]
        ledge(M, f, -.03, a + .03, 2.55, .08, .13, PALE, .75, seed=seed, shadow=False)
    quoin(M, x - hw, z + hw, -1, 1, y0, y0 + h, h=.31, long=.56, short=.32); portal(M, s, 1.5, .96, 1.68, JADE, relief=False); [slot_window(M, s, q, yy, .15, .66) for q, yy in ((.62, 3.15), (2.38, 3.15), (.52, 1.2), (2.48, 1.2))]; [slot_window(M, w, q, yy, .15, .66) for q, yy in ((.75, 3.15), (2.2, 3.15), (1.5, 1.2))]
    o = .42; G = h + .10; gs, gw = south(x - hw - o, y0 + G, z + hw + o), west(x - hw - o, y0 + G, z - hw - o); Lg = a + 2 * o
    for f, fw in ((s, gs), (w, gw)):
        for q in np.linspace(.14, a - .14, 5): M.beam("wood", f(q, G - .72, .02), f(q, G - .02, o - .06), .12, .12, tone(OAK, .05), up=f.r, step=9); M.box("wood", f(q, G + .02, o / 2), (.13, .15, o + .40), tone(OAK, .05), f.m, bevel=.012, shadow=False)
        holes = [Slot(q - .16, q + .16, .56, .92) for q in np.linspace(.50, Lg - .50, 5)]; boards(M, fw, 0, Lg, .08, 1.16, .19, holes, BOARD * .98, seed=seed + (f is s)); [stick(M, fw, (0, yy), (Lg, yy), .13, .05) for yy in (.10, 1.12)]; [stick(M, fw, (q, .1), (q, 1.12), .13, .055) for q in (.06, Lg / 2 - .0, Lg - .06)]; M.box("wood", fw(Lg / 2, .72, -.20), (Lg - .2, .5, .02), OAK * .22, fw.m, bevel=0, shadow=False)
    y1 = y0 + G + 1.16; e = Lg + .56; hip(M, (x, z), e, e, y1 - .06, roof_h, seed, base=CLAY, flare=.16); [M.box("wood", (x + sx * 0, y1 - .10, z + e / 2 - .06), (e - .1, .09, .06), tone(OAK, .05), bevel=.01, shadow=False) for sx in (0,)]; M.box("wood", (x - e / 2 + .06, y1 - .10, z), (.06, .09, e - .1), tone(OAK, .05), bevel=.01, ga=2, shadow=False)
    tip = np.array([x, y1 - .06 + roof_h, z]); M.lathe("gold", tip, [(-.1, .09), (.06, .07), (.12, .11), (.20, .05), (.80, .012)], IRON * 1.4, 8, shadow=False); [M.plate("gold", Frame(tip + UP * .62 + RIGHT * .02, RIGHT), P, .02, MOON * .95, -.01, back=True, shadow=False) for P, c_ in ibex(.62)]
    banner(M, s, .0 + .38, G - .55, .0 + .56, 1.55, d=.16, sway=.45) if False else None; banner(M, s, 1.5, G - .62, .70, 1.72, d=.10, sway=.45); lamps([sconce(M, s, 2.30, 1.62)], 1.2, 4.4, .07)
    M.solid(x - hw, y0 - .2, z - hw, x + hw, y0 + h, z + hw); M.solid(x - hw - o, y0 + G, z - hw - o, x + hw + o, y1, z + hw + o); hip_body(M, (x, z), e, e, y1, roof_h); M.tag = ""


def barracks(M, x0=14.0, x1=18.0, z0=9.0, z1=11.0, y0=0.0, road=1.0, seed=6, tag="barracks.", n=3):
    """半地下兵舎: dug into the edge of the terrace. From the yard one enters by low doors, from the road only a roof of turf is seen, with flues and slabs along the eaves."""
    M.tag = tag; L, D = x1 - x0, z1 - z0; s = south(x0, y0, z1); e = 1.62; q = [(i + .5) * L / n for i in range(n)]; A = [Arch(v, .42, .96, 1.38, 0) for v in q]; wall(M, s, 0, L, -.1, e - .10, STONE, course=.26, brick=.50, holes=A, seed=seed, spread=.12, bulge=.05, bevel=.026); [portal(M, s, v, .82, 1.37, (JADE, ROSE, JADE)[i % 3]) for i, v in enumerate(q)]; [slot_window(M, s, v, .66, .13, .42) for v in ([(q[i] + q[i + 1]) / 2 for i in range(n - 1)])]
    ledge(M, s, -.04, L + .04, e - .12, .16, .15, PALE, .74, seed=seed, back=.30, bevel=.03); ym, zm = road + .92, (z0 + z1) / 2 + .05; yb = road + .34; w = west(x0, 0, z0)
    P = np.array([(0, road - .15), (D, road - .15), (D, y0 + e), (zm - z0, ym - .06), (0, yb)]); M.add("stone", w(P[:, 0], P[:, 1], 0.0), np.repeat(w.out[None], 5, 0), P, [[0, 1, 2], [0, 2, 3], [0, 3, 4]], STONE * .92, shadow=False)            # the gable that looks at the road
    nx, nz = 15, 11; X = np.linspace(x0 - .06, x1 + .06, nx); Z = np.linspace(z0 - .10, z1 + .06, nz); GX, GZ = np.meshgrid(X, Z); t = np.interp(GZ, [z0 - .10, zm - .25, zm + .20, z1 + .06], [yb + .02, ym - .03, ym, y0 + e + .10]); Y = t + (fbm(flat(GX, GZ, 1.7), 2, seed) - .5) * .13; T = np.array([.415, .440, .225]) * (.80 + .45 * fbm(flat(GX, GZ, 1.2), 2, seed + 3))[..., None]; pts = np.stack([GX, Y, GZ], -1); M.sheet("soil", pts, T, flip=np.cross(pts[0, 1] - pts[0, 0], pts[1, 0] - pts[0, 0])[1] < 0, shadow=False)
    r = np.random.default_rng(seed); [blades(M, (a, float(np.interp(b, Z, t[:, 0])) + .0, b), r.uniform(.15, .27), r.choice(["grass", "grass", "tall", "flower"]), n=1, sway=.35) for a, b in zip(r.uniform(x0 + .1, x1 - .1, 34), r.uniform(z0 + .05, z1 - .15, 34))]
    for xx in (x0 - .02, x1 + .02): m = 5; zz = np.linspace(z0 - .08, z1 + .08, m + 1); yy = np.interp(zz, Z, t[:, 0]) + .05; [M.box("trim", (xx, (yy[i] + yy[i + 1]) / 2, (zz[i] + zz[i + 1]) / 2), (.24, .13, np.hypot(zz[i + 1] - zz[i], yy[i + 1] - yy[i]) - .01), tone(PALE, .05), rx(-np.degrees(np.arctan2(yy[i + 1] - yy[i], zz[i + 1] - zz[i]))), bevel=.025, jit=.004, shadow=False) for i in range(m)]
    [M.box("stone", ((x0 + x1) / 2 + (i - 3) * L / 7, road + .12, z0 - .02), (L / 7 - .01, .50, .20), tone(STONE, .08), bevel=.024, jit=.004, shadow=False) for i in range(7)]
    for i, xx in enumerate((x0 + .72, x1 - .72)): chimney(M, (xx, ym - .25, zm + .02), ym + .42, .34, seed + i, .8, smoke=i == 1)
    lamps([sconce(M, s, v, 1.22, size=.20) for v in [(q[i] + q[i + 1]) / 2 + .30 for i in range(n - 1)]], 1.1, 4.0, .06); V = np.array([(x0, y0 + e, z1), (x1, y0 + e, z1), (x0, ym, zm), (x1, ym, zm), (x0, yb, z0), (x1, yb, z0), (x0, road, z0), (x1, road, z0)]); M.cast(V, [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4], [4, 5, 7], [4, 7, 6]]); M.solid(x0, y0, z0 + .1, x1, y0 + e, z1 - .01); M.tag = ""


def hut(M, x0=0.0, z0=3.0, w=3.0, d=3.0, y0=1.0, seed=8, tag="hut.", wood=True):
    """木組みの山小屋: a room of granite for the beasts, above it a storey of red pine and lime that stands out on all sides, a flat gable to the south, a roof held down by stones."""
    M.tag = tag; x1, z1 = x0 + w, z0 + d; h1, h2, j, rise = 1.22, 1.16, .20, .86; s, l = south(x0, y0, z1 - j), west(x0 + j, y0, z0); D1 = d - j; A = Arch(.86, .44, .74, 1.10, 0)
    wall(M, s, j, w, -.1, h1, STONE, course=.24, brick=.42, holes=[Arch(.98, .42, .66, 1.08, 0)], seed=seed, spread=.16, bulge=.07, bevel=.03); wall(M, l, 0, D1, -.1, h1, STONE, course=.24, brick=.42, seed=seed + 1, spread=.16, bulge=.07, bevel=.03); portal(M, s, .98, .82, 1.07, ROSE); slot_window(M, s, 2.10, .48, .22, .34); slot_window(M, l, .9, .5, .22, .34); slot_window(M, l, 2.0, .5, .22, .34)
    f, g = south(x0 - .02, y0 + h1, z1), west(x0, y0 + h1, z0); [M.box("wood", south(x0, y0, z1)(q, h1 + .0, -.10), (.14, .16, .46), tone(OAK, .05), bevel=.014, ga=2, shadow=False) for q in np.linspace(.15, w - .1, 6)]; [M.box("wood", west(x0, y0, z0)(q, h1, -.10), (.46, .16, .14), tone(OAK, .05), bevel=.014, shadow=False) for q in np.linspace(.2, d - .1, 6)]
    timber(M, f, 0, w, .06, .06 + h2, [0, .70, 1.50, 2.30, w], [], "X..X", seed=seed, w=.14); timber(M, g, 0, d, .06, .06 + h2, [0, .75, 1.5, 2.25, d], [], "K.K/", seed=seed + 2, w=.14); house_window(M, f, 1.10, .44, .46, .46, flowers=True, shutter=ROSE); house_window(M, f, 1.90, .44, .46, .46, flowers=True, shutter=ROSE); house_window(M, g, 1.12, .44, .44, .46, flowers=True)
    top = lambda q: .06 + h2 + (w / 2 - np.abs(np.asarray(q, float) - w / 2)) * (rise / (w / 2)); boards(M, f, 0, w, .06 + h2, 0, .17, [], BOARD * .90, seed=seed, top=top, d=.01); [stick(M, f, p, q, .12, .05) for p, q in (((w / 2, h2), (w / 2, h2 + rise)), ((.45, h2 + .30), (w - .45, h2 + .30)))]; M.plate("wood", f, [(w / 2 - .14, h2 + .42), (w / 2 + .14, h2 + .42), (w / 2 + .14, h2 + .62), (w / 2, h2 + .74), (w / 2 - .14, h2 + .62)], .01, OAK * .25, .035, shadow=False)
    yr = y0 + h1 + .06 + h2 + rise + .10; ov = .34; hx = w / 2 + ov; stone_roof(M, (x0 + w / 2, yr, z1 + ov), (x0 + w / 2, yr, z0 - .1), hx, rise * hx / (w / 2) + .02, seed, (True, False)); chimney(M, (x0 + w * .30, yr - .55, z0 + .9), yr + .34, .44, seed)
    M.solid(x0 + j, y0, z0, x1, y0 + h1, z1 - j); M.solid(x0, y0 + h1, z0, x1, y0 + h1 + h2, z1 - .01); roof_body(M, (x0 + w / 2, yr, z1 + ov), (x0 + w / 2, yr, z0), hx, rise * hx / (w / 2)); lamps([sconce(M, s, 1.62, .98, size=.20)], 1.1, 4.0, .06); M.tag = ""
    if wood: hut_wood(M, (x0 + 2.42, y0, z1 - .02), 0, .84, .62, seed)


def refuge(M, c=(0, 0, 0), yaw=0, seed=9, tag="refuge."):
    """石の避難小屋: the federation keeps one a day's march apart along its roads: thick walls, a roof of slabs, a bell for the lost, a door that is never locked."""
    with Put(M, c, yaw):
        M.tag = tag; w, d, h = 2.4, 2.0, 1.34; s, l = south(-w / 2, 0, d / 2), west(-w / 2, 0, -d / 2); wall(M, s, 0, w, -.1, h, STONE, course=.23, brick=.40, holes=[Arch(.72, .42, .82, 1.24, 0)], seed=seed, spread=.17, bulge=.08, bevel=.03); wall(M, l, 0, d, -.1, h, STONE, course=.23, brick=.40, seed=seed + 1, spread=.17, bulge=.08, bevel=.03); portal(M, s, .72, .80, 1.23, ROSE); slot_window(M, s, 1.72, .52, .22, .40); slot_window(M, l, 1.0, .56, .20, .40)
        rise = 1.05; g_ = lambda q: h + (d / 2 - np.abs(np.asarray(q, float) - d / 2)) * (rise / (d / 2)); wall(M, l, 0, d, h, h + rise, STONE, course=.23, brick=.40, holes=[type("G", (), dict(gaps=lambda self, a, b: [(-9, d / 2 - max(d / 2 * (1 - (b - h) / rise), 0)), (d / 2 + max(d / 2 * (1 - (b - h) / rise), 0), 99)]))()], seed=seed + 2, spread=.17, bulge=.06, bevel=.03, back=False); plaster(M, l, 0, d, h, 0, top=g_, tint=MORTAR, d=-.02)
        yr = h + rise + .10; stone_roof(M, (-w / 2 - .24, yr, 0), (w / 2 + .24, yr, 0), d / 2 + .26, rise * 1.26, seed, (False, True)); [M.box("trim", (x, yr + .30, 0), (.12, .62, .16), tone(PALE, .05), bevel=.02) for x in (.42, .86)]; M.box("trim", (.64, yr + .64, 0), (.70, .13, .30), tone(PALE, .05), bevel=.03); M.lathe("gold", (.64, yr + .26, 0), [(0, .15), (.03, .14), (.16, .09), (.24, .06), (.28, .015)], BRASS, 11, cap=(False, True)); lamps([sconce(M, s, 1.24, 1.10, size=.20)], 1.1, 4.0, .06)
        M.solid(-w / 2, 0, -d / 2, w / 2, h, d / 2 - .01) if M.at is None else M.cast(np.array([(x, y, z) for x in (-w / 2, w / 2) for y in (0, h) for z in (-d / 2, d / 2)]), [[0, 1, 3], [0, 3, 2], [4, 5, 7], [4, 7, 6], [0, 1, 5], [0, 5, 4], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 3, 7], [1, 7, 5]]); roof_body(M, (-w / 2 - .2, yr, 0), (w / 2 + .2, yr, 0), d / 2 + .2, rise * 1.2); M.tag = ""


def ibex_statue(M, c=(0, 0, 0), yaw=0, h=1.0, seed=0):
    """白銀のアイベックス像: the beast of the federation in white steel on a block of granite."""
    with Put(M, c, yaw):
        M.box("trim", (0, .08, 0), (1.00, .28, .62), tone(STONE, .04), bevel=.045); M.box("stone", (0, .42, 0), (.82, .44, .46), tone(STONE, .05), bevel=.035); M.box("trim", (0, .66, 0), (.92, .09, .54), tone(PALE, .04), bevel=.03); k = .70; t = lambda P, r, seg=8: M.tube("gold", np.array(P, float) * h + [0, k, 0], np.array(r) * h, MOON, seg); K = MOON
        t([(.36, .50, 0), (.20, .54, 0), (-.10, .53, 0), (-.26, .60, 0), (-.34, .74, 0), (-.38, .84, 0)], [.10, .155, .165, .150, .095, .075]); t([(-.34, .86, 0), (-.44, .84, 0), (-.56, .78, 0)], [.085, .075, .045], 7); t([(.38, .54, 0), (.46, .60, 0)], [.03, .015], 5)
        for z in (-.075, .075): t([(.28, .46, z), (.31, .24, z), (.27, .02, z * 1.1)], [.075, .040, .030], 6); t([(-.20, .46, z), (-.24, .24, z), (-.21, .0 if z > 0 else .16, z * 1.1)] if z > 0 else [(-.20, .46, z), (-.36, .30, z), (-.28, .14, z)], [.070, .038, .028], 6); a = np.linspace(0, 1, 10); q = -.35 + 2.2 * a; t(np.stack([-.36 + .27 - .27 * np.cos(q), .94 + .27 * np.sin(q), z * (1 + 1.3 * a)], 1), np.interp(a, [0, .3, 1], [.040, .036, .008]), 7); [M.lathe("gold", np.array([-.36 + .27 - .27 * np.cos(b), .94 + .27 * np.sin(b), z * (1 + 1.3 * e)]) * h + [0, k, 0], [(-.010, .046 - .02 * e), (.010, .046 - .02 * e)], K * .92, 7, rot=rz(np.degrees(np.pi - b) - 90 + 90), shadow=False) for e in np.linspace(.1, .85, 7) for b in [-.35 + 2.2 * e]]
        M.solid(-.45, 0, -.3, .45, .7, .3) if M.at is None else None


# --- machine 1: the gate that holds the rocks ---------------------------------------------------------------------------------------------------
HELD = [(-.58, .98, -.62, 1.12), (.20, 1.00, -.60, 1.20), (.74, .92, -.58, .92), (-.70, 1.46, -1.02, 1.00), (.06, 1.54, -.98, 1.18), (.72, 1.46, -1.00, .98), (-.34, 1.96, -1.30, 1.02), (.46, 1.98, -1.28, 1.06), (-.70, .56, -.44, .70), (.02, .56, -.42, .72), (.66, .56, -.42, .66)]          # x, y, z from the foot of the slope, size
LYING = [(1.46, 1.72), (2.48, 1.30), (1.42, .52), (2.50, 2.50), (1.52, 2.60), (2.52, .12), (2.98, 1.98), (1.90, -.42), (1.98, 2.10), (2.96, .72), (1.92, .98)]          # x, z where they come to rest


def rock_gate(M, x0=14.0, z=6.0, lo=1.0, hi=2.0, gear="rocks", names="r", lying=None, w=2.0, seed=0, winch=True):
    """落石止め: a chute in the wall of the terrace, two paces wide. A gate of beams holds back a heap of boulders; when its rope is let go it falls flat, the rocks roll out
    over the road and the chute lies open as a slope that can be climbed. The winch on the terrace hauls gate and rocks back up."""
    lying = LYING if lying is None else lying; xm = x0 + w / 2; r = np.random.default_rng(seed + 5); H_ = hi - lo; G = 1.28
    with Put(M, (xm, lo, z)):
        for sx in (-1, 1):                                                       # the cheeks of the chute, the posts with their sheaves
            M.box("trim", (sx * (w / 2 + .11), .72, -.46), (.24, 1.62, 1.10), tone(PALE, .04), bevel=.035, jit=.006); M.box("trim", (sx * (w / 2 + .11), 1.56, -.46), (.34, .14, 1.20), tone(PALE, .04), bevel=.035); M.box("wood", (sx * (w / 2 + .10), 1.32, .16), (.24, 2.74, .24), tone(OAK, .04), bevel=.028, ga=1); M.beam("wood", (sx * (w / 2 + .10), 1.75, .10), (sx * (w / 2 + .10), .95 + H_ * .9, -.96), .15, .15, tone(OAK, .05), up=(1, 0, 0), step=9); [M.box("iron", (sx * (w / 2 + .10), y, .16), (.27, .09, .27), IRON, bevel=.008, shadow=False) for y in (.55, 2.10)]
        M.box("wood", (0, 2.62, .16), (w + .72, .26, .26), tone(OAK, .04), bevel=.03); [M.beam("wood", (sx * (w / 2 + .06), 2.02, .16), (sx * (w / 2 - .52), 2.52, .16), .13, .13, tone(OAK, .05), up=(0, 0, 1), step=9) for sx in (-1, 1)]; [M.lathe("iron", (sx * (w / 2 - .42), 2.62, .33), [(-.05, .10), (0, .13), (.02, .10), (.06, .13), (.09, .10)], IRON * 1.15, 12, rot=rx(90), shadow=False) for sx in (-1, 1)]; [M.plate("gold", south(0, 2.70, .30), P, .02, c, .0, shadow=False) for P, c in ibex(.44)]
        M.box("trim", (0, .0, .10), (w + .02, .10, .34), tone(STONE, .04), bevel=.02, g="flat", shadow=False); n = 6; [M.box("wood", (r.uniform(-.02, .02), (i + .5) / n * H_ - .02, -(i + .5) / n * 1.0 + .06), (w - .06, .13, .15), tone(OLDWOOD, .08), ry(r.uniform(-2, 2)), bevel=.02, g="flat", shadow=False) for i in range(n)]                       # rungs of old beams keep the gravel in place
        X, Z = np.meshgrid(np.linspace(-w / 2, w / 2, 9), np.linspace(-1.04, .06, 8)); Y = np.clip(-Z, 0, 1) * H_ + .015 + (fbm(flat(X, Z, 3.0), 2, 4) - .5) * .07; P = np.stack([X, Y, Z], -1); M.sheet("pebble", P, STONE * .92, g="flat", flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, shadow=False)
        with Loose(M, names + "_gate", (0, .10, .04), (1, 0, 0), "swing", start=-7.0, turn=88.0, span=[.0, .30], gear=gear):
            for i in range(7): x = -w / 2 + (i + .5) * w / 7; M.box("wood", (x, .10 + G / 2, .10), (w / 7 - .014, G * r.uniform(.96, 1.05), .16), tone(OAK * 1.10, .08), bevel=.018, ga=1)
            [M.box("iron", (0, y, .195), (w - .04, .10, .035), IRON, bevel=.008, shadow=False) for y in (.36, 1.08)]; [M.box("iron", (x, y, .215), (.05, .05, .03), IRON * 1.3, bevel=.006, shadow=False) for y in (.36, 1.08) for x in np.linspace(-w * .42, w * .42, 7)]; M.beam("wood", (-w / 2 + .1, .42, .20), (w / 2 - .1, 1.02, .20), .10, .06, tone(OAK, .05), up=(0, 0, 1), step=9)
        with Loose(M, names + "_ropes", (0, 0, 0), (0, 1, 0), "hide", gear=gear, at=.12): [M.tube("straw", [(sx * (w / 2 - .42), 2.52, .30), (sx * (w / 2 - .42), 1.18, .24)], .020, ROPE, 5, shadow=False) for sx in (-1, 1)]
        q = list(range(len(HELD)))
        for i, ((hx, hy, hz, s), (lx, lz)) in enumerate(zip(HELD, lying)):
            t = np.linspace(0, 1, 7); a, b = np.array([hx, hy - .32, hz - .36]), np.array([lx, s * .36, lz]); mid = np.array([hx * .5 + lx * .25, .42 + s * .3, .95 + .25 * (i % 3)]); path = [((1 - k) ** 2 * a + 2 * k * (1 - k) * mid + k * k * b) for k in t]
            for k in range(1, 6): path[k][1] = max(path[k][1], s * .36 + (.16 * abs(np.sin(k * 1.9 + i)) if k > 2 else 0) + max(-path[k][2], 0) * H_)
            o = i / len(HELD); ax = unit(np.array([.75, .12, -.62 + .2 * (i % 3)]))
            with Loose(M, "%s_%d" % (names, i), a, ax, "roll", path=path, turn=float(r.uniform(300, 430)), span=[round(.10 + .28 * o, 3), round(.70 + .30 * o, 3)], gear=gear): st = np.random.default_rng(seed + i * 7); M.rock(a, (s * st.uniform(1.0, 1.2), s * st.uniform(.86, .98), s * st.uniform(.92, 1.1)), tone(rgb("#8a8278") * (.90 + .20 * st.random()), .05), sub=2, cuts=10, rough=.20, rot=ry(st.uniform(0, 360)))
        with Loose(M, names + "_scree", (0, 0, 0), (0, 1, 0), "show", gear=gear, at=.45):                            # gravel and splinters that stay on the road
            for i in range(34): a = r.uniform(0, 1); x, zz = np.interp(a, [0, 1], [r.uniform(-.9, .9), r.uniform(1.0, 3.3)]), np.interp(a, [0, 1], [.35, r.uniform(-.2, 2.9)]); s = r.uniform(.07, .22); M.rock((x, .03 + s * .25, zz), (s * 1.3, s * .8, s), tone(rgb("#8a8278"), .12), sub=1, cuts=5, shadow=False)
            for x, zz, s in ((1.12, 1.18, .46), (1.16, 2.22, .42), (1.96, 1.52, .44), (2.04, 2.86, .50), (2.90, 1.32, .42), (2.92, 2.76, .46), (1.18, -.10, .38), (2.98, .08, .40), (2.10, .48, .42), (1.10, 2.90, .34)): M.rock((x, s * .32, zz), (s * 1.25, s * .85, s), tone(rgb("#857d73"), .10), sub=1, cuts=6)
        with Loose(M, names + "_dust", (0, 0, 0), (0, 1, 0), "dust", gear=gear):
            for i, (x, y, zz, ww, hh) in enumerate(((0, .9, .5, 3.0, 1.9), (1.3, .7, 1.6, 3.6, 1.7), (2.2, .6, 2.6, 3.2, 1.4), (.2, 1.6, -.6, 2.4, 1.4))): p = np.array([x, y, zz]); q = np.array([p - RIGHT * ww / 2 - UP * hh / 2, p + RIGHT * ww / 2 - UP * hh / 2, p + RIGHT * ww / 2 + UP * hh / 2, p - RIGHT * ww / 2 + UP * hh / 2]); M.add("bark", q, np.repeat(BACK[None], 4, 0), [[0, 1], [1, 1], [1, 0], [0, 0]], [[0, 1, 2], [0, 2, 3]], [(i * .37) % 1, ww / 8, hh / 8], 1.0, "dust", raw=True)
        M.solid(-w / 2 - .22, 0, -1.0, -w / 2, 1.6, .06) if M.at is None else [M.cast(np.array([(sx * (w / 2 + .02), y, zz) for y in (0, 1.6) for zz in (-1.0, .06)]), [[0, 1, 3], [0, 3, 2]]) for sx in (-1, 1)]
    if winch:                                                                    # two men turn it: a drum with a toothed wheel, a pawl of iron
        with Put(M, (xm + w / 2 + .50, hi, z - 1.5)): windlass(M, names + "_drum", gear, 620.0, (-.92, 2.62 - H_, 1.66))


def windlass(M, name="drum", gear="rocks", turn=620.0, lead=None, span=(0, 1), w=.80):
    """工兵の巻き上げ機: a frame bolted to the paving, a drum with rope, a great toothed wheel and spokes to push. lead = where the rope runs to."""
    for sx in (-1, 1): f = Frame((sx * (w / 2 + .06), 0, 0), (0, 0, 1)); [M.beam("wood", (sx * (w / 2 + .06), .02, z), (sx * (w / 2 + .06), .74, z * .16), .11, .12, tone(OAK, .05), up=(1, 0, 0), step=9) for z in (-.36, .36)]; M.box("wood", (sx * (w / 2 + .06), .05, 0), (.14, .11, .98), tone(OAK, .05), bevel=.015, ga=2); M.box("iron", (sx * (w / 2 + .06), .72, 0), (.13, .18, .20), IRON, bevel=.012, shadow=False)
    with Loose(M, name, (0, .70, 0), (1, 0, 0), "wind", turn=turn, span=list(span), gear=gear):
        M.lathe("wood", (-w / 2, .70, 0), [(0, .15), (.05, .15), (.05, .115), (w - .05, .115), (w - .05, .15), (w, .15)], tone(OAK * 1.1, .05), 12, rot=rz(-90), sharp=True, shadow=False); [M.lathe("straw", (-w / 2 + .10 + k * .055, .70, 0), [(0, .14), (.025, .155), (.05, .14)], tone(ROPE, .06), 11, rot=rz(-90), shadow=False) for k in range(8)]
        x = w / 2 + .20; M.lathe("iron", (x - .03, .70, 0), [(0, .30), (.06, .30), (.06, .24), (0, .24)], IRON * 1.15, 20, rot=rz(-90), cap=(False, False), sharp=True, shadow=False); [M.box("iron", (x, .70 + np.sin(a) * .325, np.cos(a) * .325), (.055, .05, .055), IRON * 1.15, rx(-np.degrees(a)), bevel=0, shadow=False) for a in np.arange(16) * np.pi / 8]; [M.box("iron", (x, .70, 0), (.04, .50, .05), IRON * 1.1, rx(q), bevel=0, shadow=False) for q in (0, 60, 120)]
        [M.beam("wood", np.array([-w / 2 - .20, .70, 0]) - np.array([0, np.sin(a), np.cos(a)]) * .44, np.array([-w / 2 - .20, .70, 0]) + np.array([0, np.sin(a), np.cos(a)]) * .44, .055, .055, tone(BOARD, .05), up=(1, 0, 0), step=9, bevel=.01) for a in (.4, .4 + np.pi / 2)]; M.lathe("iron", (-w / 2 - .30, .70, 0), [(0, .05), (w + .62, .05)], IRON, 8, rot=rz(-90), shadow=False)
    if lead is not None: rope(M, (-.1, .84, 0), lead, .03, .018)
    M.cast(np.array([(-w / 2, .1, -.3), (w / 2, .1, -.3), (w / 2, .9, 0), (-w / 2, .9, 0), (-w / 2, .1, .3), (w / 2, .1, .3)]), [[0, 1, 2], [0, 2, 3], [4, 5, 2], [4, 2, 3]], hides=False)


def pull_post(M, c=(0, 0, 0), yaw=0, h=1.25):
    """引き綱: a post with a sheave and a rope with a ring, for those who stand below."""
    with Put(M, c, yaw): M.box("trim", (0, .08, 0), (.36, .24, .36), tone(STONE, .05), bevel=.04); M.box("wood", (0, h / 2 + .1, 0), (.15, h, .15), tone(OAK, .05), bevel=.02, ga=1); M.box("wood", (.0, h + .10, .10), (.12, .12, .42), tone(OAK, .05), bevel=.015, ga=2); M.lathe("iron", (-.05, h + .02, .24), [(0, .09), (.03, .06), (.07, .06), (.10, .09)], IRON * 1.2, 11, rot=rz(-90), shadow=False); M.tube("straw", [(0, h + .02, .32), (0, .72, .33)], .018, ROPE, 5, shadow=False); a = np.linspace(0, 2 * np.pi, 11); M.tube("iron", np.stack([.075 * np.sin(a), .63 + .075 * np.cos(a), 0 * a + .33], 1), .016, IRON * 1.5, 5, shadow=False); M.box("paint", (0, h * .72, .078), (.13, .16, .012), AMBER, bevel=.004, shadow=False)


# --- machine 2: the lift ------------------------------------------------------------------------------------------------------------------------
def lift(M, x0=21.0, z0=11.0, lo=0.0, rise=2.0, gear="lift", names="lift", wheel=True, w=2.0, tag="gantry."):
    """踏み車の昇降台: a floor two paces wide hangs in a frame before the wall. A man in the tread wheel on the wall lifts it with all who stand on it; a basket of
    stones goes down as it goes up, so that one man is enough."""
    xm = x0 + w / 2; H_ = lo + rise + 2.62
    with Put(M, (xm, lo, z0)):
        T = H_ - lo; M.tag = tag; px = w / 2 + .10
        for sx in (-1, 1):
            M.box("trim", (sx * px, .10, 1.06), (.42, .34, .42), tone(STONE, .05), bevel=.045); M.box("wood", (sx * px, T / 2 + .1, 1.06), (.20, T, .20), tone(OAK, .04), bevel=.026, ga=1); M.box("wood", (sx * px, (T + rise) / 2, -.10), (.20, T - rise + .1, .20), tone(OAK, .04), bevel=.026, ga=1); M.box("trim", (sx * px, rise + .10, -.10), (.36, .30, .34), tone(STONE, .05), bevel=.04)
            M.box("wood", (sx * px, T, .48), (.20, .22, 1.62), tone(OAK, .04), bevel=.026, ga=2); M.beam("wood", (sx * px, T - .72, 1.06), (sx * px, T - .06, .46), .12, .12, tone(OAK, .05), up=(1, 0, 0), step=9); M.beam("wood", (sx * px, .55, 1.06), (sx * px, rise - .1, .06), .10, .10, tone(OAK, .05), up=(1, 0, 0), step=9) if sx > 0 else None; [M.box("iron", (sx * px, y, 1.06), (.225, .09, .225), IRON, bevel=.008, shadow=False) for y in (.6, T - .85)]
        M.box("wood", (0, T + .20, .52), (w + .95, .24, .26), tone(OAK, .04), bevel=.03); [M.box("wood", (0, T - .02, zz), (w + .40, .16, .16), tone(OAK, .05), bevel=.02) for zz in (1.06, -.10)]
        M.lathe("wood", (-.06, T + .02, .52), [(0, .26), (.03, .26), (.05, .20), (.09, .20), (.11, .26), (.14, .26)], tone(OAK * .85, .04), 16, rot=rz(-90), sharp=True); M.lathe("iron", (-.12, T + .02, .52), [(0, .06), (.28, .06)], IRON * 1.2, 8, rot=rz(-90), shadow=False); [M.box("iron", (x, T + .12, .52), (.03, .34, .16), IRON, bevel=0, shadow=False) for x in (-.13, .15)]
        M.lathe("wood", (px + .30, T + .02, .52), [(0, .20), (.03, .20), (.05, .15), (.09, .15), (.11, .20), (.14, .20)], tone(OAK * .85, .04), 14, rot=rz(-90), sharp=True) if wheel else None; M.tube("straw", [(.02, T + .29, .52), (px + .37, T + .23, .52)], .020, ROPE, 5, shadow=False); M.tag = ""
        with Loose(M, names + "_floor", (0, 0, 0), (0, 1, 0), "rise", by=(0, rise, 0), gear=gear):
            deck(M, -w / 2 + .03, w / 2 - .03, .04, .97, .05, "z", .20, base=DECK * 1.08, seed=3, thick=.06); [M.box("wood", (0, -.05, zz), (w - .06, .12, .12), tone(OAK, .05), bevel=.015) for zz in (.12, .90)]; [M.box("iron", (sx * (w / 2 - .06), .02, zz), (.11, .10, .11), IRON, bevel=.01, shadow=False) for sx in (-1, 1) for zz in (.10, .92)]
            [M.box("paint", (x, .055, zz), (w - .30, .012, .05), AMBER, bevel=0, shadow=False) for x, zz in ((0, .10), (0, .92))]; ring_ = np.array([0, 2.05, .52]); [M.tube("straw", [(sx * (w / 2 - .06), .06, zz), (sx * (w / 2 - .18), 1.42, .52 + (zz - .52) * .55), ring_], .017, ROPE, 5, shadow=False) for sx in (-1, 1) for zz in (.10, .92)]; M.box("wood", (0, 1.42, .52), (w - .22, .10, .10), tone(OAK, .05), bevel=.015); M.lathe("iron", ring_ - [0, .04, 0], [(0, .06), (.08, .06)], IRON * 1.3, 9, shadow=False); M.box("wood", (w / 2 - .05, .40, .50), (.06, .07, .86), tone(OAK, .05), bevel=.012, ga=2, shadow=False); [M.box("wood", (w / 2 - .05, .22, zz), (.07, .42, .07), tone(OAK, .05), bevel=.012, ga=1, shadow=False) for zz in (.10, .90)]
        with Loose(M, names + "_rope", (0, T, .52), (0, 1, 0), "stretch", start=float(T - 2.05), turn=float(T - 2.05 - rise), gear=gear): M.tube("straw", [(0, T - 1.0, .52), (0, T, .52)], .022, ROPE, 6, shadow=False)          # one metre of rope, drawn out by the stage
        if wheel:
            with Loose(M, names + "_stones", (0, 0, 0), (0, 1, 0), "rise", by=(0, -rise + .05, 0), gear=gear):
                c = np.array([px + .37, rise + .16, .52]); M.box("wood", c, (.52, .10, .46), tone(OAK, .05), bevel=.012); [M.box("wood", c + [x, .22, zz], (.07, .50, .07), tone(OAK, .05), bevel=.01, ga=1, shadow=False) for x in (-.23, .23) for zz in (-.20, .20)]; [M.box("wood", c + [0, y, zz], (.52, .07, .05), tone(BOARD, .06), bevel=.008, shadow=False) for y in (.16, .32) for zz in (-.21, .21)]; [M.box("wood", c + [x, y, 0], (.05, .07, .44), tone(BOARD, .06), bevel=.008, ga=2, shadow=False) for y in (.16, .32) for x in (-.24, .24)]; r = np.random.default_rng(3); [M.rock(c + np.array([r.uniform(-.13, .13), .14 + .10 * k, r.uniform(-.10, .10)]), r.uniform(.20, .30, 3), tone(STONE, .10), sub=1, cuts=5, shadow=False) for k in range(4)]; [M.tube("straw", [c + [x, .46, zz], c + [0, .92, 0]], .012, ROPE, 4, shadow=False) for x in (-.22, .22) for zz in (-.19, .19)]
            with Loose(M, names + "_line", (px + .37, T, .52), (0, 1, 0), "stretch", start=float(T - rise - 1.08), turn=float(T - 1.13), gear=gear): M.tube("straw", [(px + .37, T - 1.0, .52), (px + .37, T, .52)], .020, ROPE, 6, shadow=False)
            tread_wheel(M, (px + .42, rise + 1.02, -.62), .98, .52, names + "_wheel", gear, -560.0)
            M.tube("straw", [(px + .42, rise + 1.12, -.20), (px + .37, T + .20, .40)], .018, ROPE, 5, shadow=False)


def tread_wheel(M, c, R_=.98, w=.52, name="wheel", gear="lift", turn=-560.0):
    """踏み車: rims, spokes and treads of pine; whoever walks in it lifts ten times his weight. Its axle lies along z, its face looks south."""
    c = np.asarray(c, float); a = np.linspace(0, 2 * np.pi, 25)
    for sz in (-1, 1): [M.beam("wood", c + [sx * .72, -R_ - .03, sz * (w / 2 + .15)], c + [sx * .04, .10, sz * (w / 2 + .15)], .12, .12, tone(OAK, .05), up=(0, 0, 1), step=9) for sx in (-1, 1)]; M.box("wood", c + [0, -R_ + .02, sz * (w / 2 + .15)], (1.52, .11, .13), tone(OAK, .05), bevel=.015); M.box("iron", c + [0, .02, sz * (w / 2 + .15)], (.18, .16, .16), IRON, bevel=.012, shadow=False)
    with Loose(M, name, c, (0, 0, 1), "wind", turn=turn, gear=gear):
        for sz in (-1, 1):
            f = Frame(c + [0, 0, sz * w / 2], (1, 0, 0)); [M.plate("wood", f, np.concatenate([np.stack([np.cos(b), np.sin(b)], 1) * R_, np.stack([np.cos(b), np.sin(b)], 1)[::-1] * (R_ - .13)]), .07, tone(OAK * 1.18, .06), -.035, back=True, shadow=False) for b in (np.linspace(a[2 * k], a[2 * k + 2], 3) for k in range(12))]; [M.box("wood", f(0, 0, 0), ((R_ - .06) * 2, .075, .055), tone(OAK, .05), rz(q), bevel=.01, shadow=False) for q in (22, 82, 142)]
        [M.box("wood", c + [np.cos(b) * (R_ - .09), np.sin(b) * (R_ - .09), 0], (.16, .035, w - .04), tone(OLDWOOD, .07), rz(np.degrees(b) + 90), bevel=.005, ga=2, shadow=False) for b in np.arange(18) * np.pi / 9]; M.lathe("wood", c - [0, 0, w / 2 + .32], [(0, .10), (w + .64, .10)], tone(OAK, .05), 10, rot=rx(90), shadow=False) if False else M.tube("wood", [c - [0, 0, w / 2 + .30], c + [0, 0, w / 2 + .42]], .085, tone(OAK, .05), 9, shadow=False)
    V = np.concatenate([np.stack([c[0] + np.cos(a[:-1]) * R_, c[1] + np.sin(a[:-1]) * R_, 0 * a[:-1] + c[2]], 1), [c]]); M.cast(V, [[i, (i + 1) % 24, 24] for i in range(24)], hides=False)


# --- water ---------------------------------------------------------------------------------------------------------------------------------------------
def fall(M, x0, x1, z, top, foot, n=7, seed=0, out=.30):
    """滝: threads of water side by side over a lip of stone."""
    r = np.random.default_rng(seed + 2); e = np.linspace(x0, x1, n + 1); [JETS.append((here(M, ((a + b) / 2, top + r.uniform(-.02, .02), z + r.uniform(-.05, .03))), here(M, ((a + b) / 2 + r.uniform(-.05, .05), foot, z + out + r.uniform(-.05, .10))), (b - a) * r.uniform(.62, .85))) for a, b in zip(e[:-1], e[1:])]
