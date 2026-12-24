// Upright pixel card, shared by the body and the silhouette behind cover. Cells may be wider than tall (128 x 64).
// One texel = N whole world pixels; the anchor (feet or waterline) is snapped, so a figure never shimmers.

uniform vec2 sheet_cells = vec2(4.0, 1.0);
uniform vec2 cell_px = vec2(64.0, 64.0);
uniform float feet_px = 4.0;         // empty rows under the feet
uniform float sink_px = 0.0;         // rows below the waterline: the node then sits on the water surface
uniform float metres_per_px = 0.0159375;
uniform int frame = 0;
uniform bool flip_h = false;
uniform float card_scale = 1.0;       // world pixels per texel: 0.5, 1, 2 ... one value for everybody, set from the zoom
uniform vec2 nudge_px = vec2(0.0);
uniform float lean = 0.0;             // texels the head (40 rows up) moves to the right of the screen
uniform vec3 to_sun = vec3(0.0);
varying vec3 v_pos;
varying float v_row;                 // sprite pixels above the anchor

void vertex() {
	vec2 px = vec2((UV.x - 0.5) * cell_px.x, (1.0 - UV.y) * cell_px.y - feet_px - sink_px) + nudge_px;
	vec3 anchor = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 upright = anchor + right * px.x * metres_per_px + vec3(0.0, 1.0, 0.0) * px.y * metres_per_px;
	vec4 ca = PROJECTION_MATRIX * VIEW_MATRIX * vec4(anchor, 1.0);
	vec4 cu = PROJECTION_MATRIX * VIEW_MATRIX * vec4(anchor + vec3(0.0, metres_per_px, 0.0), 1.0);
	vec4 cz = PROJECTION_MATRIX * VIEW_MATRIX * vec4(upright, 1.0);
	vec2 half_vp = VIEWPORT_SIZE * 0.5;
	vec2 a_px = floor((ca.xy / ca.w) * half_vp + half_vp + 0.5) - half_vp;
	float n = card_scale;
	float up_sign = sign(cu.y / cu.w - ca.y / ca.w);
	vec2 ndc = (a_px + vec2(px.x, px.y * up_sign) * n) / half_vp;
	POSITION = vec4(ndc * ca.w, cz.z / cz.w * ca.w, ca.w);
	v_pos = upright;
	v_row = px.y;
	// lit half a metre towards the sun: the figure is never swallowed by the shadow it casts itself
	VERTEX = (inverse(MODEL_MATRIX) * vec4(upright + to_sun * 0.55, 1.0)).xyz;
	UV = (vec2(flip_h ? 1.0 - UV.x : UV.x, UV.y) + vec2(float(frame), 0.0)) / sheet_cells;
}

// Whole rows of texels slide sideways: the figure bends and not one pixel breaks. x < -0.5 = outside of the cell.
vec2 leaned(vec2 uv) {
	if (lean == 0.0) {
		return uv;
	}
	float move = floor(max(v_row, 0.0) / 40.0 * lean + 0.5) * (flip_h ? 1.0 : -1.0);
	vec2 q = uv + vec2(move / (sheet_cells.x * cell_px.x), 0.0);
	return floor(q.x * sheet_cells.x) == float(frame) ? q : vec2(-1.0, uv.y);
}
