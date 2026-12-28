"""What people carry about in Zaharia: lamps, awnings, jars, baskets of spice, carpets, crates, benches, stalls, a fountain. All at the
size it has beside a figure one metre tall, set in uneven groups."""
import numpy as np
from arch import *

SPICE = [rgb(h) for h in ("#d9912c", "#b7402a", "#c9b23c", "#7d3f2a", "#d8c9a0", "#5f7a3a", "#a83a4c")]
GLASS = [rgb("#ffbe5c"), rgb("#ffa040"), rgb("#ffd27a")]


def turned(M, kind, c, prof, tint, s=1.0, seg=14, g=None, rot=None, **kw): M.lathe(kind, c, np.asarray(prof, float) * s, tint, seg, g=g, rot=rot, **kw)


# --- light ----------------------------------------------------------------------------------------------------------------------------------
def lantern(M, p, s=.30, g=None, hue=0, chain=.16, power=1.0):
    """Brass lamp with panes of amber glass, hanging from p. Returns the flame."""
    p = np.asarray(p, float); c = p - UP * (chain + s * .62); M.tube("brass", [p, c + UP * s * .60], .008, DARKBRASS, 4, g=g); six = dict(seg=6, g=g, sharp=True, phase=np.pi / 6)
    M.lathe("brass", c, np.array([(.42, .10), (.46, .34), (.52, .30), (.66, .16), (.74, .05), (.80, .06), (.86, .01)]) * s, BRASS, **six); M.lathe("glow", c, np.array([(-.36, .20), (-.05, .32), (.42, .30)]) * s, GLASS[hue % 3], 6, mask=power, g=g, phase=np.pi / 6, cap=(False, False)); M.lathe("brass", c, np.array([(-.62, .02), (-.52, .10), (-.44, .12), (-.40, .26), (-.34, .24)]) * s, BRASS * .95, **six)
    for k in range(6): a = k * np.pi / 3 + np.pi / 6; d = np.array([np.cos(a), 0, np.sin(a)]); M.tube("brass", [c + d * .205 * s - UP * .36 * s, c + d * .33 * s - UP * .05 * s, c + d * .31 * s + UP * .42 * s], .020 * s, DARKBRASS * 1.1, 3, g=g)
    M.lathe("brass", c - UP * .05 * s, [(-.02 * s, .335 * s), (.02 * s, .335 * s)], BRASS, 6, g=g, phase=np.pi / 6, cap=(False, False)); return c


def lamp_post(M, c, h=2.3, g=None, arms=2, yaw=0.0):
    """Standing lamp: a turned brass stem on a stone foot. Returns its flames."""
    c = np.asarray(c, float); M.lathe("trim", c, [(0, .20), (.08, .20), (.11, .16), (.20, .15), (.24, .11)], TRIM, 8, g=g, sharp=True); M.lathe("brass", c + UP * .22, [(0, .075), (.05, .09), (.12, .04), (.40, .032), (.44, .055), (.48, .032), (h - .75, .026), (h - .70, .05), (h - .64, .026), (h - .30, .022)], BRASS, 9, g=g); out = []
    for k in range(arms): a = yaw + k * 2 * np.pi / arms; d = np.array([np.sin(a), 0, np.cos(a)]); M.tube("brass", [c + UP * (h - .42), c + d * .14 + UP * (h - .16), c + d * .30 + UP * (h - .10), c + d * .36 + UP * (h - .20)], [.020, .017, .014, .010], BRASS, 5, g=g); out.append(lantern(M, c + d * .36 + UP * (h - .20), .27, g, k, .05))
    finial(M, c + UP * (h - .12), .34, g or "world"); return out


def sconce(M, fr, s, y, g=None):
    """A lamp on a bracket at a wall."""
    M.box("brass", fr(s, y, .02), (.10, .22, .04), DARKBRASS, fr.m, bevel=.01, g=g, shadow=False); M.tube("brass", [fr(s, y + .02, .03), fr(s, y + .16, .16), fr(s, y + .14, .30), fr(s, y + .06, .34)], .013, BRASS, 5, g=g); return lantern(M, fr(s, y + .06, .34), .27, g, 1, .03)


