// Upright pixel card, shared by the body and the silhouette behind cover. Cells may be wider than tall (128 x 64).
// One texel is metres_per_px of the world in every view: the card faces the camera, its depth is that of an upright
// board at the feet. Texels stay flat and square at any size; only the border between two is one screen pixel wide.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec2 sheet_cells = vec2(4.0, 1.0);
uniform vec2 cell_px = vec2(64.0, 64.0);
uniform float feet_px = 4.0;         // empty rows under the feet
uniform float sink_px = 0.0;         // rows below the waterline: the node then sits on the water surface
uniform float metres_per_px = 0.0159375;
uniform int frame = 0;
uniform bool flip_h = false;
uniform vec2 nudge_px = vec2(0.0);
uniform float lean = 0.0;             // texels the head (40 rows up) moves to the right of the screen
uniform vec3 to_sun = vec3(0.0);
varying vec3 v_pos;
varying float v_row;                 // sprite pixels above the anchor

void vertex() {
	vec2 px = vec2((UV.x - 0.5) * cell_px.x, (1.0 - UV.y) * cell_px.y - feet_px - sink_px) + nudge_px;
	vec3 anchor = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(INV_VIEW_MATRIX[1].xyz);
	mat4 pv = PROJECTION_MATRIX * VIEW_MATRIX;
	vec4 at = pv * vec4(anchor + (right * px.x + up * px.y * (up.y < 0.0 ? -1.0 : 1.0)) * metres_per_px, 1.0);
	vec3 upright = anchor + right * px.x * metres_per_px + vec3(0.0, px.y * metres_per_px, 0.0);
	vec4 deep = pv * vec4(upright, 1.0);
	POSITION = vec4(at.xy, deep.z / deep.w * at.w, at.w);
	v_pos = upright;
	v_row = px.y;
	// lit half a metre towards the sun: the figure is never swallowed by the shadow it casts itself
	VERTEX = (inverse(MODEL_MATRIX) * vec4(upright + to_sun * 0.55, 1.0)).xyz;
	UV = vec2((flip_h ? 1.0 - UV.x : UV.x) + float(frame), UV.y) * cell_px;     // in texels of the sheet
}

// Whole rows of texels slide sideways: the figure bends and not one pixel breaks.
vec2 leaned(vec2 uv) {
	return lean == 0.0 ? uv : uv + vec2(floor(max(v_row, 0.0) / 40.0 * lean + 0.5) * (flip_h ? 1.0 : -1.0), 0.0);
}

vec4 dot_at(ivec2 q) {
	int w = int(cell_px.x + 0.5);
	if (q.x < frame * w || q.x >= (frame + 1) * w || q.y < 0 || q.y >= int(cell_px.y + 0.5)) {
		return vec4(0.0);
	}
	vec4 c = texelFetch(albedo_tex, q, 0);
	return c.a > 0.5 ? vec4(c.rgb, 1.0) : vec4(0.0);
}

float solid(vec2 uv) {
	return dot_at(ivec2(floor(uv))).a;
}

vec4 drawing(vec2 uv, vec2 w) {
	vec2 q = uv - 0.5;
	vec2 i = floor(q);
	vec2 f = clamp((q - i - 0.5) / clamp(w, vec2(1e-4), vec2(1.0)) + 0.5, 0.0, 1.0);
	ivec2 k = ivec2(i);
	vec4 a = dot_at(k), b = dot_at(k + ivec2(1, 0)), c = dot_at(k + ivec2(0, 1)), d = dot_at(k + ivec2(1, 1));
	vec4 m = mix(mix(a, b, f.x), mix(c, d, f.x), f.y);       // premultiplied by the cut-out
	return vec4(m.rgb / max(m.a, 0.001), m.a);
}
