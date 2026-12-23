class_name DioramaTileSurface
extends RefCounted

## Where things sit on a tile in 3D: the surface strips an overlay is draped over, the spot a unit stands
## on, and the walking line between tiles. Stairs follow their treads, the ladder is climbed on its front.

const LADDER_FRONT: float = 1.17   ## metres from the tile's north edge to the face of the ladder prop
const LADDER_TOP: float = 0.66     ## same recess as DioramaTerrainBuilder.LADDER_RECESS


static func is_ladder(map: DioramaMapData, t: Vector2i) -> bool:
	return map.terrain(t) == "wooden_ladder"


## North -> south strips as [z0, h0, z1, h1] in world metres.
static func strips(map: DioramaMapData, t: Vector2i) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var z: float = float(t.y)
	if not map.is_ramp(t):
		var h: float = map.elevation(t)
		out.append(Vector4(z, h, z + 1.0, h))
		return out
	var r: Vector2 = map.ramp_range(t)
	if is_ladder(map, t):
		out.append(Vector4(z, r.y, z + LADDER_TOP, r.y))
		out.append(Vector4(z + LADDER_FRONT, r.y, z + LADDER_FRONT, r.x))
		return out
	var steps: int = DioramaTerrainBuilder.STAIR_STEPS
	var run: float = 1.0 / float(steps)
	var rise: float = (r.y - r.x) / float(steps)
	var above: float = r.y
	for i: int in range(steps):
		var h: float = r.y - rise * (float(i) + 0.5)
		out.append(Vector4(z + run * float(i), above, z + run * float(i), h))
		out.append(Vector4(z + run * float(i), h, z + run * float(i + 1), h))
		above = h
	return out


static func stand_point(map: DioramaMapData, t: Vector2i) -> Vector3:
	var c: Vector3 = map.tile_center(t)
	if is_ladder(map, t):
		c.z = float(t.y) + LADDER_FRONT + 0.05
	return c


## Polyline for walking along neighbouring tiles.
static func walk_line(map: DioramaMapData, tiles: Array[Vector2i]) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		if i > 0:
			var from: Vector2i = tiles[i - 1]
			var a: Vector3 = map.tile_center(from)
			var b: Vector3 = map.tile_center(t)
			if is_ladder(map, t) or is_ladder(map, from):
				var rung: Vector2i = t if is_ladder(map, t) else from
				var other: Vector2i = from if rung == t else t
				var face: Vector3 = stand_point(map, rung)
				var r: Vector2 = map.ramp_range(rung)
				var mid: PackedVector3Array = PackedVector3Array()
				if other.y > rung.y:      # foot of the ladder
					mid.append(Vector3(face.x, r.x, face.z))
				else:                     # over the top edge
					mid.append(Vector3(face.x, r.y + 0.02, face.z))
					mid.append(Vector3(face.x, r.y, float(rung.y) + LADDER_TOP - 0.05))
				if other == t:
					pts.append_array(mid)
				else:
					mid.reverse()
					pts.append_array(mid)
			else:
				var m: Vector3 = (a + b) * 0.5
				if map.is_ramp(from) != map.is_ramp(t):
					m.y = map.elevation(t) if map.is_ramp(from) else map.elevation(from)
				pts.append(m)
		pts.append(stand_point(map, t))
	return pts