def lamp_string(M, a, b, n=5, sag=.35, s=.17, g=None):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 17); f = lambda q: a + (b - a) * np.asarray(q)[..., None] - UP * (sag * np.sin(np.pi * np.asarray(q)))[..., None]; M.tube("straw", f(t), .010, rgb("#6a5236"), 4, g=g); return [lantern(M, f(np.array((i + 1) / (n + 1))), s, g, i, .03) for i in range(n)]


# --- cloth ----------------------------------------------------------------------------------------------------------------------------------
def awning(M, a, b, c, d, tint, style=1, sag=.28, tag=None, nu=13, nv=9, hem=.16, billow=.05, seed=0, sway=.5):
    """A sunshade between four points, a-b the far edge, d-c the near one. style: 0 plain, 1 stripes, 2 plain with a golden border."""
    a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d)); r = np.random.default_rng(seed + 41); u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv)); U, V_ = u[..., None], v[..., None]; P = (a * (1 - U) + b * U) * (1 - V_) + (d * (1 - U) + c * U) * V_; bow = 4 * u * (1 - u) * .35 + 4 * v * (1 - v) * .65; inner = 1 - .06 * (4 * v * (1 - v)); mid = P.mean((0, 1)); P[..., [0, 2]] = mid[[0, 2]] + (P[..., [0, 2]] - mid[[0, 2]]) * (1 - .05 * (np.stack([4 * v * (1 - v), 4 * u * (1 - u)], -1)).max(-1)[..., None] * 0) ; P = P - UP * (sag * np.sqrt(np.clip(4 * u * (1 - u) * v ** .0 * 1.0, 0, 1)) * (.35 + .65 * 4 * v * (1 - v)) + sag * .55 * 4 * v * (1 - v))[..., None] + UP * (billow * np.sin(u * 9 + seed) * np.sin(v * 7 + seed * 2))[..., None]
    wu, wv = np.linalg.norm(b - a), np.linalg.norm(d - a); g = "cloth"; was = M.tag; M.tag = tag or was; free = np.clip(np.minimum(np.minimum(u, 1 - u) * wu, np.minimum(v, 1 - v) * wv) / .8, 0, 1) * sway * .6; uv = np.stack([u * wu, v * wv], -1); up = np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] > 0; tt = np.asarray(tint, float)
    M.sheet(style, P, tt, free, g, flip=up, uv=uv, exact=True, shadow=False); M.sheet(style, P - UP * .008, tt * .96, free, g, flip=not up, uv=uv, exact=True, shadow=(P.reshape(-1, 3), grid_faces(nv, nu)))
    for e, n in ((P[-1], c - d), (P[0], b - a), (P[:, 0], d - a), (P[:, -1], c - b)):                      # scalloped hem along the edges that face the camera
        if e is P[0] or e is P[:, -1]: continue
        L = np.linalg.norm(n); m = max(4, int(L / .11)); q = np.linspace(0, 1, m + 1); t = np.linspace(0, 1, len(e)); top = np.stack([np.interp(q, t, e[:, i]) for i in range(3)], 1); drop = hem * (.55 + .45 * np.abs(np.sin(np.linspace(0, np.pi * max(2, round(L / .42)), m + 1)))); low = top - UP * drop[:, None] + np.cross(UP, unit(n)) * -.02; Q = np.stack([top, (top + low) / 2, low]); uvq = np.stack(np.broadcast_arrays(q[None] * L, np.array([0, .5, 1])[:, None] * hem), -1); fl = np.cross(Q[0, 1] - Q[0, 0], Q[1, 0] - Q[0, 0]) @ np.array([-.5, .3, .866]) > 0
        M.sheet(3 if style else 0, Q, tt * .92, np.array([.1, .3, .55])[:, None] * np.ones(m + 1) * sway, g, flip=fl, double=True, uv=uvq, exact=True, shadow=False)
    M.tag = was; return P


def grid_faces(r, c): i = np.arange(r - 1)[:, None] * c; j = np.arange(c - 1)[None]; a = i + j; return np.concatenate([np.stack([a, a + 1, a + c + 1], -1).reshape(-1, 3), np.stack([a, a + c + 1, a + c], -1).reshape(-1, 3)])


def pole(M, c, h, r=.045, g=None, tint=CEDAR, ball=True):
    c = np.asarray(c, float); M.lathe("wood", c, [(0, r * 1.25), (.3, r * 1.05), (h, r * .85)], tone(tint, .08), 8, g=g, cap=(False, True)); (M.lathe("gold", c + UP * h, [(0, r * .9), (.03, r * 1.6), (.08, r * 1.9), (.13, r * 1.3), (.20, r * .2)], GOLD, 8, g=g) if ball else None)


