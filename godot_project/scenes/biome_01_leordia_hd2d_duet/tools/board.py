"""The board as the map JSON describes it: symbols, levels, the way stairs and ramps climb, the water lines. Nothing here invents a rule."""
import json, os
MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "map_leordia_bell_bridge.json"), encoding="utf-8"))
ROWS, LEGEND, E = MAP["grid_rows"], MAP["tile_legend"], float(MAP["elevation_step_m"])
W, H = MAP["dimensions"]["width"], MAP["dimensions"]["height"]
assert len(ROWS) == H and all(len(r) == W for r in ROWS), [len(r) for r in ROWS]
WATER, FLOOD, LOW = (MAP["river_rule"]["states"][k]["level_m"] for k in ("normal", "flood", "low"))


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def levels(x, z): l = LEGEND[sym(x, z)]; return [v * E for v in l.get("connects_elevations", [l["elevation"]])]
def level(x, z): return LEGEND[sym(x, z)]["elevation"] * E if sym(x, z) != " " else 0.0


def rise(x, z):
    """Direction (dx, dz) in which a flight of stairs climbs."""
    lo, hi = min(levels(x, z)), max(levels(x, z)); near = lambda a, b: levels(a, b) if sym(a, b) != " " else [lo]
    for sure in (True, False):
        for dx, dz in ((0, -1), (1, 0), (-1, 0), (0, 1)):
            if near(x + dx, z + dz) == [hi] and (near(x - dx, z - dz) == [lo] if sure else lo in near(x - dx, z - dz)): return dx, dz
    raise ValueError((x, z))
