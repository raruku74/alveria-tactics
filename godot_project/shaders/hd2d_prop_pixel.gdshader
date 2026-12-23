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

// Battle-map options (all neutral by default)
uniform float moss_fix : hint_range(0.0, 1.0) = 0.0;       // neon Tripo moss -> dark olive
uniform vec4 cloth_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0); // a > 0: dye bright, unsaturated texels (banners)
uniform float cloth_wave = 0.0;                             // metres; flaps the free edges of a hanging cloth
uniform float water_clip_y = -1000.0;                       // hides submerged parts from the mirrored water camera
uniform float cutaway = 0.0;                                // 0..1 pixel dissolve so a landmark never hides the chosen tile
uniform float wet_height = 0.0;                             // metres of soaked stone above water_clip_y (0 = dry)
uniform vec2 local_keep_y = vec2(-1000.0, 1000.0);          // mesh-space slab that is drawn (used to open the chest)

#include "hd2d_sharp_sample.gdshaderinc"
#include "hd2d_band_light.gdshaderinc"

varying vec3 v_world;
varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
	if (cloth_wave > 0.0) {
		float hang = smoothstep(0.86, 0.25, VERTEX.y) * step(0.24, VERTEX.y) * step(0.0, VERTEX.z + 0.012);
		float phase = TIME * 2.6 + VERTEX.x * 9.0 - VERTEX.y * 7.0;
		VERTEX.z += (sin(phase) + 0.4 * sin(phase * 1.9)) * cloth_wave * hang * smoothstep(0.015, 0.06, abs(VERTEX.x));
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < water_clip_y && v_world.y < water_clip_y + 0.01) {
		discard;
	}
	if (cutaway > 0.0) {
		ivec2 c = ivec2(mod(FRAGCOORD.xy, 4.0));
		int x = c.x ^ c.y;
		int b = ((x & 1) << 3) | ((c.y & 1) << 2) | (x & 2) | ((c.y & 2) >> 1);
		if ((float(b) + 0.5) / 16.0 < cutaway) {
			discard;
		}
	}
	if (v_local.y < local_keep_y.x || v_local.y > local_keep_y.y) {
		discard;
	}
	vec3 col = use_sharp_bilinear ? sample_sharp(albedo_tex, UV, 1.0) : texture(albedo_tex, UV, -0.7).rgb;
	if (joint_contrast > 0.0) {
		// Unsharp against a coarser mip: mortar, cracks and plank gaps get darker, faces stay flat.
		float wide = dot(texture(albedo_tex, UV, 2.2).rgb, vec3(0.299, 0.587, 0.114));
		float here = dot(col, vec3(0.299, 0.587, 0.114));
		float ratio = clamp(here / max(wide, 0.01), 0.25, 2.0);
		col *= clamp(pow(ratio, joint_contrast), 0.30, 1.45);
	}
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, tex_saturation);
	if (moss_fix > 0.0) {
		float green = smoothstep(0.02, 0.14, col.g - max(col.r * 0.96, col.b));
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(0.34, 0.42, 0.20) * l * 1.05, green * moss_fix);
	}
	vec3 tint = albedo_tint.rgb;
	if (cloth_tint.a > 0.0) {
		float hi = max(col.r, max(col.g, col.b));
		float lo = min(col.r, min(col.g, col.b));
		float cloth = smoothstep(0.42, 0.58, lo) * (1.0 - smoothstep(0.10, 0.25, hi - lo));
		float fold = sin(v_local.x * 42.0 + sin(v_local.y * 9.0) * 0.9 + TIME * 1.1);
		tint = mix(tint, cloth_tint.rgb * (0.80 + 0.16 * step(-0.35, fold) + 0.16 * step(0.55, fold)), cloth * cloth_tint.a);
	}
	if (wet_height > 0.0) {
		float soak = v_world.y - water_clip_y + 0.05 * sin(v_world.x * 9.0 + v_world.z * 7.0) + 0.03 * sin(v_world.x * 23.0 - v_world.z * 17.0);
		col = mix(col, col * vec3(0.42, 0.50, 0.60), 1.0 - smoothstep(wet_height - 0.03, wet_height + 0.03, soak));
		col = mix(col, col * vec3(0.52, 0.66, 0.60), 1.0 - smoothstep(wet_height * 0.40, wet_height * 0.40 + 0.05, soak));
	}
	ALBEDO = col * tint;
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
