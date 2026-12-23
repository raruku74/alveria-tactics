shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Afterimage of the dash: the sprite's own silhouette in silver, thinned out by an ordered dither.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform float fade = 0.0;   // 0 solid, 1 gone
uniform vec3 tint = vec3(0.62, 0.74, 0.96);

#include "res://shaders/hd2d_sprite_billboard.gdshaderinc"

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < 0.5 || bayer4x4(floor(FRAGCOORD.xy)) < fade) {
		discard;
	}
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = paint(mix(tint * 0.55, tint * 1.25, smoothstep(0.1, 0.7, l)));
	ALPHA = 0.80;
}
