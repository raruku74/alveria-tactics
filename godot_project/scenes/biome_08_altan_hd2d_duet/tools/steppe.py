"""The large things of the steppe: banks of earth and faces of dry rock, white felt tents and the tunnels that join them, the watchtower, the beacon, the
palisade. Every function builds round its own origin or takes the place it stands at. Tents face south, where the camera is."""
import numpy as np
from goods import *


# --- banks and rock -------------------------------------------------------------------------------------------------------------------------------------
def crag(M, P, top, foot, seed=0, lean=.12, out=.42, cell=(1.05, 1.25), ds=.24, g="world", cap=.55, tint=None, tops=None, smooth=.35, shadow=True, damp=None, bench=1.7, lip=True, turf=None, kind="rock", hard=1.0):
    """段の崖: a face of rock (kind "rock") or of earth (kind "bluff") along a line of points (x, z); the rock looks to the right hand of the way the line runs. top, foot: metres, or a function of the
    metres run. Frost and rain have cut it into blocks: each has its own depth and tilt; ledges run through it, the lower ones stand further out."""
    r = np.random.default_rng(seed + 500); P = np.asarray(P, float); run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); L = run[-1]; n = max(3, int(L / ds)); s = np.linspace(0, L, n + 1); s = _jumps(top, s); n = len(s) - 1; at = lambda q: np.stack([np.interp(q, run, P[:, 0]), np.interp(q, run, P[:, 1])], -1)
    t = unit(np.array([at(s + smooth) - at(s - smooth)])[0]); nn = np.stack([-t[:, 1], t[:, 0]], 1); Y1 = np.broadcast_to(top(s) if callable(top) else float(top), s.shape); Y0 = np.broadcast_to(foot(s) if callable(foot) else float(foot), s.shape); m = max(2, int((Y1 - Y0).max() / ds)); v = np.linspace(0, 1, m + 1)[:, None]; Y = Y1[None] + (Y0 - Y1)[None] * v; S = np.repeat(s[None], m + 1, 0)
    wob = fbm(np.stack([S * .7, Y * .7, 0 * S + seed], -1), 2, 7) - .5; wo2 = fbm(np.stack([S * .6 + 9, Y * .6, 0 * S + seed], -1), 2, 8) - .5; lay = np.floor(Y / cell[1] / 1.9 + wo2 * .5) * .37; u, w = S / cell[0] + wob * .30 + lay, Y / cell[1] + wo2 * .34; iu, iw = np.floor(u).astype(int), np.floor(w).astype(int); J = r.random((8, 1009)); best = np.full(S.shape, 9.0); snd = best.copy(); who = np.zeros(S.shape, int); cu = np.zeros(S.shape); cw = cu.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1): k = ((iu + a) * 92837 + (iw + b) * 68921 + seed * 131) % 1009; pu, pw = iu + a + .12 + .76 * J[0][k], iw + b + .12 + .76 * J[1][k]; d = np.maximum(np.abs(u - pu) * 1.10, np.abs(w - pw)) * .88 + np.hypot(u - pu, w - pw) * .12; c_ = d < best; snd = np.where(c_, best, np.minimum(snd, d)); who = np.where(c_, k, who); cu = np.where(c_, u - pu, cu); cw = np.where(c_, w - pw, cw); best = np.where(c_, d, best)
    ta, tb = (J[3][who] - .5) * .95 * hard, (J[4][who] - .30) * .78 * hard; led = np.floor((Y1[None] - Y + 1.1 * (fbm(np.stack([S * .33, 0 * S, 0 * S + seed], -1), 2, 9) - .5) * bench) / bench); depth = out * (.04 + .96 * J[2][who]) + (ta * cu * cell[0] - tb * cw * cell[1]) * .80 + np.maximum(led, 0) * .20 + (fbm(np.stack([S * 2.3, Y * 2.3, 0 * S + seed], -1), 2, 11) - .5) * .05; seam = np.clip(1 - (snd - best) / .13, 0, 1); depth = depth - .07 * seam ** 2; depth = depth * np.clip((Y1[None] - Y) / .30 + (.25 if lip else 1), 0, 1); base_ = at(s); X = base_[None] + nn[None] * (depth + lean * (Y1[None] - Y))[..., None]; V = np.stack([X[..., 0], Y, X[..., 1]], -1)
    o3 = np.stack([nn[:, 0], 0 * s, nn[:, 1]], 1); r3 = np.stack([t[:, 0], 0 * s, t[:, 1]], 1); N = unit(o3[None] + UP * lean - r3[None] * (ta * .95)[..., None] + UP * (tb * .95)[..., None])
    rr = J[5][who][..., None]; base = rgb("#a2988a") if tint is None else np.asarray(tint, float); hue = np.where(rr < .5, 1.0, np.where(rr < .75, np.array([1.05, 1.0, .93]), np.array([.95, .97, 1.0]))); T = base * hue * (.80 + .36 * J[6][who])[..., None] * (1 - .42 * seam ** 1.5)[..., None] * (.90 + .22 * fbm(np.stack([S * .5, Y * .22, 0 * S], -1), 2, 13))[..., None]
    if damp is not None: T = T * (1 - .38 * np.clip((damp + 1.2 - Y) / 1.6, 0, 1))[..., None]                  # the river keeps its foot dark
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
        if len(SF): M.add(kind, SV, unit(SN), lay(SV, axis(SN)), SF, np.clip(np.tile(Tw[:, hi], (3, 1)) * .92, 0, 1), 0.0, g, shadow=False)
    used, inv = np.unique(F, return_inverse=True); M.add(kind, V2[used], N2[used], UV[used], inv.reshape(-1, 3), np.clip(T[used], 0, 1), 0.0, g, shadow=False); V = V.reshape(-1, c, 3)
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


