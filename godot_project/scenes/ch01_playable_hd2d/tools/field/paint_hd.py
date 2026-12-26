"""Full-HD textures of the drowned cathedral: stone and timber grain, floor painting, foliage and stained glass.
The 270-line originals stay in paint.py; these are drawn for a screen where one metre is 160 pixels wide or more.
Usage: python paint_hd.py <out_dir>      then tools/field/pack_hd.gd"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import light, paint, world

TAU = 2 * np.pi


def fft_noise(n, lo, hi, seed, stretch=(1.0, 1.0), slope=1.0):
    """Seamless noise with energy between lo and hi cycles per tile. stretch > 1 packs that axis tighter."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    fy, fx = np.meshgrid(np.fft.fftfreq(n) * n / stretch[0], np.fft.fftfreq(n) * n / stretch[1], indexing="ij")
    k = np.hypot(fy, fx)
    a = np.where(k > 0, np.maximum(k, 1e-6) ** -slope, 0) * np.exp(-(k / hi) ** 2) * (1 - np.exp(-(k / lo) ** 2))
    g = np.fft.ifft2(f * a).real
    return g / (g.std() + 1e-9)


def blur(a, s):
    n, m = a.shape[:2]
    fy, fx = np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(m), indexing="ij")
    g = np.exp(-2 * (np.pi * s) ** 2 * (fx * fx + fy * fy))
    return np.fft.ifft2(np.fft.fft2(a) * g).real if a.ndim == 2 else np.stack([blur(a[..., i], s) for i in range(a.shape[-1])], -1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def relief(lum, h, extra, k):
    dx, dy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return np.stack([np.clip(lum, 0, 1), np.clip(.5 - dx * k, 0, 1), np.clip(.5 - dy * k, 0, 1), np.clip(extra, 0, 1)], -1)


def lines(n, count, seed, length, wander, width=(1, 2), split=.02):
    """Wandering cracks drawn on a torus."""
    r = np.random.default_rng(seed)
    im = Image.new("L", (n * 3, n * 3), 0); d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y, a = n + r.uniform(0, n), n + r.uniform(0, n), r.uniform(0, TAU)
        w = r.integers(width[0], width[1] + 1); pts = [(x, y)]
        for i in range(int(r.uniform(*length))):
            a += r.normal(0, wander); a += r.choice([-1, 1]) * 1.0 if r.random() < split else 0
            x += np.cos(a) * 4; y += np.sin(a) * 4; pts.append((x, y))
        for ox in (-n, 0, n):
            for oy in (-n, 0, n): d.line([(px + ox, py + oy) for px, py in pts], fill=255, width=int(w))
    return np.asarray(im, float)[n:2 * n, n:2 * n] / 255


def stone():
    """1024 px = 8 m: weathered limestone, tooled by hand, pitted, with hairline cracks and lichen bloom."""
    n = 1024
    cloud, mottle = fft_noise(n, 2, 14, 1, slope=1.6), fft_noise(n, 12, 70, 2, slope=1.1)
    fine, dust = fft_noise(n, 60, 260, 3, slope=.6), fft_noise(n, 200, 520, 4, slope=0)
    bed = fft_noise(n, 6, 160, 5, (3.2, .6), 1.0)                       # bedding planes of the rock
    where = step(-.2, .9, fft_noise(n, 3, 10, 6))
    chisel = fft_noise(n, 90, 260, 7, (.45, 1.6), .2) * where            # the mason's strokes, not everywhere
    pit_f = fft_noise(n, 55, 130, 8, slope=.3); pits = step(1.75, 2.25, pit_f + .35 * cloud)
    big_p = step(2.1, 2.5, fft_noise(n, 20, 44, 9, slope=.4) + .3 * mottle)
    crack = blur(lines(n, 13, 10, (14, 60), .34, (1, 2)), .55); hair = blur(lines(n, 60, 11, (8, 40), .5, (1, 1)), .4)
    h = .30 * mottle + .13 * fine + .07 * dust + .16 * bed + .15 * chisel - .9 * pits - .9 * big_p - 1.7 * crack - 1.0 * hair
    lum = .80 + .050 * cloud + .045 * mottle + .024 * fine + .018 * dust + .022 * bed + .016 * chisel
    lum = lum * (1 - .16 * pits) * (1 - .15 * big_p) * (1 - .40 * np.clip(crack * 1.4, 0, 1)) * (1 - .20 * np.clip(hair * 1.4, 0, 1))
    lum += .05 * np.clip(np.roll(crack, 2, 0) - crack, 0, 1) + .05 * np.clip(np.roll(pits, 2, 0) - pits, 0, 1)
    patches = .5 + .17 * fft_noise(n, 5, 40, 12, slope=1.2) + .035 * fft_noise(n, 40, 200, 13, slope=.7)
    return relief(lum, h, patches, .16)


def wood():
    """1024 px = 5.3 m, grain along x: weathered planks with checks and bent grain round the knots."""
    n = 1024; r = np.random.default_rng(31)
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    warp = 9 * fft_noise(n, 1, 6, 32, (1.5, .5), 1.5)
    knots = np.zeros((n, n))
    for _ in range(13):
        cx, cy, s = r.uniform(0, n), r.uniform(0, n), r.uniform(7, 15)
        dx, dy = (xx - cx + n / 2) % n - n / 2, (yy - cy + n / 2) % n - n / 2
        q = np.hypot(dx / 1.7, dy) / s
        warp += np.sign(dy) * s * 1.5 * np.exp(-(dx / (s * 4.2)) ** 2) * np.exp(-np.abs(dy) / (s * 2.6)); knots = np.maximum(knots, np.exp(-q ** 2 * 1.1))
    ring = np.sin((yy + warp) * TAU / n * 58) * .5 + np.sin((yy + warp * 1.2) * TAU / n * 131 + 1.3) * .32
    fibre = fft_noise(n, 40, 500, 33, (1.0, .09), .25); streak = fft_noise(n, 5, 60, 34, (1.0, .14), .9)
    check = step(2.3, 2.7, fft_noise(n, 90, 420, 35, (1.0, .05), .3) + .3 * streak)
    lum = .74 + .050 * ring + .060 * fibre + .034 * streak
    lum = lum * (1 - .58 * check) * (1 - .50 * knots)
    h = .5 * ring + .8 * fibre - 2.6 * check + .5 * knots
    return relief(lum, h, .5 + .17 * fft_noise(n, 4, 50, 36, (1.0, .2), 1.0), .12)


def floor():
    """The inlaid floor, carpet, moss and petals of paint.py, redrawn three times as fine."""
    k = 3; keep = paint.FP, paint.R
    paint.FP, paint.R = 32 * k, np.random.default_rng(44)
    a = paint.floor()
    paint.FP, paint.R = keep
    n = a.shape[0]
    # the old speckle was one texel wide: settle it, then bring back thread and tuft at the new scale
    soft = blur(a[..., :3] * a[..., 3:], .8); al = np.clip(blur(a[..., 3], .7), 0, 1)
    rgb = np.where((al > .02)[..., None], soft / np.maximum(al, .02)[..., None], a[..., :3])
    zz, xx = np.mgrid[0:n, 0:n]; X, Z = (xx + .5) / (32 * k), (zz + .5) / (32 * k) + paint.FZ0
    carpet = a[..., 3] > .985
    warpf = .5 + .5 * np.sin(xx * TAU / 4.0); weft = .5 + .5 * np.sin(zz * TAU / 4.0 + np.pi * (np.floor(xx / 4) % 2))
    tuft = fft_noise(n, 40, 500, 61, slope=.5)
    rgb = np.where(carpet[..., None], rgb * (.88 + .10 * warpf + .10 * weft + .045 * tuft)[..., None], rgb * (1 + .07 * tuft)[..., None])
    im = Image.fromarray((np.clip(np.concatenate([rgb, al[..., None]], -1), 0, 1) * 255 + .5).astype("u1"), "RGBA")
    return np.asarray(petals(im), float) / 255


def petals(im):
    r = np.random.default_rng(77); s = 4
    lay = Image.new("RGBA", (im.width, im.height), (0, 0, 0, 0))
    for _ in range(900):
        x, y, a = r.uniform(8, im.width - 8), r.uniform(8, im.height - 8), r.uniform(0, 360)
        c = [(242, 226, 222), (238, 196, 200), (248, 236, 226)][r.integers(3)]
        t = Image.new("RGBA", (12 * s, 12 * s)); d = ImageDraw.Draw(t); L, W = r.uniform(3.0, 4.6) * s, r.uniform(1.5, 2.3) * s
        d.ellipse((6 * s - L, 6 * s - W, 6 * s + L, 6 * s + W), fill=(*[int(v * .72) for v in c], 255)); d.ellipse((6 * s - L * .9, 6 * s - W * 1.0, 6 * s + L * .8, 6 * s + W * .55), fill=(*c, 255))
        t = t.rotate(a).resize((12, 12), Image.LANCZOS); lay.alpha_composite(t, (int(x), int(y)))
    return Image.alpha_composite(im, lay)


# --- foliage: 4 x 2 cells of 512 px, same cells as paint.foliage() -------------------------------------------------------
C = 512


class Leafage:
    """Hundreds of single leaves, back to front, each with its own light, midrib and shaded half."""
    def __init__(self): self.im = Image.new("RGBA", (C, C), (0, 0, 0, 0)); self.d = ImageDraw.Draw(self.im)

    def leaf(self, x, y, a, L, W, pal, lum, kind=0):
        ca, sa = np.cos(a), np.sin(a)
        t = np.linspace(0, 1, 9)
        w = {0: np.sin(np.pi * t ** .80) ** .85, 1: np.sin(np.pi * t ** .62) ** .7, 2: np.sin(np.pi * np.clip(t, 0, 1) ** .9)}[kind] * W
        def at(u, v): return (x + ca * u * L - sa * v, y + sa * u * L + ca * v)
        up = [at(u, -v) for u, v in zip(t, w)]; dn = [at(u, v) for u, v in zip(t, w)]; mid = [at(u, 0) for u in t]
        light_up = (-sa * -1) * -.65 + (ca * -1) * -.75           # which half faces the upper left
        c = lambda k: tuple(int(q * 255) for q in paint_mix(pal, lum + k)) + (255,)
        self.d.polygon(up + dn[::-1], fill=c(-1.5)); s = .88
        self.d.polygon([at(u * .96 + .01, -v * s) for u, v in zip(t, w)] + mid[::-1], fill=c(.55 if light_up > 0 else -.45))
        self.d.polygon([at(u * .96 + .01, v * s) for u, v in zip(t, w)] + mid[::-1], fill=c(-.45 if light_up > 0 else .55))
        if L > 15: self.d.line([at(.08, 0), at(.86, 0)], fill=c(1.25), width=max(1, int(L / 26)))


def paint_mix(pal, k):
    k = float(np.clip(k, 0, len(pal) - 1.001)); i = int(k)
    return np.array(pal[i]) * (1 - (k - i)) + np.array(pal[i + 1]) * (k - i)


def clump(pal, seed, blobs, per, size, kind=0, ratio=.42, dots=0):
    """Lobes of leaves: every lobe is a ball lit from the upper left, painted from its rim to its lit crown."""
    r = np.random.default_rng(seed); g = Leafage(); s = C / 32
    bl = [(16 + 9.0 * np.sqrt(r.random()) * np.cos(t), 16.8 + 8.0 * np.sqrt(r.random()) * np.sin(t), r.uniform(3.6, 5.6)) for t in np.linspace(0, TAU * 2.6, blobs)]
    for bx, by, br in sorted(bl, key=lambda b: b[1] * .7 + b[2]):
        items = []
        for _ in range(per):
            q = np.sqrt(r.random()); a = r.uniform(0, TAU); ox, oy = q * np.cos(a), q * np.sin(a) * .92
            lit = -(ox * .55 + oy * .95)
            items.append((q, ox, oy, a, 2.35 + lit * 1.75 - (by - 13) / 11 + r.normal(0, .42) - 1.3 * (q > .9) * (oy > .1)))
        for q, ox, oy, a, lum in sorted(items, key=lambda i: -i[0] + .15 * i[2]):
            L = r.uniform(*size) * (1.05 - .25 * (1 - q))
            g.leaf((bx + ox * br) * s, (by + oy * br) * s, a + r.normal(0, .55) + (.35 if np.cos(a) > 0 else -.35), L, L * ratio, pal, lum, kind)
    for _ in range(dots):
        x, y = r.uniform(7, 25) * s, r.uniform(8, 25) * s; L = r.uniform(12, 20)
        g.leaf(x, y, r.uniform(0, TAU), L, L * .4, paint.IVY, 3.0 + r.normal(0, .5))
    return g.im


def blossom(seed):
    """Five-petalled flowers massed into clouds."""
    r = np.random.default_rng(seed); s = C / 32
    base = clump(paint.BLOOM, seed, 15, 70, (17, 27), 1, .50, 0); g = Leafage(); g.im = base; g.d = ImageDraw.Draw(base)
    a = np.asarray(base)[..., 3]
    for _ in range(230):
        x, y = r.uniform(4, 28) * s, r.uniform(4, 27) * s
        if a[int(y), int(x)] < 128: continue
        lum = 4.1 - (y / s - 13) / 9 - (x / s - 16) / 22 + r.normal(0, .35); t0 = r.uniform(0, TAU); L = r.uniform(9, 14)
        for i in range(5): g.leaf(x, y, t0 + TAU * i / 5, L, L * .42, paint.BLOOM, lum + (.5 if np.sin(t0 + TAU * i / 5) < 0 else -.3), 1)
        g.d.ellipse((x - 2.4, y - 2.4, x + 2.4, y + 2.4), fill=(206, 128, 118, 255))
    for _ in range(26):
        x, y = r.uniform(7, 25) * s, r.uniform(9, 26) * s
        if a[int(y), int(x)] > 128: g.leaf(x, y, r.uniform(0, TAU), 17, 6, paint.IVY, 3.6)
    return base


def ivy():
    r = np.random.default_rng(6); g = Leafage(); s = C / 32; items = []
    for k in range(11):
        x, y, L = 1.6 + k * 2.9 + r.uniform(-.8, .8), r.uniform(0, 4.5), r.uniform(15, 31.4); stem = []
        while y < L:
            t = y / 31; stem.append((x * s, y * s))
            for side in (-1, 1):
                if r.random() < .97 - t * .45: items.append((y + r.uniform(-.5, .5), x + side * r.uniform(.4, 1.7), 3.7 - t * 2.2 + r.normal(0, .55), side))
            x += r.uniform(-.45, .45); y += r.uniform(1.0, 1.7)
        if len(stem) > 1: g.d.line(stem, fill=(40, 40, 30, 255), width=4)
    for y, x, lum, side in sorted(items, reverse=True):                 # three-lobed leaves hanging from their stalk
        q = r.uniform(17, 27) * (1 - .2 * y / 31); a = np.pi / 2 + side * r.uniform(.1, .8)
        for off, k in ((-.85, .72), (.85, .72), (0, 1.0)): g.leaf(x * s, y * s, a + off, q * k, q * k * .40, paint.IVY, lum + (-.3 if off * side > 0 else .2), 1)
    return g.im


def reeds():
    r = np.random.default_rng(15); g = Leafage(); s = C / 32
    for k in range(46):
        f = k / 45; x, h, b = r.uniform(5, 27) * s, r.uniform(12, 31) * (1 - .32 * f) * s, r.uniform(-8, 8) * s * .8
        t = np.linspace(0, 1, 14); px, py = x + b * t * t, C - 1 - h * t * (1 - .06 * np.abs(b) / s * t); w = (4.6 + 1.6 * f) * (1 - t) ** .7 + .6
        for i in range(13):
            lum = .5 + 1.5 * f + t[i] * 2.7
            for q0, q1, dk in ((-1, .15, .45), (.15, 1, -.55)):
                g.d.polygon([(px[i] + w[i] * q0, py[i]), (px[i] + w[i] * q1, py[i]), (px[i + 1] + w[i + 1] * q1, py[i + 1] - 1), (px[i + 1] + w[i + 1] * q0, py[i + 1] - 1)], fill=tuple(int(v * 255) for v in paint_mix(paint.REED, lum + dk)) + (255,))
        if k in (6, 15, 24, 33) and h > 17 * s:
            x1, y1 = np.clip(px[-1], 12, C - 12), py[-1]
            g.d.rounded_rectangle((x1 - 6, y1 - 6, x1 + 6, y1 + 46), 6, fill=(74, 48, 34, 255)); g.d.rounded_rectangle((x1 - 5, y1 - 5, x1 + 1, y1 + 42), 4, fill=(122, 84, 56, 255))
    return g.im


def fern():
    r = np.random.default_rng(8); g = Leafage()
    for k in range(30):
        a = r.uniform(-2.8, -.34); L = r.uniform(130, 285); x, y = C / 2 + r.uniform(-60, 60), C - 2; n = int(L / 7); f = k / 29
        for i in range(n):
            t = i / n; q = a + (.95 if a > -np.pi / 2 else -.95) * t * t * 1.1
            x += np.cos(q) * 7; y += np.sin(q) * 7; w = 30 * np.sin(np.pi * min(1, .16 + t * .86)) * (.8 + .3 * f)
            for side in (-1, 1): g.leaf(x, y, q + side * 1.05, w, w * .17, paint.IVY, .9 + 1.4 * f + t * 1.9 + side * -.3 * np.sign(np.cos(q)) + r.normal(0, .2), 2)
    return g.im


def pads():
    r = np.random.default_rng(8); yy, xx = np.mgrid[0:C, 0:C].astype(float); out = np.zeros((C, C, 4)); s = C / 64
    grain_ = fft_noise(C, 20, 120, 5, slope=.8)
    for (x, y, q) in ((22, 24, 15), (45, 38, 12), (20, 50, 9), (47, 14, 8), (34, 55, 6)):
        x, y, q = x * s, y * s, q * s; d = np.hypot(xx - x, yy - y); an = np.arctan2(yy - y, xx - x); cut = r.uniform(-3, 3)
        gap = np.abs((an - cut + np.pi) % TAU - np.pi); m = (d < q * (1 + .015 * np.sin(an * 9))) & (gap > .24 * np.clip(d / q, .2, 1))
        vein = np.exp(-((((an - cut) * 11 / TAU) % 1 - .5) / .045) ** 2) * step(.05, .3, d / q)
        k = 3.1 - ((yy - y) + (xx - x)) / q * .75 - step(.86, .96, d / q) * -.9 - step(.95, .99, d / q) * 1.6 + vein * .9 + .22 * grain_
        p = np.array(paint.LILY); k = np.clip(k, 0, 4.999); i = k.astype(int); c = p[i] * (1 - (k - i))[..., None] + p[i + 1] * (k - i)[..., None]
        out[m] = np.concatenate([c[m], np.ones((m.sum(), 1))], 1)
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype("u1"), "RGBA")


