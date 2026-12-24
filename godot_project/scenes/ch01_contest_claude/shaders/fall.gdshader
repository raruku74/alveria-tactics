shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

// Falling water: an opaque cutout sheet of running threads. UV.y runs down the fall in metres.

#include "common.gdshaderinc"

varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float x = (floor(UV.x * 9.0) + 0.5) / 9.0;
	float y = floor(UV.y * 42.0) / 42.0;
	float run = texture(noise_tex, vec2(x * 0.83 + 0.13, y * 0.55 - TIME * 1.25)).r;
	float fine = texture(noise_tex, vec2(x * 2.7, y * 1.7 - TIME * 2.1)).r;
	float side = abs(x - 0.5) * 2.0;
	float body = run * 0.65 + fine * 0.35 - side * side * 0.16 - UV.y * 0.05;
	if (body < 0.33) {
		discard;
	}
	vec3 deep = vec3(0.10, 0.34, 0.38) * evening;
	vec3 lit = vec3(0.55, 0.80, 0.82) * evening + through_wall(v_pos) * vec3(0.30, 0.20, 0.10);
	vec3 c = mix(deep, lit, smoothstep(0.38, 0.56, body));
	c = mix(c, vec3(0.95, 0.98, 0.94) * (0.35 + 0.65 * evening), step(0.57, body));
	ALBEDO = c * dusk_at(v_pos) + spell(v_pos, vec3(0.0, 0.0, 1.0));
}
