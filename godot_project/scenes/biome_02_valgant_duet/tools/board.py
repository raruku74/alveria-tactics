"""The board as the map JSON describes it: symbols, heights and slopes. Nothing here invents a rule."""
import json, os
_P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "map_iron_gate.json")
MAP = json.load(open(_P, encoding="utf-8"))
ROWS, LEGEND, E = MAP["grid_rows"], MAP["tile_legend"], float(MAP["elevation_step_m"])
W, H = MAP["dimensions"]["width"], MAP["dimensions"]["height"]
SOLID = "#TKEHG~"


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "


def level(x, z):
    return LEGEND[sym(x, z)]["elevation"] * E if sym(x, z) != " " else 0.0


def slope(x, z):
    """Height at the north and the south edge of a tile."""
    s = sym(x, z)
    if s == " ": return 0.0, 0.0
    c = LEGEND[s].get("connects_elevations")
    return (c[1] * E, c[0] * E) if c else (level(x, z),) * 2
