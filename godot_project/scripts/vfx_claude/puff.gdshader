shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1; // smoke is not a wall: keeps hd2d_sprite_hidden's outline off units behind it

// Pixel smoke: opaque, three flat tones, eaten away from the edge instead of fading. Powder snow and stone dust.

#include "res://scripts/vfx_claude/paint.gdshaderinc"
#include "res://scripts/vfx_claude/flecks.gdshaderinc"

uniform vec3 lit = vec3(0.90, 0.97, 1.0);
uniform vec3 body = vec3(0.55, 0.74, 0.90);
uniform vec3 shade = vec3(0.33, 0.51, 0.76);
uniform vec3 light_dir = vec3(-0.4, 0.75, 0.5); // view space
uniform float floor_y = 0.0;
uniform float grow = 1.9;
uniform sampler2D noise_tex : filter_nearest, repeat_enable;

varying flat vec4 v_state; // k, seed, size in pixels, height above the floor

void vertex() {
	Fleck f = unpack_fleck(MODEL_MATRIX, clock, floor_y - 0.4);
	float s = f.size * (0.45 + grow * (1.0 - pow(1.0 - f.k, 2.2))) * fleck_alive(f);
	vec4 v = VIEW_MATRIX * vec4(f.pos, 1.0);
	v.xy += (UV - 0.5) * vec2(1.0, -1.0) * s * 1.25;
	VERTEX = v.xyz;
	v_state = vec4(f.k, f.rnd, max(6.0, floor(s * 1.25 * 56.0)), clamp((f.pos.y - floor_y) / 0.9, 0.0, 1.0));
}

void fragment() {
	vec2 uv = (floor(UV * v_state.z) + 0.5) / v_state.z;
	vec2 c = uv * 2.0 - 1.0;
	float n = texture(noise_tex, uv * 0.33 + v_state.y * vec2(7.1, 3.7) + v_state.x * 0.05).r;
	float m = texture(noise_tex, uv * 0.11 + v_state.y * vec2(1.3, 9.1)).r;
	float r = length(c) + (n - 0.5) * 1.0 + (m - 0.5) * 0.7;
	float eaten = 0.86 - 0.95 * smoothstep(0.25, 1.0, v_state.x);
	// Thin edge of loose grains, so a puff never reads as a pebble.
	if (r > eaten - 0.30 * bayer4x4(uv * v_state.z) * (0.4 + v_state.x)) {
		discard;
	}
	vec3 nrm = normalize(vec3(c.x + (n - 0.5) * 1.5, -c.y + (m - 0.5) * 1.5, 0.75));
	// Half of the light belongs to the whole cloud: neighbours melt together instead of each being a ball.
	float l = dot(nrm, normalize(light_dir)) * 0.55 + v_state.w * 0.42 + 0.20 - 0.20 * v_state.x + (n - 0.5) * 0.35;
	vec3 col = l > 0.62 ? lit : (l > 0.12 ? body : shade);
	ALBEDO = paint(col);
}
