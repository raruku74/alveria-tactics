"""The few numeric helpers the tools need, so that NumPy is the only Python package: blur, sampling, a smooth curve through
points, distances to a mask, value noise."""
import numpy as np


def blur(a, s):
    """Gaussian blur of a 2D field, edges held."""
    if s < .05: return a
    r = max(1, int(3 * s + .5)); k = np.exp(-.5 * (np.arange(-r, r + 1) / s) ** 2); k /= k.sum()
    for ax in (0, 1):
        p = np.concatenate([np.repeat(np.take(a, [0], ax), r, ax), a, np.repeat(np.take(a, [-1], ax), r, ax)], ax)
        n = a.shape[ax]; out = np.zeros_like(a, float)
        for i, w in enumerate(k): out += w * np.take(p, np.arange(i, i + n), ax)
        a = out
    return a


def sample(f, y, x):
    """Bilinear reading of f at row y and column x, clamped."""
    h, w = f.shape[:2]; y, x = np.clip(y, 0, h - 1.001), np.clip(x, 0, w - 1.001); i, j = y.astype(int), x.astype(int); v, u = y - i, x - j
    if f.ndim == 3: u, v = u[..., None], v[..., None]
    return (f[i, j] * (1 - u) + f[i, j + 1] * u) * (1 - v) + (f[i + 1, j] * (1 - u) + f[i + 1, j + 1] * u) * v


def curve(xs, ys):
    """Monotone cubic through points (Fritsch-Carlson); returns a function."""
    x, y = np.asarray(xs, float), np.asarray(ys, float); h = np.diff(x); d = np.diff(y) / h; m = np.zeros(len(x)); m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        if d[i - 1] * d[i] > 0: a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]; m[i] = (a + b) / (a / d[i - 1] + b / d[i])

    def at(q):
        q = np.clip(np.asarray(q, float), x[0], x[-1]); i = np.clip(np.searchsorted(x, q) - 1, 0, len(x) - 2); t = (q - x[i]) / h[i]
        return (1 + 2 * t) * (1 - t) ** 2 * y[i] + t * (1 - t) ** 2 * h[i] * m[i] + t * t * (3 - 2 * t) * y[i + 1] + t * t * (t - 1) * h[i] * m[i + 1]
    return at


def far_from(mask, most=260):
    """Distance of every cell to the nearest True cell (exact up to `most`, in cells)."""
    big = 1e12; f = np.where(mask, 0.0, big)
    for ax in (0, 1):
        g = np.moveaxis(f, ax, 0); n = len(g); out = np.full_like(g, big); r = min(n, most)
        for k in range(-r, r + 1):
            a, b = max(0, k), min(n, n + k); out[a:b] = np.minimum(out[a:b], g[a - k:b - k] + k * k)
        f = np.moveaxis(out, 0, ax)
    return np.sqrt(np.minimum(f, 1e8))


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


def flat(x, z, k=1.0):
    """Points of a ground plan as input for fbm."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return np.stack([x * k, 0 * x, z * k], -1)
