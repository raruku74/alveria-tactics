shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Sheets of driven snow between the flakes: torn bands in two flat tones that race along the wind.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float travel = 0.0;
uniform float power = 0.0;
uniform float seed = 0.0;
uniform float front = 1.0;     // 0..1 along the ribbon
uniform float amp = 0.35;
uniform vec2 grid = vec2(480.0, 60.0);

void vertex() {
	float x = UV.x;
	VERTEX.y += sin(x * 5.2 + seed * 7.0 - travel * 0.22) * amp;
	VERTEX.y *= 1.0;
}

void fragment() {
	vec2 uv = (floor(UV * grid) + 0.5) / grid;
	// Long thin tears: one row of noise per few pixels of height, each racing at its own pace.
	float lane = floor(uv.y * grid.y / 2.0);
	float pace = 0.75 + 0.6 * hash21(vec2(lane, seed));
	float n = texture(noise_tex, vec2(uv.x * 0.42 - travel * 0.060 * pace + hash21(vec2(lane, 2.0)) * 0.10 + seed, uv.y * 0.55 + seed * 3.1)).r * 0.58
			+ texture(noise_tex, vec2(uv.x * 1.15 - travel * 0.150 * pace + seed * 5.0, uv.y * 2.10)).r * 0.42;
	float edge = 1.0 - pow(abs(uv.y * 2.0 - 1.0), 2.0);
	float ends = smoothstep(0.0, 0.10, uv.x) * smoothstep(0.0, 0.10, front - uv.x);
	float v = n * edge * ends;
	float cut = mix(0.80, 0.475, power);
	if (v < cut) {
		discard;
	}
	float grain = bayer4x4(FRAGCOORD.xy);
	float thick = step(cut + 0.045 + 0.05 * grain, v);
	if (v < cut + 0.05 * grain) {
		discard;
	}
	ALBEDO = paint(mix(vec3(0.34, 0.54, 0.86), vec3(0.74, 0.90, 1.0), thick));
	ALPHA = mix(0.26, 0.44, thick) * min(1.0, power * 1.6);
}
