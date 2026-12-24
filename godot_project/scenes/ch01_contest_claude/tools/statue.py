"""The veiled goddess: robed SDF body with carved folds, both hands on a planted sword, one wing whole, one broken."""
import numpy as np
from forge import *

MARBLE = np.array([0.83, 0.80, 0.73])


def _prof(y, ys, rs):
    return np.interp(y, ys, rs)


def body(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    sway = 0.10 * np.sin(np.clip(y, 0, 4.6) * 1.15 + 0.4) - 0.04
    X = x - sway
    ys = [-.2, 0, .5, 1.5, 2.5, 3.0, 3.4, 3.9, 4.25, 4.48, 4.66, 4.9]
    rx = _prof(y, ys, [1.16, 1.12, .96, .78, .69, .59, .42, .47, .50, .36, .17, .15])
    rz = _prof(y, ys, [1.02, .98, .84, .68, .60, .50, .36, .46, .36, .27, .16, .14])
    th = np.arctan2(X / rx, z / rz)
    # deep vertical folds that gather at the waist and spread to the hem
    w = fbm(np.stack([th * 1.1 + 3, y * .55, np.zeros_like(y)], -1), 2) * 2.2
    f1 = .5 + .5 * np.cos(th * 9.0 + w * 1.4 + .25 * np.sin(y * 1.3))          # rounded pipes of cloth, never cracks
    f2 = .5 + .5 * np.cos(th * 17.0 - w * 1.7 + y * .5)
    amp = _prof(y, [0, 1.2, 2.8, 3.3, 3.8, 4.4], [.17, .12, .07, .035, .045, .02])
    fold = amp * (1.35 * f1 ** 1.3 - .55) + amp * .28 * (f2 - .5)
    # the mantle is thrown across the hips: slanting swags
    sl = y - 2.55 - .55 * np.sin(th + .7)
    swag = np.exp(-(sl / .42) ** 2)
    fold = fold * (1 - .75 * swag) + swag * (.10 + .045 * np.sin(sl * 26 + th * 2.0))
    r = np.sqrt((X / rx) ** 2 + (z / rz) ** 2)
    d = (r - 1 - fold) * np.minimum(rx, rz) * .8
    d = np.maximum(d, -y); d = np.maximum(d, y - 4.86)
    return d


HS, NECK = 1.16, np.array([.02, 4.72, .0])


def unhead(p):
    """The head is modelled at life size and enlarged about the neck: from below it would look lost."""
    return NECK + (p - NECK) / HS


def head(p):
    return head_(unhead(p)) * HS


def head_(p):
    c = np.array([.02, 5.10, .13])
    q = (p - c) @ euler(16, -6, 0)  # bowed
    face = ellipsoid(q, (0, .045, .02), (.225, .285, .255))
    face = smin(face, ellipsoid(q, (0, -.15, .06), (.135, .185, .205)), .10)      # a narrow, gentle jaw
    face = smin(face, capsule(q, (0, .07, .26), (0, -.07, .305), .030, .045), .05)
    for s in (-1, 1):
        face = smax(face, -(np.linalg.norm(q - np.array([s * .098, .045, .305]), axis=-1) - .072), .04)
    face = smin(face, ellipsoid(q, (0, -.165, .235), (.085, .035, .05)), .03)
    veil = ellipsoid(q, (0, .05, -.03), (.355, .43, .37))
    r = 1 + .05 * np.sin(np.arctan2(q[..., 0], q[..., 2]) * 9)
    veil = veil + .012 * (r - 1) * 20 * np.clip(.2 - q[..., 1], 0, 1)
    veil = smax(veil, -ellipsoid(q, (0, -.06, .30), (.245, .37, .24)), .04)
    hang = capsule(p, (0, 5.0, -.10), (0, 3.9, -.36), .33, .52)
    hang = hang + .03 * np.sin(p[..., 0] * 17)
    hang = np.maximum(hang, p[..., 2] - .10 - .35 * np.clip(4.7 - p[..., 1], 0, 1) * 0)
    d = smin(face, smin(veil, hang, .12), .03)
    for s in (-1, 1):                                                         # long hair in front of the shoulders
        wave = np.stack([p[..., 0] - s * .035 * np.sin(p[..., 1] * 9.0), p[..., 1], p[..., 2]], -1)
        for (x0, x1, y1, r) in ((.235, .27, 3.72, .078), (.30, .37, 3.95, .070)):
            lock = capsule(wave, (s * x0, 5.02, .17), (s * x1, y1, .50 if y1 < 3.8 else .40), r, .034)
            d = smin(d, lock + .008 * np.sin(p[..., 1] * 34 + p[..., 0] * 20), .025)
    return d


def arms(p):
    d = np.full(p.shape[:-1], 9.0)
    for s in (-1, 1):
        sh, el, ha = (s * .43, 4.20, .02), (s * .58, 3.42, .34), (s * .10, 3.16, .74)
        a = smin(capsule(p, sh, el, .150, .140), capsule(p, el, ha, .145, .085), .08)
        cuff = capsule(p, (s * .52, 3.34, .42), (s * .56, 2.35, .32), .17, .06)
        cuff = np.maximum(cuff, -(p[..., 1] - 2.25)) + .022 * np.sin(p[..., 0] * 30 + p[..., 2] * 22)
        a = smin(a, cuff, .10)
        hand = capsule(p, (s * .10, 3.16, .74), (s * -.03, 3.12, .84), .085, .06)
        d = np.minimum(d, smin(a, hand, .04))
    return d


def figure(p):
    d = smin(body(p), arms(p), .07)
    d = smin(d, head(p), .05)
    return d + .012 * (fbm(p * 5.0, 2) - .5)


def marble(p, n):
    grime = fbm(p * np.array([2.6, .7, 2.6]), 3)
    t = MARBLE * (1.0 - .13 * np.clip((grime - .48) * 4, 0, 1))[:, None]
    up = np.clip(n[:, 1], 0, 1)
    streak = np.clip((fbm(p * np.array([7, .5, 7]) + 4, 2) - .55) * 5, 0, 1) * np.clip(1 - up, 0, 1)
    t = t * (1 - .12 * streak)[:, None]
    q = (unhead(p) - HEAD) @ euler(16, -6, 0)          # the face is painted: at this size a carved lid would be lost
    x, y, front = np.abs(q[:, 0]), q[:, 1], q[:, 2] > .12
    on = front & (x < .215) & (y > -.33) & (y < .27)
    inside = (front | (q[:, 2] > -.02)) & (ellipsoid(q, (0, -.06, .30), (.262, .39, .27)) < .02) & ~on
    k = np.ones(len(p)); k[inside] = .66; k[on] = 1.14
    k[on & (x > .160)] = .97                                                                    # cheek turning away
    k[on & (np.abs(y - .085 + .35 * (x - .09) ** 2 * 6) < .016) & (x > .040) & (x < .150)] = .90    # brow
    k[on & (np.abs(y - .020 - .5 * (x - .095) ** 2 * 6) < .019) & (x > .045) & (x < .145)] = .52    # closed lids
    k[on & (x < .022) & (y > -.10) & (y < .05)] = 1.18                                             # ridge of the nose
    k[on & (np.abs(y + .112) < .012) & (x < .036)] = .88
    k[on & (np.abs(y + .180) < .015) & (x < .050)] = .70                                           # mouth
    k[on & (np.abs(y + .222) < .012) & (x < .034)] = .96
    return t * k[:, None]


HEAD = np.array([.02, 5.10, .13])


def mossy(p, n):
    m = fbm(p * 1.7 + 9, 3) + .30 * np.clip(n[:, 1], 0, 1) - .14 * p[:, 1] / 6 - .5 * np.clip(p[:, 1] - 4.1, 0, 1)
    return np.clip((m - .64) * 4, 0, 1)


def feather(F, mat, root, d, side, L, W, tint, chunk, curl=.10):
    """A stone feather: root, direction, width axis, length, width."""
    d, side = unit(d), unit(side); out = unit(np.cross(side, d))
    t = np.linspace(0, 1, 7)[:, None]; u = np.linspace(-1, 1, 5)[None]
    w = W * np.sqrt(np.clip(1 - (2 * np.clip(t, .5, 1) - 1) ** 3.2, 0, 1)) * (.55 + .45 * np.minimum(1, t * 4))
    p = np.asarray(root, float) + d * (t * L)[..., None] + side * (w * u)[..., None] + out * (-.20 * W * u ** 2 - curl * L * t ** 2)[..., None]
    shade = 1 - .16 * np.abs(u) + 0 * t
    F.grid(mat, p, np.asarray(tint)[None, None] * shade[..., None], 0.05, chunk=chunk)
    b = p - out * .035
    F.grid(mat, b, np.asarray(tint) * .85, 0.05, chunk=chunk, flip=True)


def wing(F, mat, s, keep, chunk, M=None, scale=1.0, origin=(0, 0, 0)):
    """s = side (+1 east), keep = how much of the wing is left (1 = whole)."""
    root, wrist, tip = np.array([.26, 4.05, -.30]), np.array([1.35, 5.45, -.62]), np.array([2.25, 6.05, -.55])
    sub = Forge()
    bone = lambda t: (1 - t) ** 2 * root + 2 * t * (1 - t) * (wrist + np.array([-.1, .35, 0])) + t * t * tip
    layers = [(16, 2.35, .20, 0.0), (13, 1.45, .17, .075), (12, .80, .14, .14), (11, .46, .11, .20), (12, .30, .085, .235)]
    for (n, L, W, lift) in layers:
        for i in range(n):
            t = i / (n - 1)
            if t > keep + rng.uniform(-.03, .03): continue
            a = np.radians(np.interp(t, [0, .45, .8, 1], [-97, -80, -42, 8]))
            d = np.array([np.cos(a), np.sin(a), -.10])
            l = L * np.interp(t, [0, .3, .75, 1], [.62, .85, 1.12, .92])
            if keep < 1 and t > keep - .25: l *= rng.uniform(.35, .7)
            r = bone(t) + np.array([0, .05 + (.09 if L < .35 else 0), lift])
            feather(sub, mat, r, d, np.cross(d, [0, 0, 1.0]) + np.array([0, 0, .38]), l, W * (1.0 + .15 * t), MARBLE * rng.uniform(.84, 1.02), chunk)
    ts = np.linspace(0, min(1, keep), 12)
    pts = np.array([bone(t) for t in ts]) + np.array([0, .06, .12])
    sub.tube(mat, pts, np.interp(ts, [0, .5, 1], [.17, .12, .05]), MARBLE * .95, 8, 0.1, chunk)
    for key, lst in sub.parts.items():
        for v, n, f, t, e in lst:
            v = v * np.array([s, 1, 1]); n = n * np.array([s, 1, 1])
            v = v * scale
            if M is not None: v, n = v @ M.T, n @ M.T
            F.add(mat, v + np.asarray(origin, float), n, f, t, e, chunk)


def goddess(F, at, scale, cell=.05, chunk="goddess"):
    at = np.asarray(at, float)
    sub = Forge()
    k = sub.sculpt("stone", figure, (-1.35, -.02, -1.15), (1.35, 5.85, 1.2), cell, marble, mossy)
    k += sub.sculpt("stone", lambda p: head(p) - .004, (-.70, 4.52, -.66), (.74, 5.85, .60), .021, marble, mossy)
    for v, n, f, t, e in sub.parts[("stone", None)]:
        F.add("stone", v * scale + at, n, f, t, e, chunk)
    wing(F, "stone", +1, 1.0, chunk, None, scale, at)
    wing(F, "stone", -1, .34, chunk, None, scale, at)
    # planted sword and halo in old gold
    g = (.86, .66, .30)
    F.block("gold", at + np.array([0, 1.42, .92]) * scale, np.array([.20, 2.75, .055]) * scale, (.72, .74, .74), bevel=.05, chunk=chunk)
    F.block("gold", at + np.array([0, 2.84, .92]) * scale, np.array([1.05, .12, .13]) * scale, g, bevel=.04, chunk=chunk)
    F.lathe("gold", at + np.array([0, 2.88, .92]) * scale, np.array([(0, .055), (.42, .05), (.44, .11), (.54, .12), (.60, .02)]) * scale, g, 8, chunk=chunk)
    a = np.linspace(0, 2 * np.pi, 41)
    for r, w in ((.86, .035), (.70, .018)):
        F.tube("gold", at + np.stack([np.cos(a) * r, 5.24 + np.sin(a) * r, 0 * a - .42], -1) * scale, w * scale, g, 6, chunk=chunk)
    for i in range(16):
        b = 2 * np.pi * i / 16; o = np.array([np.cos(b), np.sin(b), 0])
        F.tube("gold", at + (np.array([0, 5.24, -.42]) + o * np.array([[.86], [1.02 if i % 2 else 1.18]])) * scale, np.array([.03, .006]) * scale, g, 5, chunk=chunk)
    return k
