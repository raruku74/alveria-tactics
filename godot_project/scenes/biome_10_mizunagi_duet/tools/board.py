"""The board as the map JSON describes it: symbols, levels and the way stairs climb. Nothing here invents a rule.
Below it stands the one thing the JSON does not know: how deep sandbar, mudflat and sea bed lie in the picture."""
import json, os
_P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "map_tide_torii.json")
MAP = json.load(open(_P, encoding="utf-8"))
ROWS, LEGEND, E = MAP["grid_rows"], MAP["tile_legend"], float(MAP["elevation_step_m"])
W, H = MAP["dimensions"]["width"], MAP["dimensions"]["height"]

# --- the look of the tide, in metres. The rules call all of this "height 0". ------------------------------------------------
BAR, FLAT, BED = -.42 * E, -.72 * E, -1.40 * E          # sandbar, mudflat, sea bed beside them
TIDE = [-.90 * E, -.56 * E, -.08 * E]                    # water level at 干潮, 中潮, 満潮


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "


def levels(x, z):
    l = LEGEND[sym(x, z)]; return [v * E for v in l.get("connects_elevations", [l["elevation"]])]


def level(x, z): return LEGEND[sym(x, z)]["elevation"] * E if sym(x, z) != " " else 0.0


def rise(x, z):
    """Direction (dx, dz) in which a tile with two levels climbs, or None if both its ends meet the upper level."""
    lo, hi = levels(x, z)
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        a, b = sym(x + dx, z + dz), sym(x - dx, z - dz)
        if a != " " and a not in "~" and levels(x + dx, z + dz) == [hi] and (b == " " or b in "~" or lo in levels(x - dx, z - dz)): return dx, dz
    return None
