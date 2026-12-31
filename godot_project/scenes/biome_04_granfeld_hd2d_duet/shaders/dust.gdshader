shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 土煙: a few veils, one behind the other, that rise while rocks roll. thick 0 = clear air .. 1 = the thickest moment.
#include "air.gdshaderinc"
uniform float thick = 0.0;
varying vec3 v_pos;
varying float v_who;

void vertex() {
	v_who = COLOR.r;
	VERTEX.y += 0.35 * thick;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (thick < 0.01) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

void fragment() {
	vec2 p = vec2(dot(v_pos.xz, vec2(0.866, 0.5)), v_pos.y);
	float a = texture(noise_tex, p * vec2(0.085, 0.13) + vec2(TIME * 0.008 + v_who, v_who * 3.0)).r;
	float b = texture(noise_tex, p * vec2(0.21, 0.27) - vec2(TIME * 0.013, v_who * 2.0)).r;
	vec2 e = abs(UV - 0.5) * 2.0;
	float edge = (1.0 - smoothstep(0.45, 1.0, e.x)) * (1.0 - smoothstep(0.30, 1.0, e.y));
	float puff = smoothstep(0.24, 0.62, a * 0.60 + b * 0.40);
	vec3 lit = sky_light * 0.80 + sun_light * 0.26 + shade_floor * 2.0;
	ALBEDO = vec3(0.70, 0.67, 0.62) * lit * (0.86 + 0.30 * b);
	ALPHA = clamp(edge * puff * thick * 0.62, 0.0, 1.0);
}