def soft_line(P, n=2):
    P = np.asarray(P, float)
    for _ in range(n): q = np.stack([P[:-1] * .75 + P[1:] * .25, P[:-1] * .25 + P[1:] * .75], 1).reshape(-1, 2); P = np.concatenate([P[:1], q[1:-1], P[-1:]])
    return P


BANK = dict(lean=.30, out=.16, cell=(.80, .62), ds=.17, kind="bluff", tint=rgb("#a08c6c"), hard=.55)                      # 土の段: earth, with stones and roots in it
ROCK = dict(lean=.12, out=.40, cell=(1.0, .80), ds=.20, kind="rock", tint=rgb("#a2988a"), hard=.9)                        # 乾いた岩


def tor(M, P, top, foot, seed=0, **k):
    """岩丘: a closed ring of rock with a worn top; P runs so that the rock looks outwards to its right hand."""
    q = {**ROCK, **k}; P = soft_line(np.concatenate([P, P[:1]]), 2); run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); crag(M, np.concatenate([P, P[1:][run[1:] < 1.5 * q["cell"][0]]]), top, foot, seed, **q); c = P.mean(0); n = len(P); Y = np.broadcast_to(top, n) if not callable(top) else np.full(n, float(np.mean(top(np.linspace(0, 5, 9)))))
    V = np.concatenate([np.stack([P[:, 0], Y - .02, P[:, 1]], 1), np.stack([c[0] + (P[:, 0] - c[0]) * .5, Y + .16, c[1] + (P[:, 1] - c[1]) * .5], 1), [[c[0], Y.mean() + .20, c[1]]]]); i = np.arange(n - 1); F = np.concatenate([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1), np.stack([i + n, i + n + 1, 0 * i + 2 * n], 1)]); M.add(q["kind"], V, np.repeat(UP[None], len(V), 0), V[:, [0, 2]], F, q["tint"] * 1.02, 0.0, shadow=None)


# --- tents -----------------------------------------------------------------------------------------------------------------------------------------------
class Felt:
    """The skin of a round tent: a = angle from south, towards east; the wall from 0 to `wall`, the roof from its rim (q = 0) to the crown (q = 1)."""
    def __init__(self, c, r, wall, rise, crown=.17): self.c, self.r, self.wall, self.rise, self.k = np.asarray(c, float), r, wall, rise, crown
    def dir(self, a): a = np.asarray(a, float); return np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
    def side(self, a, y, d=0.0): a, y, d = np.broadcast_arrays(np.asarray(a, float), np.asarray(y, float), np.asarray(d, float)); t = y / self.wall; r = self.r + .045 * np.sin(np.pi * np.clip(t, 0, 1)) - .05 * t + d; return self.c + self.dir(a) * r[..., None] + y[..., None] * UP
    def roof(self, a, q, d=0.0):
        a, q, d = np.broadcast_arrays(np.asarray(a, float), np.asarray(q, float), np.asarray(d, float)); e = self.r + .11; r = e + (self.r * self.k - e) * q; y = self.wall - .06 + self.rise * (1 - (1 - q) ** 1.16); sl = np.arctan2(self.rise, e - self.r * self.k); return self.c + self.dir(a) * (r + np.sin(sl) * d)[..., None] + (y + np.cos(sl) * d)[..., None] * UP
    def up(self, a): sl = np.arctan2(self.rise, self.r * (1 - self.k)); return unit(self.dir(a) * np.sin(sl) + UP * np.cos(sl))


SCROLL = None
def scroll():
    """A cloud scroll as the felt workers cut it: two hooks that turn towards each other, half a metre wide. Shapes of points (x, y)."""
    global SCROLL
    if SCROLL is None:
        t = np.linspace(0, 1, 15); ang = np.pi * .5 - t * np.pi * 1.45; rad = .27 - .13 * t; mid = np.stack([.235 + np.cos(ang) * rad * .95, .02 + np.sin(ang) * rad], 1); mid = np.concatenate([[(0, .30)], mid]); d = np.gradient(mid, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); n = np.stack([-d[:, 1], d[:, 0]], 1); w = np.interp(np.linspace(0, 1, len(mid)), [0, .3, .9, 1], [.050, .058, .052, .012])[:, None]; h = np.concatenate([mid + n * w, (mid - n * w)[::-1]]); SCROLL = [h, h * [-1, 1], np.array([(0, .46), (.085, .32), (0, .18), (-.085, .32)]), np.array([(0, -.02), (.06, -.13), (0, -.26), (-.06, -.13)])]
    return SCROLL


def wrap(M, F, P, a0, q0, s, tint, d=.018, g=None):
    """Lays a flat shape on the roof of a tent: x runs round it, y up to the crown."""
    P = np.asarray(P, float) * s; f = ears(P); m = F.r * (1 - (1 - F.k) * q0); L = np.hypot(F.rise, F.r * (1 - F.k)); V = np.concatenate([P[f].reshape(-1, 2)]); i = np.arange(len(V)).reshape(-1, 3); T, U2 = np.ones((len(V), 3)), V.copy(); _, _, V, _, _, i = refine(np.zeros((len(V), 3)) + np.c_[V, 0 * V[:, 0]], np.repeat(UP[None], len(V), 0), V, T, np.zeros(len(V)), i, .16 * max(s, .5)); q = q0 + V[:, 1] / L; a = a0 + V[:, 0] / (F.r * (1 - (1 - F.k) * q)); M.add("fabric", F.roof(a, q, d), F.up(a), V, i, tint, 0.0, g, exact=True, shadow=False)


