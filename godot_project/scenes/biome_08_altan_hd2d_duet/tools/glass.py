"""Mixes the pictures the water throws back, one for each of the three hours, from what bake.py traced (glass.npz) and the colours in stage/look.gd.
python glass.py <bake_dir>   whenever HOURS changes; then pack.gd. One small texture replaces the second picture of the world a mirror needs."""
import os, re, sys
import numpy as np
from small import blur

HERE = os.path.dirname(os.path.abspath(__file__))


def hours():
    s = open(os.path.join(HERE, "..", "stage", "look.gd"), encoding="utf-8").read(); s = s[s.index("const HOURS"):]; out = []
    for b in re.findall(r"\{(.*?)\n\t\}", s, re.S)[:3]: out.append({k: np.array([float(q) for q in v.split(",")]) for k, v in re.findall(r'"(\w+)": Vector3\(([^)]*)\)', b)} | {k: float(v) for k, v in re.findall(r'"(\w+)": (-?[\d.]+)', b)})
    return out


def mix(OUT):
    a = np.load(OUT + "/glass.npz")["a"].astype(float); hit = a[..., 13]; layers = []
    for i, h in enumerate(hours()):
        r, g, b, e = (a[..., 3 + k:4 + k] for k in range(4)); lamp = h["lamp"] * h["lamp_power"]; c = a[..., :3] * (r * h["sky_light"] + g * h["bounce_light"] + e * h["dusk_light"] + np.minimum(b, 3) * .8 * lamp + a[..., 7 + i:8 + i] * h["sun_light"] + h["shade_floor"]) + np.maximum(a[..., 10:11], 0) * lamp * [2.2, 1.9, 1.5]
        w = np.maximum(hit, 0); s = .7; m = blur(w, s); c = np.stack([blur(c[..., k] * w, s) for k in range(3)], -1) / np.maximum(m, .02)[..., None]; layers.append(np.concatenate([np.clip(c / 4, 0, 1) ** .5, m[..., None]], -1))
    (np.stack(layers) * 255 + .5).astype("u1").tofile(OUT + "/glass.rgba8")


if __name__ == "__main__": mix(sys.argv[1])
