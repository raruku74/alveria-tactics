shader_type spatial;
render_mode specular_disabled;

// Alveria Tactics — HD-2D prop shader (Tripo 3D meshes).
// Pixel-grid mode : feed the 1024px master (mipmapped). The low-res world viewport makes the pixels,
//                   this shader only sharpens joints/cracks so they survive at ~66 px per metre.
// HD-native mode  : feed the *_pixel.png atlas; sharp-bilinear keeps its texels crisp.
// OPAQUE ONLY: never write ALPHA here (AGENTS.md rule 6).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.55;
uniform bool use_sharp_bilinear = true;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float joint_contrast : hint_range(0.0, 3.0) = 0.0;
uniform float tex_saturation : hint_range(0.0, 2.0) = 1.0;

// Self-lit region (lamp glass, embers): warm bright texels inside a world-space sphere.
uniform vec3 emit_center = vec3(0.0);
uniform float emit_radius = 0.0;
uniform vec4 emit_color : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform float emit_energy = 1.0;
uniform float emit_threshold : hint_range(0.0, 1.0) = 0.35;

#include "hd2d_sharp_sample.gdshaderinc"
#include "hd2d_band_light.gdshaderinc"

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = use_sharp_bilinear ? sample_sharp(albedo_tex, UV, 1.0) : texture(albedo_tex, UV, -0.7).rgb;
	if (joint_contrast > 0.0) {
		// Unsharp against a coarser mip: mortar, cracks and plank gaps get darker, faces stay flat.
		float wide = dot(texture(albedo_tex, UV, 2.2).rgb, vec3(0.299, 0.587, 0.114));
		float here = dot(col, vec3(0.299, 0.587, 0.114));
		float ratio = clamp(here / max(wide, 0.01), 0.25, 2.0);
		col *= clamp(pow(ratio, joint_contrast), 0.30, 1.45);
	}
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, tex_saturation);
	ALBEDO = col * albedo_tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	if (emit_radius > 0.0) {
		float inside = 1.0 - smoothstep(emit_radius * 0.85, emit_radius, distance(v_world, emit_center));
		float hot = smoothstep(emit_threshold, emit_threshold + 0.2, col.r) * smoothstep(0.02, 0.12, col.r - col.b);
		EMISSION = emit_color.rgb * emit_energy * inside * hot * (0.35 + col.r);
	}
}