def ger(M, c, r=1.5, wall=1.42, rise=None, seed=0, name="", door=0.0, trim=SKYBLUE, rich=0, glow=.55, g="world", smoke=False, back=False, flap=None, door_w=None):
    """白フェルトのゲル: a lattice wall under felt, roof poles that show through, a crown of bent wood, ropes of horsehair, a painted door. rich: 0 plain,
    1 a band of woven pattern, 2 scrolls of blue and gold on the roof as well. door: degrees from south, towards east; None = no door seen."""
    was = M.tag; M.tag = name + "." if name else was; rise = r * .60 + .22 if rise is None else rise; F = Felt(c, r, wall, rise); R0 = np.random.default_rng(seed + 400); near_ = g == "world"; n = (44 if r > 1.9 else 32) if near_ else 14; c = F.c
    span = np.radians((-100, 78)) if not back else (-np.pi, np.pi); a = np.linspace(*span, n + 1); o = R0.uniform(0, 90)                        # the far side is never seen
    t = np.linspace(0, 1, 6 if near_ else 2); A, Tq = np.meshgrid(a, t); w_ = (fbm(np.stack([np.sin(A) * 2.2 * r + o, Tq * 1.6, np.cos(A) * 2.2 * r], -1), 2, 7) - .5) * .10 * near_; fold = .016 * np.sin(A * r * 9 + 2.0 * Tq) * np.sin(np.pi * Tq) * near_; P = F.side(A, Tq * wall, w_ + fold); tint = FELT * (1 - .10 * (1 - Tq) ** 3)[..., None] * (.965 + .07 * fbm(np.stack([A * 2 + o, Tq * 2, 0 * A], -1), 2, 9))[..., None] * np.array([1, .99 + .0 * r, .97])
    gl = np.interp(Tq, [0, .15, .55, 1], [.25, .8, 1.0, .75]) * glow; M.sheet("felt", P, tint, gl, g, shadow=False)
    q = np.linspace(0, 1, 9 if near_ else 3); A, Q = np.meshgrid(a, q); ribs = (.022 * np.abs(np.cos(A * (14 if r > 1.9 else 10))) + (fbm(np.stack([np.sin(A) * 2 * r + o, Q * 2, np.cos(A) * 2 * r], -1), 2, 17) - .5) * .05) * near_ * np.sin(np.pi * np.clip(Q * .9 + .06, 0, 1)); P = F.roof(A, Q, ribs); tint = FELT * (1.0 - .05 * (1 - Q) ** 4 - .08 * Q ** 6)[..., None] * (.965 + .07 * fbm(np.stack([A * 2 + o, Q * 3 + 5, 0 * A], -1), 2, 19))[..., None]; M.sheet("felt", P, tint, glow * np.interp(Q, [0, .2, 1], [.35, .55, .95]), g, shadow=False)
    hang = .17 if not rich else .25; A2, H2 = np.meshgrid(a, [0, .5, 1]); jag = (.5 + .5 * np.cos(A2 * r * 12)) * .035 * (H2 > .9) if rich < 2 else 0; e = F.c + F.dir(A2) * (r + .115 + .012 * H2)[..., None] + (wall - .06 - H2 * hang + jag)[..., None] * UP; uv = np.stack([A2 * (r + .11), H2 * .25], -1)
    M.sheet("weave" if rich and near_ else "felt", e, WHITE if rich else FELT * .93, 0.15 * glow, g, flip=True, uv=uv + [0, 0 if trim is SKYBLUE else .75] if rich else None, exact=bool(rich), shadow=False)          # the roof felt hangs over the wall
    if near_:
        m = int(n * .8); ab = np.linspace(*span, m)
        for y, k in ((wall * .30, 1), (wall * .56, 1), (wall * .80, 1)): [M.tube("hair", F.side(ab, y + o_ + .010 * np.sin(ab * 9 + k), .052), .013, HAIR * 1.25, 4, shadow=False) for o_ in (-.018, .018)]
        M.sheet("felt", np.stack([F.side(a, 0 * a - .03, .05), F.side(a, 0 * a + .13, .045)])[::-1], DUSTY * .82, 0.0, g, flip=True, shadow=False)                       # a strip of old felt keeps the wind out at the foot
        k = 12 if r > 1.9 else 8; step = 2 * np.pi / k
        for i in range(k):
            for s in (-1, 1):
                a0 = i * step + step * .25; qq = np.linspace(.02, .985, 9); aa = a0 + s * step * .72 * (1 - qq); aa = (aa + np.pi) % (2 * np.pi) - np.pi
                if not back and (aa.min() < span[0] + .05 or aa.max() > span[1] - .05 or np.ptp(aa) > 2): continue
                M.tube("straw", F.roof(aa, qq, .036), .011, ROPE * .92, 4, shadow=False)
        M.tube("straw", F.roof(ab, .07 + 0 * ab, .034), .014, ROPE * .9, 5, shadow=False); M.tube("straw", F.roof(ab, .62 + 0 * ab, .036), .012, ROPE * .9, 5, shadow=False)
    if rich > 1:
        sc = scroll(); m = max(6, int(round(2 * np.pi * r * .72 / 1.30)))
        for i in range(m):
            a0 = (i * 2 * np.pi / m + np.pi) % (2 * np.pi) - np.pi
            if back or span[0] + .25 < a0 < span[1] - .2: [wrap(M, F, p, a0, .27, 1.02, (trim, trim, GOLD, RUSSET)[j], .020 + .002 * j) for j, p in enumerate(sc)]
        M.sheet("weave", F.roof(np.stack([a, a]), np.array([[.90], [.985]]), .030), WHITE, glow * .4, g, uv=np.stack(np.broadcast_arrays(np.stack([a, a]) * r * .3, np.array([[0], [.25]])), -1), exact=True, shadow=False)
    elif rich: M.sheet("fabric", F.roof(np.stack([a, a]), np.array([[.80], [.86]]), .030), trim, 0.0, g, shadow=False)
    top = F.c + UP * (wall - .06 + rise); cr = r * F.k                            # the crown: a hoop, bent bars, a flap of felt drawn half over it
    M.lathe("wood", top - UP * .02, [(0, cr + .03), (.06, cr + .05), (.11, cr + .03), (.11, cr - .03)], tone(RUSSET if rich else OAK, .05), 18 if near_ else 8, g=g, cap=(False, False), shadow=False); M.lathe("glow", top + UP * .03, [(0, cr), (.004, .01)], rgb("#ffc27a"), 12, mask=glow * .9, g=g, cap=(False, False), shadow=False)
    if near_:
        for b in np.arange(4) * np.pi / 4 + .2: u = np.linspace(-1, 1, 7); M.tube("wood", top + np.outer(u * cr, [np.cos(b), 0, np.sin(b)]) + np.outer(.10 + .16 * (1 - u ** 2) * (cr / .3) ** .5, UP), .017, tone(OAK, .06), 5, shadow=False)
        fl = (R0.uniform(-.6, .4) if flap is None else flap); u, v = np.meshgrid(np.linspace(-1, 1, 6), np.linspace(-1, 0.12, 5)); ca, sa = np.cos(fl), np.sin(fl); X, Z = (u * ca - v * sa) * cr * 1.25, (u * sa + v * ca) * cr * 1.25; rr = np.hypot(X, Z) / cr; M.sheet("felt", top + np.stack([X, .14 + .17 * np.clip(1 - rr ** 2, -1.4, 1) * (cr / .3) ** .5, Z], -1), FELT * .95, glow * .3, g, flip=False, double=True, shadow=False)
        if smoke: p = top + np.array([cr * .35, 0, cr * .3]); M.tube("iron", [p - UP * .1, p + UP * .50], .045, IRON, 8); M.lathe("iron", p + UP * .50, [(0, .07), (.05, .07), (.09, .02)], IRON, 8, shadow=False); SMOKES.append((here(M, p + UP * .58), .62 + .12 * r))
    if door is not None:
        a0 = np.radians(door); dw = door_w or (.86 if r < 2 else 1.04); dh = min(wall - .05, 1.34) if r < 2 else 1.46; out = F.dir(a0); right = np.cross(UP, out); fr = Frame(F.c + out * (np.sqrt(max(r * r - (dw / 2) ** 2, .1)) + .07), right); tt = trim if rich else RUSSET
        M.box("wood", fr(0, dh / 2, -.10), (dw + .30, dh + .18, .22), tone(OAK * .9, .04), fr.m, bevel=.02, g=g, shadow=False)
        if near_:
            M.box("paint", fr(0, dh / 2 + .01, .030), (dw, dh - .02, .05), tone(tt, .03), fr.m, bevel=.01, shadow=False); [M.box("paint", fr(s * dw * .25, dh * y, .062), (dw * .40, dh * hh, .02), tone(tt * 1.16, .03), fr.m, bevel=.008, shadow=False) for s in (-1, 1) for y, hh in ((.27, .40), (.74, .38))]; M.box("wood", fr(0, dh / 2, .062), (.018, dh - .04, .03), OAK * .5, fr.m, bevel=0, shadow=False)
            sc = scroll(); [M.plate("gold", fr, p * .42 * s_ + [s * dw * .25, dh * y], .010, GOLD, .072, exact=True, shadow=False) for s in (-1, 1) for y, s_ in ((.735, 1), (.27, 1)) for p in sc[:3]]; [M.box("paint", fr(s * (dw / 2 + .085), dh / 2, .035), (.10, dh + .06, .10), tone(GOLD * .95, .04), fr.m, bevel=.014, shadow=False) for s in (-1, 1)]; M.box("paint", fr(0, dh + .075, .05), (dw + .34, .13, .14), tone(RUSSET if tt is not RUSSET else GOLD, .04), fr.m, bevel=.016, shadow=False); [M.lathe("gold", fr(s * .07, dh * .50, .075), [(0, .022), (.02, .028), (.045, .012)], BRASS, 7, rot=fr.m @ rx(90), shadow=False) for s in (-1, 1)]
            M.lathe("felt", fr(-dw / 2 - .05, dh + .19, .10), [(0, .065), (dw + .10, .065)], tone(FELT * .96, .03), 9, rot=fr.m @ rz(-90), shadow=False); [M.tube("hair", [fr(x, dh + .27, .10), fr(x, dh + .19, .175), fr(x, dh + .11, .10)], .010, HAIR, 4, shadow=False) for x in (-dw * .32, dw * .32)]; M.box("wood", fr(0, .02, .16), (dw + .22, .10, .26), tone(OLDWOOD, .05), fr.m, bevel=.015, shadow=False)          # the felt of the door, rolled up; the sill
        if glow and near_:
            for s in (-1, 1) if r > 1.9 else (1,): p = fr(s * (dw / 2 + .30), dh * .92, .20); M.tube("iron", [fr(s * (dw / 2 + .12), dh * .98, .02), fr(s * (dw / 2 + .24), dh * 1.06, .14), p + UP * .12], .010, IRON, 4, shadow=False); M.lathe("glow", p - UP * .09, [(0, .035), (.03, .062), (.13, .062), (.16, .035)], rgb("#ffd08a"), 8, mask=1.0, shadow=False); [M.lathe("gold", p + UP * y, [(0, .05), (.02, .05)], BRASS, 8, shadow=False) for y in (-.105, .07)]; lamp(here(M, p + out * .06), 1.15 if r < 2 else 1.5, 4.6, .075)
    m = 14; b = np.arange(m) * 2 * np.pi / m; ring = lambda R_, y: np.stack([np.sin(b) * R_, 0 * b + y, np.cos(b) * R_], 1); V = np.concatenate([ring(r, 0), ring(r + .10, wall - .06), ring(r * .17, wall + rise - .06), [[0, wall + rise + .1, 0]]]) + F.c; f = [q for k in (0, 1) for j in range(m) for q in ([k * m + j, k * m + (j + 1) % m, (k + 1) * m + (j + 1) % m], [k * m + j, (k + 1) * m + (j + 1) % m, (k + 1) * m + j])] + [[2 * m + j, 2 * m + (j + 1) % m, 3 * m] for j in range(m)]; M.cast(V, f, "shade" if near_ else "shadefar"); M.tag = was; return F