def lily():
    g = Leafage()
    for ring, L, sh in ((13, 128, 2.2), (11, 104, 3.2), (9, 80, 4.0), (7, 54, 4.7)):
        for k in sorted(range(ring), key=lambda k: -abs(k + .5 - ring / 2)): g.leaf(C / 2, 352, -np.pi * (.05 + .90 * (k + .5) / ring), L, L * .20, paint.BLOOM, sh, 1)
    for k in range(9): g.d.line([(C / 2, 350), (C / 2 + (k - 4) * 5, 322 - 6 * np.cos(k - 4))], fill=(240, 190, 74, 255), width=5)
    return g.im


def foliage():
    out = Image.new("RGBA", (C * 4, C * 2), (0, 0, 0, 0))
    cells = [clump(paint.IVY, 3, 13, 105, (22, 36)), clump(paint.IVY, 12, 11, 105, (19, 32), 0, .36), blossom(21), ivy(), reeds(), fern(), pads(), lily()]
    for i, c in enumerate(cells): out.paste(c, ((i % 4) * C, (i // 4) * C))
    # colour bleeds past the cut edge, so mipmaps never pick up black
    a = np.asarray(out, float) / 255; rgb, al = a[..., :3], a[..., 3]; col, w = rgb * al[..., None], al.copy()
    acc, tot = col.copy(), w.copy()
    for s in (2, 6, 18): acc, tot = acc + blur(col, s) * .02, tot + np.maximum(blur(w, s), 0) * .02
    fill = np.clip(acc / np.maximum(tot, 1e-4)[..., None], 0, 1); mean = np.array([.22, .32, .18])
    rgb = np.where(al[..., None] > .5, rgb, np.where(tot[..., None] > 2e-4, fill, mean))
    return np.concatenate([rgb, al[..., None]], -1)


def glass():
    """Leaded panes at twice the old density, every pane with its own streaks, bubbles and thickness."""
    keep = light.GP; light.GP = 96
    rgb, a = light.paint_glass(); light.GP = keep
    n = 2048; H, W = a.shape
    streak = (fft_noise(n, 12, 180, 71, (1.6, .5), .8) * .5 + fft_noise(n, 60, 500, 72, slope=.5) * .35)[:H, :W]
    return np.concatenate([np.clip(rgb * (1 + .085 * streak)[..., None], 0, 1), a[..., None]], -1)


if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    pick = sys.argv[2].split(",") if len(sys.argv) > 2 else ["stone", "wood", "floor", "foliage", "glass"]
    for name in pick: paint.save(os.path.join(out, name + ".png"), globals()[name]()); print(name, flush=True)
