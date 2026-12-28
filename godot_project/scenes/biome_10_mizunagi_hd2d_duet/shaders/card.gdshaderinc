// The upright pixel card of a figure, shared by the body and its silhouette behind walls. One texel is 1/54 m, always and in every
// view. The card faces the camera, so a figure of one metre looks one metre tall; its depth is that of an upright board at its feet.

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform float cells = 8.0;
uniform vec2 cell_px = vec2(64.0, 64.0);
uniform float frame = 0.0;
uniform bool flip = false;
const float TEXEL = 0.018518519;
varying vec3 v_pos;
varying float v_row;

void vertex() {
	vec2 px = vec2(VERTEX.x * cell_px.x, (VERTEX.y + 0.5) * cell_px.y - 4.0);
	vec3 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(INV_VIEW_MATRIX[1].xyz);
	mat4 pv = PROJECTION_MATRIX * VIEW_MATRIX;
	vec4 at = pv * vec4(foot + (right * px.x + up * px.y) * TEXEL, 1.0);
	vec3 upright = foot + right * px.x * TEXEL + vec3(0.0, px.y * TEXEL / max(abs(up.y), 0.2) * sign(up.y), 0.0);
	vec4 deep = pv * vec4(upright, 1.0);
	POSITION = vec4(at.xy, deep.z / deep.w * at.w, at.w);
	v_pos = foot + right * px.x * TEXEL + vec3(0.0, max(px.y, 0.0) * TEXEL, 0.0);
	v_row = px.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v_pos - vec3(0.400, -0.660, 0.640) * 0.55 + vec3(0.0, 0.05, 0.0), 1.0)).xyz;   // the sun is looked up in front of the own shadow
	UV = vec2((flip ? 1.0 - UV.x : UV.x) + frame, UV.y) * vec2(cell_px.x, cell_px.y);       // in texels of the sheet
}

vec4 dot_at(ivec2 q) {
	int lo = int(frame * cell_px.x + 0.5);
	if (q.x < lo || q.x >= lo + int(cell_px.x + 0.5) || q.y < 0 || q.y >= int(cell_px.y + 0.5)) {
		return vec4(0.0);
	}
	vec4 c = texelFetch(sheet, q, 0);
	return c.a > 0.5 ? vec4(c.rgb, 1.0) : vec4(0.0);
}

// Nearest pixels with clean edges at any size: inside a texel the colour is flat, only the border between two is one screen pixel wide.
vec4 drawing(vec2 uv, vec2 w) {
	vec2 q = uv - 0.5;
	vec2 i = floor(q);
	vec2 f = clamp((q - i - 0.5) / max(w, vec2(1e-4)) + 0.5, 0.0, 1.0);
	ivec2 k = ivec2(i);
	vec4 a = dot_at(k), b = dot_at(k + ivec2(1, 0)), c = dot_at(k + ivec2(0, 1)), d = dot_at(k + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
