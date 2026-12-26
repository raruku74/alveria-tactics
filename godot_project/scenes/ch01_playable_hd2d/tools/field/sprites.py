"""Battle clips derived from the official 64 px sheets (which stay untouched): 14-frame attacks with anticipation,
smear and follow-through for the six heroes, plus idle / walk / cast clips for the sheets that do not exist yet.
Usage: python sprites.py <out dir>   -> unit_<who>_<clip>.png + units.json (then tools/pack.gd)"""
import json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "sprites"))
HIP = 45


def cells(who, name, w=64):
    im = np.array(Image.open(os.path.join(SRC, who, name)).convert("RGBA"))
    im[im[..., 3] < 128] = 0
    im[im[..., 3] >= 128, 3] = 255
    return [im[:, i * w:(i + 1) * w].copy() for i in range(im.shape[1] // w)]


def over(dst, src, dx=0, dy=0):
    h, w = src.shape[:2]
    H, W = dst.shape[:2]
    ys, xs = np.nonzero(src[..., 3])
    X, Y = xs + dx, ys + dy
    k = (X >= 0) & (X < W) & (Y >= 0) & (Y < H)
    dst[Y[k], X[k]] = src[ys[k], xs[k]]
    return dst


def pose(cell, bob=0, lean=0.0, head=0, stretch=0):
    """Rows move by whole pixels: the upper body sinks (bob), leans, the head nods; feet stay planted."""
    out = np.zeros_like(cell)
    for y in range(63, -1, -1):
        up = np.clip((HIP - y) / 26.0, 0, 1.3)
        dx = int(round(lean * up)); dy = (bob if y < HIP else 0) + (head if y < 27 else 0)
        row = np.zeros_like(cell[0])
        if dx >= 0: row[dx:] = cell[y, :64 - dx]
        else: row[:dx] = cell[y, -dx:]
        ty = y + dy
        if 0 <= ty < 64:
            m = row[:, 3] > 0
            out[ty, m] = row[m]
            if dy < 0 and y == HIP - 1:      # stretched upwards: repeat the waist row
                for k in range(ty + 1, y + 1): out[k, m] = row[m]
    return out


def sway(cell, mask, root, amp, phase, length=26.0, lift=0.0):
    """Cloth and hair: masked pixels swing around their root row, more towards the tip."""
    out = cell.copy(); out[mask] = 0
    ys, xs = np.nonzero(mask)
    t = np.clip((ys - root) / length, 0, 1)
    dx = np.rint(amp * t ** 1.2 * np.sin(phase - t * 2.4) - lift * t).astype(int)
    dy = -np.rint(np.abs(lift) * 0.55 * t ** 2).astype(int)
    moved = np.zeros_like(cell)
    for k in np.argsort(ys):
        X, Y = xs[k] + dx[k], ys[k] + dy[k]
        for ex in range(0, max(1, abs(dx[k]) // 2 + 1)):      # close the seams a shear opens
            xx = X + (ex if dx[k] < 0 else -ex)
            if 0 <= xx < 64 and 0 <= Y < 64: moved[Y, xx] = cell[ys[k], xs[k]]
    m = (moved[..., 3] > 0) & (out[..., 3] == 0)
    out[m] = moved[m]
    return out


def wide(cell, dx=0, dy=0):
    c = np.zeros((64, 128, 4), np.uint8)
    return over(c, cell, 32 + dx, dy)


STEEL = [(255, 255, 255), (206, 236, 255), (126, 190, 246), (66, 112, 196)]
EMBER = [(255, 255, 244), (255, 226, 160), (250, 160, 72), (188, 76, 40)]
JADE = [(255, 255, 255), (206, 255, 240), (110, 226, 214), (44, 134, 156)]


def crescent(c, cx, cy, r, a0, a1, thick, pal, squash=1.0, cut=0.0, back=None):
    """Pixel smear of a swung blade from angle a0 to a1 (degrees, counter-clockwise from the right). cut = tail gone."""
    Y, X = np.mgrid[0:64, 0:128]
    dx, dy = X - cx, (cy - Y) / squash
    R = np.hypot(dx, dy); A = np.degrees(np.arctan2(dy, dx))
    lo, hi = min(a0, a1), max(a0, a1)
    A = np.where(A < lo - 1, A + 360, A); A = np.where(A > lo + 360, A - 360, A)
    t = (A - a0) / (a1 - a0)
    inside = (t >= cut) & (t <= 1)
    u = np.clip((t - cut) / max(1e-3, 1 - cut), 0, 1)
    w = thick * np.sin(np.pi * np.clip(u, 0, 1) ** 1.7 * .93 + .06) ** .8
    e = (r - R) / np.maximum(w, 1e-3)
    m = inside & (e >= 0) & (e <= 1)
    tone_i = np.select([e < .20, e < .46, e < .74], [0, 1, 2], 3)
    tone_i = np.clip(tone_i + (u < .30) + (u < .12), 0, 3)
    dith = ((X + Y) % 2 == 0)
    m &= ~((u < .22) & dith) & ~((e > .80) & dith)
    if back is not None: m &= c[..., 3] == 0
    p = np.array(pal)
    c[m, :3] = p[tone_i[m]]; c[m, 3] = 255
    return c


def star(c, x, y, s, pal=STEEL):
    for d in range(-s, s + 1):
        k = 0 if abs(d) < s * .5 else 1
        for X, Y in ((x + d, y), (x, y + d)):
            if 0 <= X < 128 and 0 <= Y < 64: c[Y, X] = (*pal[k], 255)
    for d in (-1, 1):
        for e in (-1, 1):
            if s > 2 and 0 <= x + d < 128 and 0 <= y + e < 64: c[y + e, x + d] = (*pal[1], 255)
    return c


def streak(c, x0, x1, y, pal, w=1, under=False):
    for k in range(-w, w + 1):
        a = x0 + abs(k) * 7; b = x1 - abs(k) * 4
        for x in range(a, max(a, b)):
            t = (x - a) / max(1, b - a)
            if t < .3 and (x + y + k) % 2: continue
            if 0 <= x < 128 and 0 <= y + k < 64 and not (under and c[y + k, x, 3]):
                c[y + k, x] = (*pal[min(3, abs(k) + (1 if t < .55 else 0))], 255)
    return c


def dust(c, x, n, seed, spread, up):
    r = np.random.default_rng(seed)
    for i in range(n):
        X = int(x - r.random() * spread); Y = int(59 - r.random() ** 2 * up)
        col = ((214, 190, 150), (170, 140, 104))[i % 2]
        for a in range(1 + (i % 3 == 0)):
            if 0 <= X + a < 128: c[Y, X + a] = (*col, 255)
    return c


def hero_attack(who):
    f = cells(who, who + "_attack_se_4f.png")
    P = pose
    if who == "elias":
        s = lambda c: c
        fr = [wide(P(f[0], 1), -1), wide(P(f[0], 2, -1), -2), wide(P(f[1], 1, 0), -3), wide(P(f[1], 0, -1), -5), star(wide(P(f[1], 0, -2), -6), 32 + 30, 3, 3),
              dust(crescent(wide(P(f[1], 1, 3), 0), 65, 32, 33, 150, 78, 7, STEEL), 58, 5, 1, 12, 4)]
        a = wide(P(f[2], 0, 1), 8); a = crescent(a, 70, 33, 37, 122, -34, 15, STEEL, back=1); a = crescent(a, 70, 33, 38, 40, -40, 6, STEEL); fr.append(dust(a, 60, 8, 2, 20, 6))
        b = wide(P(f[2], 1, 2), 11); b = crescent(b, 72, 34, 37, 80, -44, 8, STEEL, cut=.30, back=1); fr.append(dust(b, 62, 8, 3, 26, 5))
        d = wide(P(f[2], 1, 2), 11); d = crescent(d, 72, 34, 37, 80, -48, 3, STEEL, cut=.62, back=1); fr.append(dust(d, 60, 5, 4, 28, 7))
        fr += [wide(P(f[2], 1, 1), 11), wide(P(f[2], 1, 1), 10), wide(P(f[3], 2, 1), 7), wide(P(f[3], 1), 4), wide(f[0], 1)]
        t = [.06, .07, .05, .05, .10, .035, .035, .07, .05, .06, .07, .07, .07, .06]; hit = 7
    elif who == "celia":
        fr = [wide(P(f[0], 1), -1), wide(P(f[0], 2, -1), -3), wide(P(f[1], 1, -1), -6), wide(P(f[1], 2, -2), -8), star(wide(P(f[1], 2, -2), -8), 32 + 34, 20, 3, JADE),
              dust(wide(P(f[1], 1, 3), 0), 56, 5, 1, 14, 4)]
        a = wide(P(f[2], 0, 3), 9); a = streak(a, 50, 124, 25, JADE, 3, True); a = streak(a, 86, 122, 25, JADE, 1); fr.append(dust(a, 58, 8, 2, 24, 6))
        b = wide(P(f[2], 1, 4), 14); b = streak(b, 62, 126, 26, JADE, 2, True); b = star(b, 118, 26, 5, JADE); fr.append(dust(b, 62, 8, 3, 30, 5))
        d = wide(P(f[2], 1, 4), 14); d = streak(d, 96, 126, 26, JADE, 1, True); fr.append(dust(d, 60, 4, 4, 30, 7))
        fr += [wide(P(f[2], 1, 3), 13), wide(P(f[2], 1, 2), 11), wide(P(f[3], 2, 1), 7), wide(P(f[3], 1), 3), wide(f[0], 1)]
        t = [.06, .07, .05, .06, .09, .035, .035, .07, .05, .06, .07, .07, .07, .06]; hit = 7
    elif who == "bern":
        fr = [wide(P(f[0], 1), -1), wide(P(f[0], 3, -1), -2), wide(P(f[1], 2, -1), -3), wide(P(f[1], 0, -2), -4), star(wide(P(f[1], -1, -3), -5), 32 + 19, 4, 4, EMBER),
              crescent(wide(P(f[1], 0, 3), 1), 62, 30, 32, 160, 80, 9, EMBER)]
        a = wide(P(f[2], 1, 2), 8); a = crescent(a, 68, 32, 37, 128, -38, 19, EMBER, back=1); a = crescent(a, 68, 32, 38, 30, -46, 8, EMBER); fr.append(dust(a, 66, 10, 2, 24, 7))
        b = wide(P(f[2], 3, 3), 10); b = crescent(b, 70, 34, 37, 74, -52, 10, EMBER, cut=.30, back=1); b = star(b, 105, 54, 6, EMBER); fr.append(dust(b, 100, 16, 3, 50, 11))
        d = wide(P(f[2], 3, 3), 10); d = crescent(d, 70, 34, 37, 70, -56, 4, EMBER, cut=.62, back=1); fr.append(dust(d, 104, 12, 4, 56, 14))
        fr += [dust(wide(P(f[2], 3, 2), 10), 104, 6, 5, 56, 16), wide(P(f[2], 2, 2), 9), wide(P(f[3], 2, 1), 6), wide(P(f[3], 1), 3), wide(f[0], 1)]
        t = [.07, .09, .06, .06, .13, .04, .04, .08, .06, .08, .08, .07, .07, .06]; hit = 7
    else:   # lutz
        fr = [wide(P(f[0], 1), 0), wide(P(f[0], 1, -1), -1), wide(P(f[1], 1), -1), wide(P(f[1], 1, -1), -1), wide(P(f[1], 1, -1), -2), star(wide(P(f[1], 1, -2), -2), 32 + 42, 21, 3, STEEL),
              star(wide(P(f[1], 1, -2), -2), 32 + 42, 21, 2, STEEL)]
        a = wide(P(f[2], 0, -1), -3); a = streak(a, 74, 112, 21, STEEL, 2, True); a = star(a, 78, 21, 4, STEEL); fr.append(a)
        fr += [wide(P(f[2], 0, -2), -4), wide(P(f[2], 0, -1), -3), wide(P(f[2], 1), -2), wide(P(f[3], 1), -1), wide(f[3], 0), wide(f[0], 0)]
        t = [.05, .05, .05, .07, .08, .06, .05, .05, .05, .09, .09, .08, .07, .06]; hit = 7
    return np.concatenate(fr, 1), t, hit


# --- Alma and Therese --------------------------------------------------------------------------------------------

PAL = {"k": (58, 24, 34), "c": (242, 230, 200), "d": (206, 186, 156), "s": (252, 196, 146), "t": (214, 138, 104), "g": (222, 160, 58),
       "b": (30, 34, 66), "n": (56, 66, 120), "w": (255, 255, 250), "y": (255, 240, 176), "o": (255, 206, 110), "v": (190, 220, 255), "m": (52, 90, 104), "h": (30, 58, 70)}


def stamp(c, rows, x, y):
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch in PAL and 0 <= x + i < c.shape[1] and 0 <= y + j < 64: c[y + j, x + i] = (*PAL[ch], 255)
    return c


ARM_OUT = [      # sleeve from the shoulder, forearm stretched forward and up, open palm
    "..........kk.",
    ".........ksk.",
    "........ksssk",
    ".....kkkcsstk",
    "...kkccccdkk.",
    ".kkccccddk...",
    "kccccddkk....",
    "kcddkkk......",
    ".kkk.........",
]
ARM_HALF = [
    ".......kk",
    "......ksk",
    "...kkkssk",
    ".kkcccdk.",
    "kcccddk..",
    "kcddkk...",
    ".kkk.....",
]
BOOK = [         # held open against the chest, pages alight
    "kwwkwwk",
    "bwykywb",
    "bywkwyb",
    "bbnnnbb",
]


def alma():
    ref = cells("alma", "alma_ref1_se.png")[0]
    Y, X = np.mgrid[0:64, 0:64]
    cape = (ref[..., 3] > 0) & (X < 24) & (Y > 32) & (Y < 51) & ~((X > 21) & (Y < 42))
    cape &= (ref[..., 2].astype(int) >= ref[..., 0].astype(int) - 10) | (ref[..., 0].astype(int) > 150) & (X < 20)
    idle = []
    for i in range(8):
        p = i / 8 * 2 * np.pi
        c = sway(ref, cape, 32, 1.6, p)
        idle.append(pose(c, [0, 0, 0, 1, 1, 1, 0, 0][i], 0, [0, 0, 1, 0, 0, 0, 0, 0][i]))
    body = ref.copy()                                 # without the book hand: the vest closes over it
    arm = (X >= 36) & (Y >= 29) & (Y <= 39) & (ref[..., 3] > 0)
    body[arm] = 0
    for y in range(29, 40): body[y, 36:39] = body[y, 34:37] * (body[y, 34:37, 3:] > 0); body[y, 39] = (*PAL["k"], 255) if y < 38 else 0
    fr = []
    lift = [0, 0, 1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1, 0]
    bob = [0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    lean = [0, 0, -1, -1, -1, -2, -2, 2, 3, 3, 2, 1, 0, 0]
    for i in range(14):
        base = ref if i < 2 or i > 12 else body
        c = sway(base, cape, 32, 1.4, i * 1.1, 26.0, lift[i] * 1.5)
        c = pose(c, bob[i], lean[i])
        w = wide(c)
        if 2 <= i <= 12:
            stamp(w, BOOK, 32 + 31 + int(round(lean[i] * .5)), 30 + bob[i])
            if i in (2, 3, 12): stamp(w, ARM_HALF, 32 + 35 + int(round(lean[i] * .7)), 24 + bob[i])
            else: stamp(w, ARM_OUT, 32 + 35 + int(round(lean[i] * .8)) + (1 if i in (7, 8, 9) else 0), 20 + bob[i] - (1 if i in (5, 6) else 0))
            if i in (4, 5, 6): star(w, 32 + 48 + lean[i], 18, i - 3, [(255, 255, 250), (255, 236, 170), (255, 206, 110), (222, 160, 58)])
        fr.append(w)
    t = [.05, .06, .06, .07, .07, .07, .10, .05, .07, .09, .09, .08, .07, .06]
    return {"idle": (np.concatenate(idle, 1), [1 / 6.0] * 8, 0, 64), "attack": (np.concatenate(fr, 1), t, 7, 128)}


def therese():
    ref = cells("therese", "therese_ref1_se.png")[0]
    Y, X = np.mgrid[0:64, 0:64]
    solid = ref[..., 3] > 0
    r, g, b = (ref[..., k].astype(int) for k in range(3))
    white = solid & (r > 170) & (g > 150) & (b > 110) & (Y > 26)
    grow = white.copy()
    for a, s in ((0, 1), (0, -1), (1, 1), (1, -1)): grow |= np.roll(white, s, a)
    veil_l = grow & solid & (X < 30) & (Y > 30) & (X + 2 < 33)
    veil_r = grow & solid & (X > 42) & (Y > 30)
    skirt = solid & (Y >= 46) & (Y < 54) & ~veil_l & ~veil_r
    boots = solid & (Y >= 53)

    def cloth(c, p, amp, lift):
        c = sway(c, veil_l, 30, amp, p, 24.0, lift)
        return sway(c, veil_r, 30, amp * .7, p + .9, 24.0, -lift * .35)
    idle = [pose(cloth(ref, i / 8 * 2 * np.pi, 1.3, 0), [0, 0, 0, 1, 1, 1, 0, 0][i], 0, [0, 0, 1, 0, 0, 0, 0, 0][i]) for i in range(8)]
    walk = []
    left = boots & (X < 33); right = boots & (X >= 33)
    for i in range(8):
        p = i / 8 * 2 * np.pi
        c = ref.copy(); c[boots] = 0
        out = np.zeros_like(ref)
        for m, ph in ((left, p), (right, p + np.pi)):
            dx = int(round(4.0 * np.cos(ph))); dy = -int(round(max(0, np.sin(ph)) * 3.2))
            part = np.zeros_like(ref); part[m] = ref[m]
            over(out, part, dx, dy)
        for y in range(46, 55):                       # hem follows the leading knee
            k = (y - 45) / 9.0
            s = int(round(1.6 * k * np.cos(p)))
            row = np.zeros_like(c[0]); sel = c[y, :, 3] > 0; idx = np.nonzero(sel)[0]
            for x in idx:
                if 0 <= x + s < 64: row[x + s] = c[y, x]
            c[y] = row
        c = cloth(c, p, 1.6, 2.6)
        over(out, c)
        walk.append(pose(out, [1, 0, 0, 0, 1, 0, 0, 0][i], 1))
    fr = []
    lift = [0, 0, 1, 2, 3, 5, 6, 7, 6, 5, 4, 2, 1, 0]
    bob = [0, 1, 1, 1, 1, 1, 0, -1, -1, 0, 0, 0, 0, 0]
    head = [0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0]
    hands = ref[35:43, 30:44].copy()
    for i in range(14):
        c = cloth(ref, i * 1.2, 1.4, lift[i])
        c = pose(c, bob[i], 0, head[i])
        w = wide(c)
        if 3 <= i <= 11:                              # the clasped hands rise to the heart, light between the fingers
            up = [0, 0, 0, 2, 4, 5, 6, 7, 7, 6, 4, 2, 0, 0][i]
            m = np.zeros((64, 64, 4), np.uint8); h = hands.copy()
            keep = (h[..., 0] > 200) & (h[..., 1] > 120) & (h[..., 2] > 80) & (h[..., 2] < 200)
            h[~keep] = 0; m[35:43, 30:44] = h
            over(w, m, 32, bob[i] - up)
            if i >= 5: star(w, 32 + 37, 38 + bob[i] - up, [0, 0, 0, 0, 0, 1, 2, 4, 3, 2, 1, 1][i], [(255, 255, 250), (216, 255, 214), (150, 240, 170), (90, 190, 130)])
        fr.append(w)
    t = [.05, .06, .07, .07, .07, .08, .08, .06, .09, .09, .09, .08, .07, .06]
    return {"idle": (np.concatenate(idle, 1), [1 / 6.0] * 8, 0, 64), "walk": (np.concatenate(walk, 1), [1 / 9.0] * 8, 0, 64), "attack": (np.concatenate(fr, 1), t, 7, 128)}


def main(out):
    os.makedirs(out, exist_ok=True)
    index = {}
    def put(who, clip, sheet, times, hit, w):
        name = "unit_%s_%s" % (who, clip)
        Image.fromarray(sheet).save(os.path.join(out, name + ".png"))
        index.setdefault(who, {})[clip] = {"tex": name, "cells": sheet.shape[1] // w, "w": w, "times": [round(x, 4) for x in times], "hit": hit, "loop": clip != "attack"}
    for who in ("elias", "celia", "bern", "lutz"):
        s, t, h = hero_attack(who); put(who, "attack", s, t, h, 128)
    for who, clips in (("alma", alma()), ("therese", therese())):
        for clip, (s, t, h, w) in clips.items(): put(who, clip, s, t, h, w)
    json.dump(index, open(os.path.join(out, "units.json"), "w"), indent=1)
    print("sprites:", {k: list(v) for k, v in index.items()})


if __name__ == "__main__":
    main(sys.argv[1])
