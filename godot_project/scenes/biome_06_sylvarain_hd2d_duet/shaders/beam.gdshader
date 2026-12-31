shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 木漏れ日の光の筋: shafts of light that fall between the crowns. A ribbon that follows the sun of the hour and turns its broad side to the
// camera. VERTEX of the lower edge = where it meets the ground, UV = metres across, metres along; COLOR = number, width / 4, length / 16.
#include "air.gdshaderinc"
uniform float beam_k = 0.0;                  // 0 none .. 1 morning mist full of light
uniform vec3 beam_light = vec3(1.0);
varying vec2 v_at;
varying float v_who;

void vertex() {
	vec3 up = -sun_dir;
	vec3 noon = -normalize(vec3(0.34, -0.72, -0.60));                           // the ribbons were laid out for this sun
	vec3 view = normalize(vec3(-0.44, 0.47, 0.762));
	vec3 foot = VERTEX - normalize(cross(noon, view)) * UV.x - noon * UV.y;
	VERTEX = foot + normalize(cross(up, view)) * UV.x + up * UV.y;
	v_at = vec2(UV.x / (COLOR.g * 2.0), UV.y / (COLOR.b * 16.0));
	v_who = COLOR.r;
	if (beam_k < 0.01) {
		VERTEX = foot;
	}
}

void fragment() {
	float drift = texture(noise_tex, vec2(v_at.x * 0.13 + v_who * 3.0 + TIME * 0.004, 0.31 + v_who)).r;
	float side = 1.0 - smoothstep(0.25, 1.0, abs(v_at.x));
	float ends = smoothstep(0.0, 0.12, v_at.y) * (1.0 - smoothstep(0.35, 1.0, v_at.y));
	float breath = 0.72 + 0.28 * sin(TIME * 0.23 + v_who * 20.0);
	ALBEDO = beam_light * beam_k * side * ends * smoothstep(0.30, 0.68, drift) * breath;
}