def passage(M, a, b, w=.50, h=1.22, name="", trim=SKYBLUE, seed=0, glow=.4):
    """渡り廊下: hoops of willow under felt that join two tents."""
    was = M.tag; M.tag = name + "." if name else was; a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(3, int(L / .28)); t = np.linspace(0, 1, n + 1); d = (b - a) / L; s = np.cross(d, UP); q = np.linspace(-np.pi / 2 - .0, np.pi / 2, 13); prof = np.stack([np.sin(q) * w, np.where(np.abs(np.sin(q)) > .98, 0, 1) * (h - .5 * w) * 0 + (h - w * .8) * (np.cos(q) > .01) + np.cos(q) * w * .8], 1); prof = np.concatenate([[(-w, 0)], [(-w, h - w * .8)], prof[1:-1], [(w, h - w * .8)], [(w, 0)]])
    P = np.stack([a + d * L * k + np.outer(prof[:, 0] * (1 + .03 * np.cos(k * n * np.pi)), s) + np.outer(prof[:, 1] * (1 + .02 * np.cos(k * n * np.pi)), UP) for k in t]); f = np.cross(P[0, 7] - P[0, 6], P[1, 6] - P[0, 6])[1]; M.sheet("felt", P, FELT * .97, glow, flip=f < 0, shadow=False); [M.tube("straw", a + d * L * k + np.outer(prof[:, 0], s) * 1.03 + np.outer(prof[:, 1], UP) * 1.02, .016, ROPE, 5, shadow=False) for k in t[1:-1:1]]
    V = np.concatenate([P[0], P[-1]]); m = len(prof); M.cast(V, [q for j in range(m - 1) for q in ([j, j + 1, m + j + 1], [j, m + j + 1, m + j])]); M.tag = was


