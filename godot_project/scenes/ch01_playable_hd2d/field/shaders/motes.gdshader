shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

// Petals on the wind, dust sparkling in the beams, embers over the fires: small cards moved by the clock alone.
// INSTANCE_CUSTOM = seed, kind (0 petal, 1 dust, 2 ember), speed, size in 1/270 of the picture's height.

#include "common.gdshaderinc"

uniform vec3 sun_color = vec3(1.0, 0.73, 0.44);
varying vec3 v_pos;
varying flat vec4 v_info;
varying float v_life;
varying vec2 v_uv;

void vertex() {
	v_info = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.x;
	float t = TIME * INSTANCE_CUSTOM.z + s * 97.0;
	vec3 p = at;
	v_life = 1.0;
	if (INSTANCE_CUSTOM.y < 0.5) {         // carried from the blossom tree across the nave
		float k = fract(t * 0.045);
		p = at + vec3(k * 17.0, -k * 5.2, k * 9.5) + vec3(sin(t * 1.1 + s * 9.0), sin(t * 1.7) * 0.5, cos(t * 0.9 + s * 5.0)) * 0.55;
		v_life = step(0.03, p.y);
	} else if (INSTANCE_CUSTOM.y < 1.5) {
		p = at + vec3(sin(t * 0.21 + s * 40.0), sin(t * 0.17 + s * 23.0) * 0.6, cos(t * 0.19 + s * 31.0)) * 0.9;
		v_life = 0.5 + 0.5 * sin(t * 1.3 + s * 60.0);
	} else {
		float k = fract(t * 0.42);
		p = at + vec3(sin(t * 2.3 + s * 11.0) * 0.16 * k + 0.35 * k * k, k * 1.7, cos(t * 1.9 + s * 7.0) * 0.16 * k + 0.25 * k * k);
		v_life = 1.0 - k;
	}
	v_pos = p;
	vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	v_uv = VERTEX.xy * 2.0;
	vec2 q = VERTEX.xy * INSTANCE_CUSTOM.w * (INSTANCE_CUSTOM.y < 0.5 ? 1.35 : 0.72) / 135.0;
	if (INSTANCE_CUSTOM.y < 0.5) {
		float w = t * 1.9;
		q = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * (q * vec2(1.0, 0.45 + 0.25 * sin(t * 3.1)));
	}
	POSITION = vec4(c.xy + q * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * c.w, c.z, c.w);
	VERTEX = p;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	if (length(v_uv) > (v_info.y < 0.5 ? 1.0 - 0.35 * smoothstep(0.2, 1.0, v_uv.x) * (1.0 - smoothstep(0.0, 0.3, abs(v_uv.y))) : 0.95)) {
		discard;
	}
	vec3 sun = through_wall(v_pos);
	float lit = max(sun.r, max(sun.g, sun.b));
	vec3 c;
	if (v_info.y < 0.5) {
		if (v_life < 0.5) { discard; }
		c = mix(vec3(0.46, 0.44, 0.52), vec3(1.0, 0.92, 0.84), step(0.15, fract(TIME * v_info.z * 0.9 + v_info.x * 13.0)));
		c *= 0.62 + 1.0 * sun * sun_color;
	} else if (v_info.y < 1.5) {
		if (lit < 0.12 || v_life < 0.45) { discard; }
		c = sun * sun_color * 1.5 + 0.12;
	} else {
		if (v_life < 0.08) { discard; }
		c = mix(vec3(0.75, 0.14, 0.03), vec3(1.0, 0.72, 0.28), v_life);
	}
	ALBEDO = c * mix(vec3(1.0), dusk, v_info.y < 1.5 ? 1.0 : 0.3);
}
