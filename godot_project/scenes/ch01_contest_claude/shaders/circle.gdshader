shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Every spell in this place is the rose window: its tracery drawn in light on the floor, its glass lit petal by petal.

#include "common.gdshaderinc"

uniform sampler2D rose_tex : filter_linear, repeat_disable;
uniform vec3 color = vec3(1.0, 0.7, 0.3);
uniform float open = 0.0;        // 0..1 the circle writes itself
uniform float fade = 1.0;
uniform float stained = 0.5;     // share of the many-coloured glass
uniform float cells = 96.0;

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.666, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.40 / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float r = length(p);
	float turn = TIME * 0.35 * (r > 0.56 ? 1.0 : -1.4);
	mat2 m = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec3 t = texture(rose_tex, (m * p) * 0.5 + 0.5).rgb;
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float written = step(ang * 0.75 + (1.0 - r) * 0.25, open * 1.02);
	float glass = t.g * smoothstep(0.45, 1.0, open);
	vec3 tint = mix(color, mix(vec3(0.35), hue(t.b * 2.0), 0.8) * 1.3, stained);
	vec3 c = mix(color, vec3(1.0), 0.45) * t.r * 1.5 * written + tint * glass * (0.42 + 0.25 * sin(TIME * 9.0 + t.b * 40.0));
	c += color * 0.16 * step(r, 0.96) * open;
	c *= fade;
	if (max(c.r, max(c.g, c.b)) < 0.015) {
		discard;
	}
	ALBEDO = c;
	ALPHA = clamp(t.r * written * fade * 0.4, 0.0, 1.0);
}