def awning(M, c, w=2.6, d=1.5, h=1.55, seed=0, tint=None, name=""):
    """日よけ: a cloth of felt on four poles, tied down with ropes; its front edge carries the woven band."""
    with Put(M, c, 0):
        was = M.tag; M.tag = name + "." if name else was; u, v = np.meshgrid(np.linspace(-.5, .5, 9), np.linspace(0, 1, 6)); Y = h + .22 * (1 - v) + .10 * np.cos(u * np.pi) * np.sin(v * np.pi) * -1 + .06 * np.cos(u * 4 * np.pi) * v; M.sheet("fabric", np.stack([u * w, Y, -d + v * d], -1), (WHITE if tint is None else tint), .25 * v * (1 - np.abs(2 * u)), flip=False, double=True); x = np.linspace(-.5, .5, 9); M.sheet("weave", np.stack([np.stack([x * w, h + .06 * np.cos(x * 4 * np.pi), 0 * x + .01], 1), np.stack([x * w, h - .22 + .06 * np.cos(x * 4 * np.pi), 0 * x + .02], 1)]), WHITE, 0.0, flip=True, double=True, uv=np.stack(np.broadcast_arrays(x[None] * w, np.array([[0], [.25]])), -1), exact=True, shadow=False); M.tag = was
        for x in (-w / 2 + .05, w / 2 - .05): pole(M, (x, 0, 0), h + .14, .030); pole(M, (x, 0, -d + .05), h + .34, .030); rope(M, (x, h + .05, 0), (x * 1.22, .03, .55), .02, .010); M.tube("wood", [(x * 1.22, .14, .55), (x * 1.20, -.06, .52)], .024, tone(OAK, .05), 5, shadow=False)


