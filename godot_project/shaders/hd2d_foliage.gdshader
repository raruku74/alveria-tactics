shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

// Alveria Tactics — pixel-art plant cards (MultiMesh). Opaque cut-out, ALPHA is never written.
// INSTANCE_CUSTOM: x = atlas cell (0..7), y = wind phase, z = wind amount in metres, w = brightness

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float water_y = -1.0;

#include "hd2d_band_light.gdshaderinc"

varying flat float v_bright;
varying vec3 v_world;
varying vec2 v_card;

void vertex() {
	float cell = floor(INSTANCE_CUSTOM.x + 0.5);
	v_card = UV;
	v_bright = INSTANCE_CUSTOM.w;
	float loose = cell > 6.5 ? UV.y : 1.0 - UV.y; // ivy hangs from its top edge
	float gust = sin(TIME * 1.35 + INSTANCE_CUSTOM.y) + 0.45 * sin(TIME * 2.9 + INSTANCE_CUSTOM.y * 2.3);
	VERTEX.x += gust * INSTANCE_CUSTOM.z * loose * loose;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = (UV + vec2(mod(cell, 4.0), floor(cell / 4.0))) / vec2(4.0, 2.0);
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < water_y && v_world.y < water_y) {
		discard;
	}
	vec4 c = texture(atlas, UV);
	if (c.a < 0.5) {
		discard;
	}
	// Rounded clump normal: tops and the sunward side catch the light instead of a flat card.
	vec3 n = normalize(vec3((v_card.x - 0.5) * 1.3, 0.95 - v_card.y, 0.62));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c.rgb * tint.rgb * v_bright;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * 0.06;
}
