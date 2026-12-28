"""The board as the map JSON describes it: symbols, levels, the way stairs and the snow slide climb. Nothing here invents a rule."""
import json, os
MAP = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "map_nervika_winter_store.json"), encoding="utf-8"))
ROWS, LEGEND, E = MAP["grid_rows"], MAP["tile_legend"], float(MAP["elevation_step_m"])
W, H = MAP["dimensions"]["width"], MAP["dimensions"]["height"]
assert len(ROWS) == H and all(len(r) == W for r in ROWS), [len(r) for r in ROWS]

WATER = -.06 * E                                        # the surface of the ice; the rules call it height 0
BROOK, BROOK_HIGH = .56 * E, 1.36 * E                    # the frozen brook beside the plaza and above its fall


def sym(x, z): return ROWS[z][x] if 0 <= x < W and 0 <= z < H else " "
def levels(x, z): l = LEGEND[sym(x, z)]; return [v * E for v in l.get("connects_elevations", [l["elevation"]])]
def level(x, z): return LEGEND[sym(x, z)]["elevation"] * E if sym(x, z) != " " else 0.0


def rise(x, z):
    """Direction (dx, dz) in which a tile with two levels climbs."""
    if sym(x, z) in "ABCD": return 0, -1
    lo, hi = levels(x, z); near = lambda a, b: levels(a, b) if sym(a, b) != " " else [lo]
    for sure in (True, False):
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if near(x + dx, z + dz) == [hi] and (near(x - dx, z - dz) == [lo] if sure else lo in near(x - dx, z - dz)): return dx, dz
    raise ValueError((x, z))
