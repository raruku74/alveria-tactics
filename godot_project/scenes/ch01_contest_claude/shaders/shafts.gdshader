shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

// Dust in the light: marches every pixel's view ray through the sun mask of the north wall, so each window throws
// its own coloured beam that stops at whatever it touches. Also carries the low mist over the water.

#include "common.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun_color = vec3(1.0, 0.73, 0.44);
uniform float density = 0.021;
uniform int steps = 30;
uniform vec3 mist_color = vec3(0.32, 0.40, 0.44);
uniform float mist = 0.010;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	vec3 hit = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 o = CAMERA_POSITION_WORLD;
	vec3 dir = hit - o;
	float len = length(dir);
	dir /= len;
	vec3 lo = vec3(-4.0, 0.0, -1.5);
	vec3 hi = vec3(21.0, 10.5, 15.5);
	vec3 t0 = (lo - o) / dir;
	vec3 t1 = (hi - o) / dir;
	vec3 a = min(t0, t1);
	vec3 b = max(t0, t1);
	float near = max(max(a.x, a.y), max(a.z, 0.0));
	float far = min(min(b.x, b.y), min(b.z, len));
	vec3 acc = vec3(0.0);
	if (far > near) {
		float st = (far - near) / float(steps);
		float j = bayer4(FRAGCOORD.xy);
		for (int i = 0; i < steps; i++) {
			vec3 p = o + dir * (near + (float(i) + j) * st);
			float dust = 0.35 + 1.3 * texture(noise_tex, p.xy * 0.13 + vec2(p.z * 0.09, TIME * 0.008)).r * texture(noise_tex, p.zy * 0.17 - vec2(TIME * 0.011, 0.0)).r * 2.0;
			acc += through_wall(p) * dust * (0.55 + 0.45 * smoothstep(0.0, 5.0, p.y));
		}
		acc *= st * density;
		float phase = 0.35 + 1.25 * pow(max(dot(dir, -sun_dir), 0.0), 2.0);
		acc *= sun_color * phase * (d > 0.9999 || d < 0.0001 ? 0.30 : 1.0);   // the open sky keeps its own colours
	}
	// mist: only what lies far behind the board
	float haze = 1.0 - exp(-max(len - 44.0, 0.0) * mist);
	ALBEDO = (acc + mist_color * haze * 0.4) * dusk;
}
