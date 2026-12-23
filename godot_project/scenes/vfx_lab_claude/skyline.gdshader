shader_type spatial;
render_mode unshaded, depth_draw_opaque, shadows_disabled, fog_disabled, cull_disabled;

// Painted parallax layer. Opaque cut-out; lit windows breathe a little.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform sampler2D art : source_color, filter_nearest, repeat_disable;
uniform float glow = 1.0;

void fragment() {
	vec4 c = texture(art, UV);
	if (c.a < 0.5) {
		discard;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 s = c.rgb; // unshaded materials work in sRGB here, see paint()
#else
	vec3 s = pow(c.rgb, vec3(1.0 / 2.2));
#endif
	float lit = smoothstep(0.25, 0.5, s.r - s.b);
	vec2 cell = floor(UV * vec2(textureSize(art, 0)) / 5.0);
	s *= mix(1.0, (0.93 + 0.07 * sin(TIME * 1.7 + hash21(cell) * 40.0)) * glow, lit);
	ALBEDO = paint(s);
}