# --- towers and defences -----------------------------------------------------------------------------------------------------------------------------------
def watchtower(M, c, h=3.3, w=1.7, seed=0, name="tower", flag_=True):
    """見張り櫓: four leaning posts lashed with rope, a deck breast-high, a roof of felt; from here one sees riders half a day away."""
    was = M.tag; c = np.asarray(c, float)
    with Put(M, c, 0):
        M.tag = name + "." if name else was; lo, hi = w / 2 + .10, w / 2 - .20; cor = [(sx, sz) for sx in (-1, 1) for sz in (-1, 1)]; at_ = lambda sx, sz, y: np.array([sx * (lo + (hi - lo) * y / h), y, sz * (lo + (hi - lo) * y / h)])
        for sx, sz in cor: M.tube("bark", [at_(sx, sz, -.1), at_(sx, sz, h * .5), at_(sx, sz, h + .1)], [.100, .088, .078], tone(rgb("#8c7156"), .06), 8)
        for y0, y1 in ((.15, h * .48), (h * .50, h * .96)):
            for (a, b) in (((-1, 1), (1, 1)), ((-1, -1), (-1, 1)), ((1, -1), (1, 1)), ((-1, -1), (1, -1))): M.tube("bark", [at_(*a, y0), at_(*b, y1)], .042, tone(rgb("#8c7156"), .08), 6, shadow=False); M.tube("bark", [at_(*b, y0), at_(*a, y1)], .042, tone(rgb("#8c7156"), .08), 6, shadow=False)
        for y in (h * .49,): [M.tube("bark", [at_(*a, y) * [1.08, 1, 1.08], at_(*b, y) * [1.08, 1, 1.08]], .050, tone(rgb("#8c7156"), .06), 6, shadow=False) for a, b in (((-1, 1), (1, 1)), ((-1, -1), (-1, 1)))]
        for sx, sz in cor: [M.tube("straw", [at_(sx, sz, y) + np.array([np.cos(q) * .11, .018 * np.sin(q * 2), np.sin(q) * .11]) for q in np.linspace(0, 6.283, 9)], .020, ROPE, 5, shadow=False) for y in (h * .49 - .04, h * .49 + .03, h - .10)]
        D = w + .34; [M.box("wood", (0, h - .02, z), (D, .11, .12), tone(OAK, .05), bevel=.012) for z in (-D / 2 + .1, D / 2 - .1)]; n = 10; [M.box("wood", ((i - (n - 1) / 2) * D / n, h + .06, 0), (D / n - .014, .05, D), tone(BOARD, .10), bevel=.006, ga=2, shadow=False) for i in range(n)]; M.cast(_S * [D / 2, .05, D / 2] + [0, h + .05, 0], _CUBE)
        R_ = D / 2 - .06; T = h + 1.72
        for sx, sz in cor: M.tube("wood", [(sx * R_, h, sz * R_), (sx * R_ * .96, T, sz * R_ * .96)], .048, tone(OAK, .05), 7)
        for y, k in ((h + .36, .036), (h + .68, .040)): [M.tube("wood", [np.array(a) * R_ + UP * y, np.array(b) * R_ + UP * y], k, tone(OLDWOOD, .06), 6, shadow=False) for a, b in (((-1, 0, 1), (1, 0, 1)), ((-1, 0, -1), (-1, 0, 1)), ((1, 0, -1), (1, 0, 1)))]
        fr = south(0, h + .10, R_ + .03); [M.sheet("felt", np.stack([f_(x, 0 * x + .56, .0 + .02 * np.sin(x * 11)), f_(x, 0 * x + .02, .03 + .02 * np.sin(x * 9))]), FELT * .96, .12, flip=True, double=True, shadow=False) for f_, x in ((fr, np.linspace(-R_, R_, 9)), (west(-R_ - .03, h + .10, 0), np.linspace(-R_, R_, 9)))]; [M.sheet("weave", np.stack([f_(x, 0 * x + .60, .035), f_(x, 0 * x + .36, .045)]), WHITE, 0.0, flip=True, uv=np.stack(np.broadcast_arrays(x[None], np.array([[0], [.25]])), -1), exact=True, shadow=False) for f_, x in ((fr, np.linspace(-R_, R_, 5)), (west(-R_ - .03, h + .10, 0), np.linspace(-R_, R_, 5)))]
        q = np.linspace(0, 1, 6); e = R_ + .30; L_ = np.array([(-e, e), (e, e), (e, -e), (-e, -e), (-e, e)])                    # the roof: a low tent of felt
        for k in range(4):
            p0, p1 = L_[k], L_[k + 1]; u = np.linspace(0, 1, 7); E_ = p0 + (p1 - p0) * u[:, None]; P = np.stack([np.stack([E_[:, 0] * (1 - v), T - .10 + .92 * v ** .86 - .10 * np.sin(np.pi * u) * (1 - v) * 0 - .07 * np.sin(np.pi * v), E_[:, 1] * (1 - v)], 1) for v in q * .93]); M.sheet("felt", P, (.94 + .05 * q[:, None, None]) * np.ones((6, 7, 1)) * FELT, .15, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, shadow=False)
            if k in (0, 3): E2 = np.stack([E_[:, 0], 0 * u + T - .10, E_[:, 1]], 1); w_ = WHITE; M.sheet("weave", np.stack([E2, E2 - UP * .22]), w_, 0.0, flip=np.cross(E2[1] - E2[0], -UP) @ np.array([E_[3, 0], 0, E_[3, 1]]) < 0 if False else k == 0, double=True, uv=np.stack(np.broadcast_arrays(u[None] * 2 * e, np.array([[0], [.25]])), -1), exact=True, shadow=False)
        V = np.array([[-e, T - .1, -e], [e, T - .1, -e], [e, T - .1, e], [-e, T - .1, e], [0, T + .85, 0]]); M.cast(V, [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4], [0, 1, 2], [0, 2, 3]]); M.lathe("gold", (0, T + .76, 0), [(0, .07), (.06, .10), (.12, .05), (.18, .07), (.40, .004)], BRASS, 8)
        M.tag = was
        x = -lo - .16; n = int((h + .5) / .30); [M.tube("wood", [(x - .30, -.05, z + .42), (x + .24, h + .62, z * .9 + .30)], .036, tone(OAK, .06), 6) for z in (-.24, .24)]; [M.tube("wood", [(x - .30 + .54 * (i + .6) / (n + .8), .30 * (i + .6), .42 - .12 * (i + .6) / (n + .8) - .29), (x - .30 + .54 * (i + .6) / (n + .8), .30 * (i + .6), .42 - .12 * (i + .6) / (n + .8) + .29)], .022, tone(OLDWOOD, .08), 5, shadow=False) for i in range(n)]
        p = np.array([-R_ + .20, h + 1.30, R_ - .16]); M.tube("iron", [p + UP * .30, p + UP * .12], .008, IRON, 4, shadow=False); M.lathe("glow", p - UP * .09, [(0, .04), (.03, .072), (.16, .072), (.19, .04)], rgb("#ffd08a"), 8, mask=1.1, shadow=False); M.lathe("iron", p + UP * .09, [(0, .085), (.06, .02)], IRON, 8, shadow=False); lamp(here(M, p), 1.8, 6.5, .09); M.tube("hair", [(R_ * .2, h + .62, R_ + .10), (R_ * .2 + .10, h + .50, R_ + .14), (R_ * .2 + .26, h + .52, R_ + .12)], [.02, .045, .07], tone(HAIR * 1.3, .05), 7, shadow=False)
    if flag_: flag_top(M, c + [0, h + 2.45, 0], 1.25, 1.35, .74, SKYBLUE, 0, seed + 3)