def rope(M, a, b, sag=.05, r=.010, g=None): t = np.linspace(0, 1, 8); a, b = np.asarray(a, float), np.asarray(b, float); M.tube("straw", a + (b - a) * t[:, None] - np.outer(np.sin(np.pi * t) * sag, UP), r, rgb("#c7a873"), 4, g=g)


def banner(M, fr, s, y, w=.62, h=2.6, tint=MADDER, d=.10, tag=None, emblem=True, sway=.8):
    """A long hanging cloth with a golden star and a drop of water."""
    was = M.tag; M.tag = tag or was; n = 11; v = np.linspace(0, 1, n); u = np.linspace(-.5, .5, 5); S, Y = np.meshgrid(s + u * w, y - v * h); tip = np.where(np.abs(u) < .3, .0, .0)[None]; Y = Y - (np.abs(v[:, None] - 1) < 1e-6) * (.22 * (1 - np.abs(u[None]) * 2)); D = d + .025 * np.sin(v[:, None] * 5 + u[None] * 3); P = fr(S, Y, D); uv = np.stack([S - s + w / 2, y - Y], -1)
    fl = np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out > 0; M.sheet(4, P, tint, (v[:, None] ** 1.4 * np.ones(5)) * sway * .7, "cloth", flip=fl, double=True, uv=uv, exact=True, shadow=(P.reshape(-1, 3), grid_faces(n, 5)))
    if emblem:
        a = np.arange(16) * np.pi / 8; q = np.stack([np.sin(a), np.cos(a)], 1) * np.where(np.arange(16) % 2, .76, 1.0)[:, None] * w * .30; k = .26; mask = float((k ** 1.4) * sway * .7); M.plate(0, fr, q + [s, y - h * k], .0, GOLD, d + .045, g="cloth", mask=mask, exact=True, shadow=False); a = np.linspace(0, 2 * np.pi, 15)[:-1]; drop = np.stack([np.sin(a) * np.sin(a / 2) ** 1.4 * .30, np.cos(a) * .42], 1) * w; k = .60; M.plate(0, fr, drop + [s, y - h * k], .0, GOLD, d + .045, g="cloth", mask=float((k ** 1.4) * sway * .7), exact=True, shadow=False)
    M.tag = was; M.beam("wood", fr(s - w * .58, y + .02, d), fr(s + w * .58, y + .02, d), .035, .035, CEDAR * .9); M.tag = was


# --- jars, baskets, sacks --------------------------------------------------------------------------------------------------------------------
JAR = [(0, .20), (.02, .24), (.12, .33), (.30, .40), (.48, .39), (.62, .30), (.72, .19), (.80, .16), (.86, .17), (.92, .22), (.94, .205), (.90, .15)]
VASE = [(0, .16), (.04, .20), (.18, .33), (.34, .36), (.48, .28), (.60, .14), (.78, .11), (.90, .12), (1.0, .18), (1.02, .165), (.98, .09)]
POT = [(0, .24), (.04, .30), (.20, .42), (.36, .43), (.48, .36), (.54, .32), (.58, .35), (.60, .33), (.56, .27)]


def jar(M, c, s=.6, prof=JAR, tint=None, g=None, glaze=None, handles=False, rot=None):
    """A clay vessel; glaze = colour of the poured glaze on its upper half."""
    p = np.array(prof) * s; t = tone(tint if tint is not None else rgb("#b9693f"), .10); y = np.array(prof)[:, 0] / np.array(prof)[:, 0].max(); T = np.repeat(t[None], len(p), 0)
    if glaze is not None: T = np.where((y > .40)[:, None], tone(glaze, .06), T)
    M.lathe("clay", c, p, T, 14, g=g, rot=rot, mask=np.where(y > .40, .9, .15) if glaze is not None else .15, cap=(True, False))
    if handles:
        for sg in (-1, 1): q = np.array([[sg * .15, .84, 0], [sg * .32, .82, 0], [sg * .36, .66, 0], [sg * .30, .56, 0]]) * s; M.tube("clay", q @ (rot.T if rot is not None else np.eye(3)) + np.asarray(c, float), .030 * s, t * .95, 5, .15, g)


