shader_type spatial;
render_mode specular_disabled;

// Alveria Tactics — battle-map terrain (built from map JSON by DioramaTerrainBuilder).
// World-aligned 64 texel/m tiles like hd2d_terrain_pixel, plus: masonry <-> wild rock, crisp grass/dirt
// patches, wall-foot ambient occlusion read from the map's height grid, and a planar-reflection clip.
// OPAQUE ONLY: never write ALPHA here (AGENTS.md rule 6).
//
// COLOR.r wild (0 masonry, 1 rock)   COLOR.g grass   COLOR.b baked light   COLOR.a dirt

uniform sampler2D cobble_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ashlar_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D height_map : filter_nearest, repeat_disable; // R = surface height of each tile
uniform vec2 map_size = vec2(15.0, 12.0);
uniform float water_y = -1.0;
uniform vec4 cobble_tint : source_color = vec4(0.80, 0.87, 0.90, 1.0);
uniform vec4 ashlar_tint : source_color = vec4(0.74, 0.79, 0.86, 1.0);
uniform vec4 rock_tint : source_color = vec4(0.70, 0.76, 0.86, 1.0);
uniform vec4 grass_tint : source_color = vec4(1.0);
uniform float grid_strength : hint_range(0.0, 1.0) = 0.22;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.62;

#include "hd2d_sharp_sample.gdshaderinc"
#include "hd2d_band_light.gdshaderinc"

varying vec3 v_world;
varying vec3 v_wnormal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float tile_h(vec2 p, float fallback) {
	if (p.x < 0.0 || p.y < 0.0 || p.x >= map_size.x || p.y >= map_size.y) {
		return fallback;
	}
	return texelFetch(height_map, ivec2(p), 0).r;
}

float patch_noise(vec2 p) {
	vec2 q = floor(p * 32.0) / 32.0;
	return texture(noise_tex, q * 0.117).r * 0.62 + texture(noise_tex, q * 0.53 + 0.37).r * 0.38;
}

void fragment() {
	// The mirrored water camera sits under the river: everything below the surface is invisible to it.
	if (CAMERA_POSITION_WORLD.y < water_y && v_world.y < water_y + 0.01) {
		discard;
	}
	vec3 an = abs(v_wnormal);
	float wild = COLOR.r;
	float ao = 1.0;
	vec3 col;
	if (an.y > 0.66) {
		vec2 uv = v_world.xz / 2.0;
		vec3 stone = sample_sharp(cobble_tex, uv, 0.8) * cobble_tint.rgb;
		vec3 rock = sample_sharp(rock_tex, uv, 0.8) * rock_tint.rgb * 1.05;
		col = wild > 0.5 ? rock : stone;
		float n = patch_noise(v_world.xz);
		float dirt_edge = n - mix(0.96, 0.10, COLOR.a);
		if (dirt_edge > 0.0) {
			col = sample_sharp(dirt_tex, uv, 0.8) * (dirt_edge < 0.02 ? 0.70 : 1.0);
		}
		float g = patch_noise(v_world.xz + 31.7);
		float grass_edge = g - mix(1.0, 0.06, COLOR.g);
		if (grass_edge > 0.0) {
			vec3 gr = sample_sharp(grass_tex, uv, 0.8) * grass_tint.rgb;
			col = gr * (grass_edge < 0.018 ? 0.62 : (grass_edge < 0.05 ? 1.22 : 1.0)); // dark rim, lit lip
		}
		if (grid_strength > 0.0 && v_world.x > 0.0 && v_world.x < map_size.x && v_world.z > 0.0 && v_world.z < map_size.y && wild < 0.5) {
			vec2 cell = abs(fract(v_world.xz) - 0.5);
			vec2 aa = fwidth(v_world.xz);
			vec2 line = smoothstep(vec2(0.5) - aa, vec2(0.5), cell);
			col = mix(col, col * 0.52 + vec3(0.03, 0.03, 0.06), grid_strength * 2.4 * max(line.x, line.y));
		}
		// Wall-foot occlusion from the four neighbours
		vec2 f = fract(v_world.xz);
		float h = v_world.y;
		float w = 1.0 - smoothstep(0.0, 0.62, f.x);
		float e = smoothstep(0.38, 1.0, f.x);
		float s = 1.0 - smoothstep(0.0, 0.62, f.y);
		float t = smoothstep(0.38, 1.0, f.y);
		float occ = w * clamp(tile_h(v_world.xz - vec2(1.0, 0.0), h) - h - 0.2, 0.0, 1.0);
		occ = max(occ, e * clamp(tile_h(v_world.xz + vec2(1.0, 0.0), h) - h - 0.2, 0.0, 1.0));
		occ = max(occ, s * clamp(tile_h(v_world.xz - vec2(0.0, 1.0), h) - h - 0.2, 0.0, 1.0));
		occ = max(occ, t * clamp(tile_h(v_world.xz + vec2(0.0, 1.0), h) - h - 0.2, 0.0, 1.0));
		ao = 1.0 - ao_strength * occ;
	} else {
		vec2 uv = (an.x > an.z ? vec2(v_world.z, -v_world.y) : vec2(v_world.x, -v_world.y)) / 2.0;
		col = wild > 0.5 ? sample_sharp(rock_tex, uv, 0.8) * rock_tint.rgb : sample_sharp(ashlar_tex, uv, 0.8) * ashlar_tint.rgb;
		// Faces sink into shade towards the ground in front of them; stone near the river is damp and dark.
		float base = tile_h(v_world.xz + v_wnormal.xz * 0.5, v_world.y - 1.0);
		ao = 1.0 - ao_strength * (1.0 - smoothstep(0.0, 0.70, v_world.y - base)) * step(base, v_world.y);
		// Waterline: soaked stone, a dark algae foot and one thin sheen row where the water has just lapped.
		float soak = v_world.y - water_y + (patch_noise(vec2((v_world.x + v_world.z) * 1.4, v_world.y * 0.4 + 3.0)) - 0.5) * 0.42;
		col = mix(col, col * vec3(0.44, 0.52, 0.62), 1.0 - smoothstep(0.34, 0.40, soak));
		col = mix(col, col * vec3(0.50, 0.66, 0.60), 1.0 - smoothstep(0.13, 0.17, soak));
		col += vec3(0.050, 0.062, 0.095) * step(abs(soak - 0.36), 0.013);
	}
	ALBEDO = col * ao * COLOR.b;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