def flag_top(M, p, h, L, w, tint, design, seed): p = np.asarray(p, float); M.tube("wood", [p, p + UP * h], [.024, .018], tone(OAK, .05), 6); M.lathe("gold", p + UP * h, [(0, .02), (.03, .035), (.18, .002)], BRASS, 6, shadow=False); cloth(M, p + UP * (h - .04), L, w, tint, design, seed * .29 % 1)


def beacon(M, c, h=1.25, seed=0, name="", lit=False):
    """のろし台: a drum of dry stone, dung and wet straw stacked on it, a windbreak; its smoke is seen from one camp to the next."""
    was = M.tag; c = np.asarray(c, float); r = np.random.default_rng(seed + 31)
    with Put(M, c, 0):
        M.tag = name + "." if name else was; n = 6
        for k in range(n): y = h * (k + .5) / n; R_ = .86 - .12 * k / n; m = 15; [M.rock((np.sin(a) * R_, y, np.cos(a) * R_), (r.uniform(.34, .46), h / n * 1.32, r.uniform(.26, .36)), tone((STONE, WARMSTONE)[int(r.random() < .35)], .11), sub=1, cuts=6, rot=ry(np.degrees(a)), shadow=False) for a in np.arange(m) * 2 * np.pi / m + k * .21 + r.uniform(-.05, .05, m)]
        M.lathe("rock", (0, 0, 0), [(0, .80), (h * .98, .70)], STONE * .5, 12, cap=(False, True)); [M.rock((np.sin(a) * .62, h + .07, np.cos(a) * .62), r.uniform(.24, .34, 3) * [1, .7, 1], tone(WARMSTONE, .1), sub=1, cuts=6, shadow=False) for a in np.arange(9) * .698]; M.tag = was
        for i in range(12): a = i * .5236; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("bark", [d * .40 + UP * (h + .02), d * .05 + UP * (h + .92 + .05 * (i % 3))], [.042, .030], tone(rgb("#7c6650"), .12), 6, shadow=False)
        V, F_ = cone((0, h, 0), [(0, .42), (.5, .24), (.85, .07)], 9); M.add("hay", V * [.86, 1, .86] + [0, 0, 0], unit(V * [1, 0, 1] + [0, .1, 0]), V[:, [0, 1]], F_, rgb("#b59c62"), shadow=None); M.tube("straw", [(np.cos(q) * .28, h + .42, np.sin(q) * .28) for q in np.linspace(0, 6.283, 13)], .020, ROPE, 5, shadow=False)
    if lit: p = here(M, c + UP * (h + .7)); FLAMES.append((p, .8)); lamp(p + UP * .3, 2.6, 7.0, .2); SMOKES.append((p + UP * .7, 2.6))


