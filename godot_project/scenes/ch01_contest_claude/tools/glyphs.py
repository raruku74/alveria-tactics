"""Pixel numerals, words and weapon icons for the board. Usage: python glyphs.py <out dir>"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw

DIGITS = {
"0": " ##### |#######|###.###|##...##|##...##|##...##|##...##|##...##|###.###|#######| ##### ",
"1": "  ###  | ####  |#####  |  ###  |  ###  |  ###  |  ###  |  ###  |  ###  |#######|#######",
"2": " ##### |#######|###.###|....###|...####|..####.|.####..|####...|###....|#######|#######",
"3": " ##### |#######|###.###|....###|..####.|..#####|....###|....###|###.###|#######| ##### ",
"4": "...####|..#####|..#####|.###.##|.##..##|###..##|#######|#######|....###|....###|....###",
"5": "#######|#######|###....|###....|######.|#######|....###|....###|###.###|#######| ##### ",
"6": " ##### |#######|###.###|###....|######.|#######|###.###|##...##|###.###|#######| ##### ",
"7": "#######|#######|....###|....###|...###.|...###.|..###..|..###..|.###...|.###...|.###...",
"8": " ##### |#######|###.###|###.###| ##### |#######|###.###|##...##|###.###|#######| ##### ",
"9": " ##### |#######|###.###|##...##|###.###|#######| ######|....###|###.###|#######| ##### ",
"+": "       |       |  ###  |  ###  |#######|#######|#######|  ###  |  ###  |       |       ",
}
FONT5 = {
"A": " ## |#  #|#  #|####|#  #|#  #|#  #", "B": "### |#  #|#  #|### |#  #|#  #|### ", "C": " ## |#  #|#   |#   |#   |#  #| ## ",
"D": "### |#  #|#  #|#  #|#  #|#  #|### ", "E": "####|#   |#   |### |#   |#   |####", "H": "#  #|#  #|#  #|####|#  #|#  #|#  #",
"I": "###| # | # | # | # | # |###", "K": "#  #|#  #|# # |##  |# # |#  #|#  #", "L": "#   |#   |#   |#   |#   |#   |####", "M": "#   #|## ##|# # #|# # #|#   #|#   #|#   #",
"R": "### |#  #|#  #|### |# # |#  #|#  #", "S": " ###|#   |#   | ## |   #|   #|### ", "T": "#####|  #  |  #  |  #  |  #  |  #  |  #  ", "!": "##|##|##|##|##|  |##", " ": "  |  |  |  |  |  |  ",
"G": " ###|#   |#   |# ##|#  #|#  #| ###", "U": "#  #|#  #|#  #|#  #|#  #|#  #| ## ", "N": "#  #|## #|## #|# ##|# ##|#  #|#  #", "O": " ## |#  #|#  #|#  #|#  #|#  #| ## ",
}


def grid(s):
    rows = s.split("|"); w = max(len(r) for r in rows)
    return np.array([[c == "#" for c in r.ljust(w)] for r in rows])


def inked(m, top, bottom, line, pad=2):
    """Vertical gradient letter with a dark two-pixel edge, heavier below (reads on any ground)."""
    h, w = m.shape; H, W = h + pad * 2 + 1, w + pad * 2
    big = np.zeros((H, W), bool); big[pad:pad + h, pad:pad + w] = m
    halo = np.zeros_like(big)
    for dy in (-1, 0, 1, 2):
        for dx in (-1, 0, 1): halo |= np.roll(np.roll(big, dy, 0), dx, 1)
    out = np.zeros((H, W, 4), np.uint8); out[halo] = (*line, 255)
    t = np.linspace(0, 1, h)
    for y in range(h):
        c = np.array(top) * (1 - t[y]) + np.array(bottom) * t[y]
        if y == 0: c = np.array([255, 255, 255])
        out[pad + y, pad:pad + w][m[y]] = (*c.astype(int), 255)
    return out


TONES = {"white": ((255, 255, 255), (214, 226, 246), (22, 24, 44)), "gold": ((255, 246, 190), (255, 176, 62), (64, 20, 22)),
         "green": ((226, 255, 214), (92, 220, 130), (12, 44, 40)), "red": ((255, 214, 190), (255, 92, 70), (58, 8, 24)), "blue": ((230, 250, 255), (110, 186, 255), (14, 26, 66))}


def digits(tone):
    cells = [inked(grid(DIGITS[d]), *TONES[tone]) for d in "0123456789+"]
    return np.concatenate(cells, 1)


def word(text, tone, big=1):
    gap = np.zeros((7, 1), bool)
    m = np.concatenate(sum(([grid(FONT5[c]), gap] for c in text), [])[:-1], 1)
    if big > 1: m = np.kron(m, np.ones((big, big), bool)).astype(bool)
    return inked(m, *TONES[tone])


def icon(kind):
    im = Image.new("RGBA", (18, 18), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    W, S, D, G, B, R = (240, 246, 255), (170, 190, 216), (92, 108, 140), (238, 188, 92), (146, 92, 54), (214, 66, 58)
    L = lambda p, c, w=1: d.line(p, fill=c, width=w)
    if kind == "sword":
        L((13, 2, 5, 10), W, 2); L((14, 3, 6, 11), S); L((3, 9, 8, 14), G, 2); L((5, 12, 2, 15), B, 2); d.point((2, 15), G)
    elif kind == "lance":
        L((11, 5, 2, 14), B, 2); d.polygon((15, 1, 14, 6, 11, 7, 9, 5, 10, 2), W); L((15, 1, 10, 6), S); L((9, 7, 7, 5), G)
    elif kind == "axe":
        L((12, 2, 3, 15), B, 2); d.polygon((8, 2, 12, 1, 16, 6, 14, 10, 12, 7, 9, 6), W); L((16, 6, 14, 10), S); L((9, 6, 12, 7), D)
    elif kind == "bow":
        d.arc((1, 0, 15, 16), -78, 78, fill=B, width=2); L((9, 1, 9, 15), S); L((2, 8, 15, 8), W); d.polygon((16, 8, 13, 6, 13, 10), G); L((2, 6, 4, 8), R); L((2, 10, 4, 8), R)
    elif kind == "fire":
        d.polygon((8, 1, 12, 6, 14, 11, 11, 16, 5, 16, 2, 11, 4, 7, 6, 9), (240, 96, 40)); d.polygon((8, 6, 11, 11, 9, 15, 6, 15, 5, 11), (255, 196, 80)); d.polygon((8, 10, 9, 13, 7, 14), W)
    elif kind == "wind":
        for y, c in ((4, W), (8, (150, 240, 190)), (12, (90, 200, 160))): L((2, y, 11, y), c); d.arc((8, y - 3, 14, y + 1), -100, 120, fill=c)
    elif kind == "thunder":
        d.polygon((10, 1, 4, 9, 8, 9, 6, 16, 13, 7, 9, 7, 12, 1), (255, 224, 96)); L((10, 1, 5, 9), W)
    elif kind == "staff":
        L((9, 6, 4, 15), B, 2); d.ellipse((6, 0, 14, 8), outline=G); d.ellipse((8, 2, 12, 6), fill=(150, 250, 180)); d.point((9, 3), W)
    elif kind == "shield":
        d.polygon((8, 1, 15, 3, 14, 10, 8, 16, 2, 10, 1, 3), G); d.polygon((8, 3, 13, 5, 12, 9, 8, 13, 4, 9, 3, 5), (70, 90, 150)); L((8, 4, 8, 12), W); L((4, 7, 12, 7), W)
    a = np.array(im); m = a[..., 3] > 0; halo = np.zeros_like(m)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1): halo |= np.roll(np.roll(m, dy, 0), dx, 1)
    a[halo & ~m] = (18, 18, 34, 255)
    return a


def rose(n=192):
    """The rose window as a casting circle: white tracery (r), petals of glass (g), hue wheel (b)."""
    y, x = np.mgrid[0:n, 0:n]; p = (np.stack([x, y], -1) + .5) / n * 2 - 1
    r = np.hypot(p[..., 0], p[..., 1]); a = np.arctan2(p[..., 1], p[..., 0])
    out = np.zeros((n, n, 4))
    line = lambda d, w: np.clip(1 - np.abs(d) / w, 0, 1)
    t = np.maximum.reduce([line(r - .965, .016), line(r - .90, .010), line(r - .56, .012), line(r - .235, .014), line(r - .10, .012)])
    k = 12; seg = np.pi * 2 / k; q = (a + seg / 2) % seg - seg / 2
    pet = np.hypot(r * np.cos(q) - .735, r * np.sin(q))
    t = np.maximum(t, line(pet - .145, .011) * (r > .56) * (r < .9))
    q2 = (a + seg) % seg - seg / 2
    t = np.maximum(t, line(r * np.sin(q2), .008) * (r > .56) * (r < .9))
    q3 = (a + seg / 2) % seg - seg / 2; lens = np.abs(r * np.sin(q3)) - .055 * np.sin(np.pi * np.clip((r - .235) / .325, 0, 1))
    t = np.maximum(t, line(lens, .010) * (r > .235) * (r < .56))
    ticks = ((a / (2 * np.pi) * 72) % 1 < .22) & (r > .915) & (r < .95); t = np.maximum(t, ticks * .7)
    glass = np.maximum.reduce([np.clip((.145 - pet) / .03, 0, 1) * (r > .56) * (r < .9), np.clip(-lens / .01, 0, 1) * (r > .235) * (r < .56) * .8, (r < .10) * 1.0])
    out[..., 0] = t; out[..., 1] = glass; out[..., 2] = (a / (2 * np.pi)) % 1; out[..., 3] = 1
    return (np.clip(out, 0, 1) * 255).astype(np.uint8)


def main(out):
    os.makedirs(out, exist_ok=True)
    save = lambda n, a: Image.fromarray(a).save(os.path.join(out, "ui_%s.png" % n))
    for t in TONES: save("num_" + t, digits(t))
    save("critical", word("CRITICAL!", "gold", 2)); save("break", word("BREAK!", "red", 2)); save("shield_break", word("SHIELD BREAK!", "gold", 2)); save("miss", word("MISS", "blue", 2))
    for k in ("sword", "lance", "axe", "bow", "fire", "wind", "thunder", "staff", "shield"): save("icon_" + k, icon(k))
    save("rose", rose())


if __name__ == "__main__":
    main(sys.argv[1])