def basket(M, c, s=.34, fill=None, g=None):
    c = np.asarray(c, float); M.lathe("straw", c, [(0, .30 * s / .34), (.02, .34 * s / .34), (.20 * s / .34, .42 * s / .34), (.24 * s / .34, .44 * s / .34), (.24 * s / .34, .39 * s / .34), (.16 * s / .34, .36 * s / .34)], tone(rgb("#c9a262"), .10), 14, g=g, cap=(True, False))
    if fill is not None: M.lathe("clay", c + UP * .15 * s / .34, np.array([(0, .385), (.06, .30), (.15, .16), (.23, .02)]) * s / .34, tone(fill, .05), 14, g=g, cap=(False, False), mask=0.0)


def fruit(M, c, s, col, n=14, r=.045, seed=0, g="detail"):
    q = np.random.default_rng(seed)
    for i in range(n): a = i * 2.39996; d = s * np.sqrt(i / n); v = ICO[1][0]; p = np.asarray(c, float) + [np.cos(a) * d, .05 * (1 - (d / s) ** 2) * 1.8, np.sin(a) * d]; M.add("clay", v * r + p, v, v[:, :2] * .1, ICO[1][1], tone(col, .14, .05), .4, g)


def sack(M, c, s=.42, tint=rgb("#cdb283"), g=None, tie=True, yaw=0):
    c = np.asarray(c, float); M.lathe("fabric", c, np.array([(0, .34), (.05, .45), (.30, .50), (.55, .42), (.72, .22), (.78, .10), (.84, .12), (.96, .20), (.98, .06)]) * s, tone(tint, .08), 12, g=g, squash=.86, wob=.12, rot=ry(yaw))
    if tie: M.lathe("straw", c + UP * .775 * s, np.array([(0, .115), (.03, .135), (.06, .115)]) * s, rgb("#8a6a3e"), 10, g=g, cap=(False, False))


def crate(M, c, s=(.55, .42, .45), yaw=0, tint=OLDWOOD, g=None, lid=True):
    """A crate of boards with corner posts."""
    c = np.asarray(c, float); R_ = ry(yaw); w, h, d = s; n = max(2, int(h / .13)); at = lambda p: c + np.asarray(p, float) @ R_.T
    for i in range(n):
        y = h * (i + .5) / n
        for sg in (-1, 1): M.box("wood", at((0, y, sg * (d / 2 - .012))), (w - .02, h / n - .012, .022), tone(tint, .14), R_, bevel=.005, g=g, shadow=False); M.box("wood", at((sg * (w / 2 - .012), y, 0)), (.022, h / n - .012, d - .05), tone(tint, .14), R_, bevel=.005, g=g, shadow=False)
    for a in (-1, 1):
        for b in (-1, 1): M.box("wood", at((a * (w / 2 - .02), h / 2, b * (d / 2 - .02))), (.055, h + .01, .055), tone(tint * .85, .08), R_, bevel=.006, g=g, shadow=False)
    if lid: [M.box("wood", at((0, h + .008, (q + .5) / 3 * d - d / 2)), (w, .024, d / 3 - .012), tone(tint, .12), R_, bevel=.006, g=g, shadow=False) for q in range(3)]
    M.cast(_c([w, h, d]) @ R_.T + c + UP * h / 2, _F)


from kit import _S, _CUBE as _F
_c = lambda s: _S * np.asarray(s, float) / 2


def carpet(M, c, w=1.18, l=1.18, yaw=0, tint=WHITE, g="flat", lift=.012, wave=.010):
    """A carpet on the floor; the drawing repeats every 1.185 m."""
    n, m = max(3, int(w / .3)), max(3, int(l / .3)); u, v = np.meshgrid(np.linspace(-w / 2, w / 2, n + 1), np.linspace(-l / 2, l / 2, m + 1)); y = lift + wave * np.sin(u * 5 + v * 3); P = np.stack([u, y, v], -1) @ ry(yaw).T + np.asarray(c, float); M.sheet("carpet", P, tint, 0.0, g, uv=np.stack([u + w / 2, v + l / 2], -1) * [1.1852 / 1.1852, 1.0], exact=True, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])[1] < 0, shadow=False)
    for sg in (-1, 1): q = np.linspace(-l / 2, l / 2, 3); M.bar("trim", np.stack([np.full(3, sg * (w / 2 + .015)), np.full(3, lift * .7), q], 1) @ ry(yaw).T + np.asarray(c, float), .035, .012, CREAM * .9, g=g, caps=False, bevel=0.0)


