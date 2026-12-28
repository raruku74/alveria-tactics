// The upright pixel card of a figure, shared by the body and its silhouette behind walls. The foot is snapped to whole
// pixels and one texel covers card_scale whole pixels, so a figure never shimmers.

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float cells = 8.0;
uniform vec2 cell_px = vec2(64.0, 64.0);
uniform float frame = 0.0;
uniform bool flip = false;
uniform float card_scale = 1.0;       // world pixels per texel, the same for everybody
uniform float px_per_m = 40.0;
varying vec3 v_pos;
varying float v_row;

void vertex() {
	vec2 px = vec2(VERTEX.x * cell_px.x, (VERTEX.y + 0.5) * cell_px.y - 4.0);
	vec3 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float m = card_scale / px_per_m;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 upright = foot + right * px.x * m + vec3(0.0, px.y * m / 0.809, 0.0);
	mat4 pv = PROJECTION_MATRIX * VIEW_MATRIX;
	vec4 cf = pv * vec4(foot, 1.0);
	vec4 cu = pv * vec4(foot + vec3(0.0, 0.1, 0.0), 1.0);
	vec4 cz = pv * vec4(upright, 1.0);
	vec2 half_vp = VIEWPORT_SIZE * 0.5;
	vec2 at = floor(cf.xy / cf.w * half_vp + half_vp + 0.5) - half_vp;
	vec2 ndc = (at + vec2(px.x, px.y * sign(cu.y / cu.w - cf.y / cf.w)) * card_scale) / half_vp;
	POSITION = vec4(ndc * cf.w, cz.z / cz.w * cf.w, cf.w);
	v_pos = upright;
	v_row = px.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(foot + right * px.x * m + vec3(0.0, max(px.y, 0.0) * 0.0255, 0.0) - vec3(0.575, 0.0, 0.818) * 0.45, 1.0)).xyz;   // lit in front of its own shadow
	UV = vec2((flip ? 1.0 - UV.x : UV.x) + frame, UV.y) / vec2(cells, 1.0);
}

float solid(vec2 uv) {
	float lo = frame / cells;
	float hi = (frame + 1.0) / cells;
	return uv.x < lo || uv.x > hi || uv.y < 0.0 || uv.y > 1.0 ? 0.0 : step(0.5, texture(sheet, uv).a);
}
