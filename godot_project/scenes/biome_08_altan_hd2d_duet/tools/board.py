"""The board as the map JSON describes it: symbols, levels, the water line. Nothing here invents a rule."""
import json, os
MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "map_altan_white_horse_camp.json"), encoding="utf-8"))
ROWS, LEGEND, E = MAP["grid_rows"], MAP["tile_legend"], float(MAP["elevation_step_m"])
W, H = MAP["dimensions"]["width"], MAP["dimensions"]["height"]
assert len(ROWS) == H and all(len(r) == W for r in ROWS), [len(r) for r in ROWS]
WATER = float(MAP["water_level_m"])


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def levels(x, z): l = LEGEND[sym(x, z)]; return [v * E for v in l.get("connects_elevations", [l["elevation"]])]
def level(x, z): return LEGEND[sym(x, z)]["elevation"] * E if sym(x, z) != " " else 0.0