def hung_carpet(M, fr, s, y, w=1.18, h=1.7, tint=WHITE, d=.05, g=None):
    n = 6; S, Y = np.meshgrid(np.linspace(s - w / 2, s + w / 2, 5), np.linspace(y, y - h, n + 1)); P = fr(S, Y, d + .02 * np.sin(S * 7) * np.linspace(0, 1, n + 1)[:, None]); M.sheet("carpet", P, tint, 0.0, g, uv=np.stack([S - s + w / 2, y - Y], -1), exact=True, flip=np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0]) @ fr.out < 0, shadow=False); M.beam("wood", fr(s - w * .54, y + .02, d), fr(s + w * .54, y + .02, d), .035, .035, CEDAR * .9, g=g)


def rolled(M, c, L=1.1, r=.11, yaw=0, tint=MADDER, g=None): M.lathe("fabric", c, [(-L / 2, r), (L / 2, r)], tone(tint, .1), 12, rot=ry(yaw) @ rz(90), g=g); [M.lathe("straw", c, [(q * L - .02, r * 1.05), (q * L + .02, r * 1.05)], rgb("#e0c890"), 10, rot=ry(yaw) @ rz(90), g=g, cap=(False, False)) for q in (-.28, .28)]


def cushion(M, c, s=.42, tint=TEAL, yaw=0, g=None): M.lathe("fabric", c, np.array([(0, .34), (.05, .46), (.12, .50), (.19, .46), (.24, .30), (.245, .02)]) * s, tone(tint, .06), 4, g=g, rot=ry(yaw + 45), phase=0)


def table(M, c, w=.9, d=.6, h=.46, yaw=0, tint=OLDWOOD, g=None, cloth=None):
    c = np.asarray(c, float); R_ = ry(yaw); at = lambda p: c + np.asarray(p, float) @ R_.T; n = max(2, int(round(d / .16)))
    for i in range(n): M.box("wood", at((0, h, (i + .5) / n * d - d / 2)), (w, .035, d / n - .008), tone(tint, .10), R_, bevel=.006, g=g)
    for a in (-1, 1):
        for b in (-1, 1): M.box("wood", at((a * (w / 2 - .05), h / 2, b * (d / 2 - .05))), (.055, h, .055), tone(tint * .85, .06), R_, bevel=.006, g=g)
        M.box("wood", at((0, h * .30, a * (d / 2 - .05))), (w - .1, .035, .03), tint * .8, R_, bevel=.005, g=g)


# --- a fountain -------------------------------------------------------------------------------------------------------------------------------
def fountain(M, c, r=.98):
    """Eight-sided basin under glazed tiles with a bowl on a stem. Returns the height of its water and the spout."""
    c = np.asarray(c, float); a = np.arange(9) * np.pi / 4 + np.pi / 8; o = np.stack([np.sin(a), np.cos(a)], 1); h = .46
    for k in range(8):
        p, q = o[k] * r / np.cos(np.pi / 8), o[k + 1] * r / np.cos(np.pi / 8); f = Frame(c + [p[0], 0, p[1]], [q[0] - p[0], 0, q[1] - p[1]]); f = f if f.out @ np.array([p[0] + q[0], 0, p[1] + q[1]]) > 0 else Frame(c + [q[0], 0, q[1]], [p[0] - q[0], 0, p[1] - q[1]]); L = np.linalg.norm(q - p); tiles(M, BANDS, f, 0, L, .06, h - .10, 0.0, (k * L, .50 + .0)); M.box("trim", f(L / 2, .03, .01), (L + .03, .08, .06), TRIM, f.m, bevel=.012, shadow=False); M.box("trim", f(L / 2, h - .05, -.07), (L + .05, .10, .24), tone(TRIM, .04), f.m, bevel=.022); b = Frame(f(L, 0, -.17), -f.r); tiles(M, FIELD, b, .06, L - .06, .05, h - .1, 0.0, (k * .5, 0))
        M.box("trim", f(0, h / 2, -.01), (.09, h + .05, .09), TRIM * 1.02, f.m, bevel=.014, shadow=False)
    v = [c + [x * (r - .17) / np.cos(np.pi / 8), .08, z * (r - .17) / np.cos(np.pi / 8)] for x, z in o[:8]]; M.add(FIELD, np.array(v + [c + UP * .08]), np.repeat(UP[None], 9, 0), np.array([[p[0] - c[0] + 1, p[2] - c[2] + 1] for p in v] + [[1, 1]]), [[k, (k + 1) % 8, 8] for k in range(8)], WHITE, 0.0, "floor", exact=True)
    M.lathe("trim", c, np.array([(.06, .20), (.12, .20), (.16, .13), (.30, .10), (.42, .15), (.46, .09), (.60, .075), (.72, .10)]), TRIM, 14); M.lathe("trim", c + UP * .70, np.array([(0, .10), (.04, .24), (.10, .37), (.16, .43), (.185, .44), (.185, .40), (.12, .33), (.09, .10)]), TRIM * 1.02, 20, cap=(True, True)); M.lathe("gold", c + UP * .78, np.array([(0, .06), (.06, .045), (.12, .07), (.18, .085), (.24, .06), (.34, .02), (.36, .012)]), GOLD, 10); return .34, c + UP * 1.14


