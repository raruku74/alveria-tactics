shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// Side-coloured shape, drawn only where something hides a unit. An overlay pass; the body stays an opaque cutout. Behind a whole house it is
// loud: flat bright colour in three steps of the drawing, a pale rim, and a dark outline round it, so it stands out from sunlit tiles.

uniform vec4 tone : source_color = vec4(0.4, 0.7, 1.0, 1.0);
uniform float loud = 0.0;            // 0 = a barrel or the foot of a wall is in the way: thin and quiet

#include "billboard.gdshaderinc"

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 || v_row < mix(5.0, 0.0, loud)) {
		discard;
	}
	vec2 uv = leaned(UV);
	vec4 c = dot_at(ivec2(floor(uv)));
	float l = solid(uv - vec2(1.0, 0.0)), r = solid(uv + vec2(1.0, 0.0)), u = solid(uv - vec2(0.0, 1.0)), d = solid(uv + vec2(0.0, 1.0));
	float inner = l * r * u * d;
	if (c.a < 0.5) {
		float near = max(max(max(l, r), max(u, d)), max(max(solid(uv + vec2(1.0, 1.0)), solid(uv - vec2(1.0, 1.0))), max(solid(uv + vec2(1.0, -1.0)), solid(uv + vec2(-1.0, 1.0)))));
		if (near < 0.5 || loud < 0.01) {
			discard;
		}
		ALBEDO = vec3(0.004, 0.006, 0.018);
		ALPHA = 0.94 * loud * tone.a;
	} else {
		float lum = sqrt(dot(c.rgb, vec3(0.30, 0.59, 0.11)));
		float step_ = lum < 0.30 ? 0.50 : (lum < 0.58 ? 1.05 : 1.75);
		vec3 bright = mix(mix(tone.rgb, vec3(1.0), 0.45) * 2.6, tone.rgb * step_ * 1.3, inner);
		ALBEDO = mix(tone.rgb * mix(1.1, 0.34, inner), bright, loud);
		ALPHA = tone.a * mix(mix(0.85, 0.53, inner), 0.97, loud);
	}
}