def palisade(M, a, b, h=1.25, seed=0, state=("show", "hide"), gear="fence", names=("pales", "stumps"), corner=False):
    """馬防柵: sharpened logs that lean towards the enemy, brushwood woven between them. It stands, and what the fire leaves of it, as two loose pieces."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); d = (b - a) / L; out = np.cross(d, UP); n = int(round(L / .25)); r = np.random.default_rng(seed + 17); wob = r.uniform(-.03, .03, (n, 2)); hh = h * r.uniform(.88, 1.10, n); rad = r.uniform(.060, .082, n); log = rgb("#a48a69")
    def standing():
        for i in range(n):
            p = a + d * (i + .5) * L / n + out * wob[i, 0]; tip = p + UP * hh[i] + out * (.34 + wob[i, 1]); q = p + (tip - p) * .84; M.tube("bark", [p - UP * .15 - out * .05, (p + q) / 2, q], [rad[i] * 1.06, rad[i], rad[i] * .94], tone(log, .09), 7); M.tube("wood", [q, tip], [rad[i] * .94, .006], tone(rgb("#d0b083"), .06), 7, shadow=False)
        for y, o in ((.30, .17), (.74, .29)): M.tube("bark", [a + UP * y + out * o - d * .05, (a + b) / 2 + UP * (y + .02) + out * o, b + UP * y + out * o + d * .05], [.050, .046, .042], tone(log * .92, .06), 7); [M.tube("straw", [a + d * (i + .5) * L / n + UP * (y + s * .06) + out * (o + .05 * (1 - abs(s))) for s in (-1, 0, 1)], .016, ROPE, 4, shadow=False) for i in range(1, n, 2)]
        for i in range(int(L * 5)): t = r.uniform(0, 1); p = a + d * t * L + UP * r.uniform(.10, .62) + out * r.uniform(.02, .16); e = d * r.uniform(-.5, .5) + UP * r.uniform(-.06, .22) + out * r.uniform(.0, .2); M.tube("bark", [p - e * .5, p + e * .5], [.014, .006], tone(rgb("#8a7556"), .14), 4, shadow=False)
        for t in np.arange(.5, L, 1.25): p = a + d * t; M.tube("bark", [p - out * .62 - UP * .08, p + UP * .80 + out * .20], [.052, .040], tone(log * .9, .07), 6)          # props on the camp's side
    def burnt():
        for i in range(n):
            if r.random() < .22: continue
            p = a + d * (i + .5) * L / n + out * wob[i, 0]; k = hh[i] * r.uniform(.10, .34); M.tube("bark", [p - UP * .1, p + UP * k * .6, p + UP * k + out * .05], [rad[i], rad[i] * .86, rad[i] * .30], tone(rgb("#2c2521"), .2), 6, shadow=False)
        for i in range(int(L * 2)): p = a + d * r.uniform(0, L) + out * r.uniform(-.25, .40); e = np.array([r.uniform(-.4, .4), 0, r.uniform(-.25, .25)]); M.tube("bark", [p - e * .5 + UP * .04, p + e * .5 + UP * .05], [.034, .022], tone(rgb("#332a25"), .2), 5, shadow=False)
    if gear is None: (standing if state == "up" else burnt)(); return
    with Loose(M, names[0], a, (0, 1, 0), "hide", gear=gear, at=.5): standing()
    with Loose(M, names[1], a, (0, 1, 0), "show", gear=gear, at=.5): burnt()


def stakes(M, c, w=2.0, seed=0):
    """逆茂木: three beams set with crossed points, to be carried where riders come from."""
    c = np.asarray(c, float); r = np.random.default_rng(seed)
    with Put(M, c, 0):
        M.tube("bark", [(-w / 2, .46, 0), (w / 2, .46, 0)], .075, tone(rgb("#9a8062"), .05), 8)
        for i, x in enumerate(np.linspace(-w / 2 + .12, w / 2 - .12, int(w / .24))): a = np.radians((38, -38)[i % 2] + r.uniform(-4, 4)); u = np.array([0, np.cos(a), np.sin(a)]); p = np.array([x, .46, 0]); M.tube("bark", [p - u * .58, p + u * .52], [.040, .036], tone(rgb("#a48a69"), .08), 6); M.tube("wood", [p + u * .52, p + u * .74], [.036, .004], tone(rgb("#d0b083"), .05), 6, shadow=False)


def ger_cart(M, c, yaw=0, seed=0):
    """車付きの大ゲル: a tent that is never taken down; eleven oxen draw it from pasture to pasture."""
    with Put(M, c, yaw):
        for x in (-1.0, 1.0): [wheel(M, (x, .52, z), .52, .10, 9) for z in (-1.52, 1.52)]; M.tube("wood", [(x, .52, -1.7), (x, .52, 1.7)], .065, tone(OAK, .05), 7)
        [M.box("wood", (0, .74, z), (3.9, .17, .17), tone(OAK, .05), bevel=.02) for z in (-1.0, 1.0)]; n = 16; [M.box("wood", ((i - (n - 1) / 2) * 3.7 / n, .86, 0), (3.7 / n - .015, .08, 3.3), tone(BOARD, .09), bevel=.008, ga=2, shadow=False) for i in range(n)]; M.cast(_S * [1.85, .06, 1.65] + [0, .86, 0], _CUBE, hides=False); [M.bar("wood", [(-1.9, .74, z), (-3.2, .46, z * .8), (-4.3, .10, z * .7)], .11, .12, tone(OAK, .05), bevel=.02) for z in (-.5, .5)]
        ger(M, (.15, .90, 0), 1.48, 1.18, .95, seed, "gercart", 0, SKYBLUE, 1, smoke=True)


def windbreak(M, c, w=2.4, h=.72, seed=0):
    """石の風よけ: dry stones piled in a bow, for lambs and for a fire."""
    r = np.random.default_rng(seed + 3); c = np.asarray(c, float); rows = 4
    for k in range(rows):
        m = int(w / .30); [M.rock(c + np.array([x, h * (k + .45) / rows, -.34 * (x / (w / 2)) ** 2 * -1 - .0]), (w / m * r.uniform(1.0, 1.25), h / rows * 1.35, r.uniform(.30, .40) * (1.12 - .10 * k)), tone((STONE, WARMSTONE)[int(r.random() < .4)], .11), sub=1, cuts=6, shadow=False) for x in np.linspace(-w / 2, w / 2, m) + (k % 2) * .13 - .06]
    x = np.linspace(-w / 2, w / 2, 7); z = .34 * (x / (w / 2)) ** 2; V = np.concatenate([np.stack([x, 0 * x, z], 1), np.stack([x, 0 * x + h * .92, z], 1)]) + c; M.cast(V, [q for j in range(6) for q in ([j, j + 1, j + 8], [j, j + 8, j + 7])], hides=False)


from kit import _S, _CUBE