# --- small scenes -----------------------------------------------------------------------------------------------------------------------------
def spice_stall(M, c, yaw=0, seed=0):
    """A low bench with baskets and bowls of spice."""
    c = np.asarray(c, float); r = np.random.default_rng(seed); R_ = ry(yaw); at = lambda p: c + np.asarray(p, float) @ R_.T; table(M, c, .98, .62, .40, yaw)
    for i in range(6): basket(M, at(((i % 3 - 1) * .30, .42, (.14 if i < 3 else -.15))), .125, SPICE[(i + seed) % 7])
    basket(M, at((-.30, 0, .46)), .22, SPICE[(seed + 1) % 7]); basket(M, at((.14, 0, .50)), .20, SPICE[(seed + 4) % 7]); sack(M, at((.46, 0, .40)), .36, yaw=30)


def jar_group(M, c, n=5, seed=0, spread=.36, glazes=(TEAL, INDIGO, None, None)):
    r = np.random.default_rng(seed + 8); c = np.asarray(c, float)
    for i in range(n): a = i * 2.39996 + seed; q = spread * (i / max(n - 1, 1)) ** .7; k = r.integers(0, 3); jar(M, c + [np.cos(a) * q, 0, np.sin(a) * q], r.uniform(.34, .62) * (1.15 if i == 0 else .9), (JAR, VASE, POT)[k], rgb(r.choice(["#b9693f", "#c98a5a", "#a85a38", "#d2a172"])), glaze=glazes[r.integers(0, len(glazes))], handles=k == 1)


def cart(M, c, yaw=20, g=None):
    """A two-wheeled hand cart, tipped on its shafts."""
    c = np.asarray(c, float); R_ = ry(yaw); at = lambda p: c + np.asarray(p, float) @ R_.T
    for i in range(6): M.box("wood", at((-.45 + .18 * i, .50, 0)), (.170, .035, .74), tone(OLDWOOD, .14), R_, bevel=.006, g=g)
    for s in (-1, 1):
        M.beam("wood", at((-.60, .47, s * .30)), at((1.25, .20, s * .22)), .06, .06, CEDAR, g=g); M.box("wood", at((-.02, .62, s * .37)), (1.06, .16, .03), tone(OLDWOOD, .1), R_, bevel=.006, g=g); w = np.linspace(0, 2 * np.pi, 21); M.tube("wood", [at((-.05 + .40 * np.cos(q), .42 + .40 * np.sin(q), s * .46)) for q in w], .036, CEDAR * .85, 5, g=g)
        for k in range(4): q = k * np.pi / 4; M.beam("wood", at((-.05 - .38 * np.cos(q), .42 - .38 * np.sin(q), s * .46)), at((-.05 + .38 * np.cos(q), .42 + .38 * np.sin(q), s * .46)), .034, .034, OLDWOOD * .9, g=g, step=9)
        M.lathe("wood", at((-.05, .42, s * .46)), [(-.05, .06), (.05, .06)], CEDAR * .7, 8, rot=R_ @ rx(90), g=g)
    M.beam("wood", at((-.05, .42, -.46)), at((-.05, .42, .46)), .05, .05, CEDAR * .7, g=g); [sack(M, at((-.30 + .33 * i, .52, .10 - .16 * (i % 2))), .40, yaw=40 * i) for i in range(3)]
