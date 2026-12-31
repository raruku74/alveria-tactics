shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, ambient_light_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

// The covered wagons: solid models that stand among the drawn figures, so they are lit in the same generous way (they stay readable in the long
// morning shadows). Materials come from the skins of the town. OPAQUE CUTOUT: discard only, ALPHA is never written.
//   COLOR  tint / 2, mask (cloth: 1 = the band in the colour of this wagon)      CUSTOM1.w  layer

#include "common.gdshaderinc"

uniform sampler2DArray skin_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray skin_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D probe_tex : filter_linear, repeat_disable;
uniform vec4 probe_rect = vec4(-3.0, -3.0, 24.0, 24.0);
uniform vec3 band : source_color = vec3(1.0, 0.7, 0.2);
uniform float self_fill = 0.56;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 edge : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float dissolve = 0.0;
uniform float ghost = 0.0;
uniform vec4 ghost_color : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float thin = 0.0;
uniform float dusk_share = 0.30;
varying vec3 v_pos;
varying vec3 v_own;
varying flat float v_layer;
varying float v_top;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_own = VERTEX;
	v_layer = floor(CUSTOM1.w * 255.0 + 0.5);
	v_top = smoothstep(0.0, 0.45, v_pos.y - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y);
}

void fragment() {
	if (thin > bayer4(FRAGCOORD.xy)) {
		discard;
	}
	if (dissolve > 0.0) {
		float h = fract(sin(dot(floor(v_own * 26.0), vec3(12.99, 78.23, 37.71))) * 43758.55);
		if (h * 0.55 + 0.45 - v_top * 0.30 < dissolve) {
			discard;
		}
	}
	vec4 a = texture(skin_a, vec3(UV * 0.25, v_layer));
	vec4 b = texture(skin_b, vec3(UV * 0.25, v_layer));
	bool canvas = v_layer > 10.5 && v_layer < 11.5;
	vec3 tint = COLOR.rgb * 2.0;
	vec3 alb = a.rgb * a.rgb * (0.30 * a.rgb + 0.70) * tint * tint * 0.92 + 0.004;
	if (canvas) {                       // weathered sailcloth, not paper
		alb = COLOR.a > 0.5 ? band * band * (0.30 + 0.40 * a.g) : alb * vec3(0.82, 0.76, 0.64);
	}
	vec2 nxy = (b.xy * 2.0 - 1.0) * 0.8;
	vec3 geo = normalize(NORMAL);
	vec3 nv = normalize(TANGENT * nxy.x + BINORMAL * nxy.y + geo * sqrt(max(1.0 - dot(nxy, nxy), 0.05)));
	NORMAL = nv;
	vec3 n = mat3(INV_VIEW_MATRIX) * nv;
	if (ghost > 0.0) {
		if (ghost > bayer4(FRAGCOORD.xy)) {
			discard;
		}
		ALBEDO = vec3(0.0);
		EMISSION = ghost_color.rgb * (0.35 + 1.3 * dot(alb, vec3(0.3, 0.59, 0.11)));
	} else {
		vec3 gi = texture(probe_tex, (v_pos.xz - probe_rect.xy) / probe_rect.zw).rgb * vec3(1.02, 1.12, 1.30) * evening;
		float star = (1.0 - dot(dusk, vec3(0.333))) * max(0.0, 1.0 - dusk_share * 2.5);
		vec3 room = (self_fill + star * 0.84 + min(gi, vec3(1.4)) * 0.55) * (0.66 + 0.34 * n.y) * mix(0.72, 1.0, v_top) * mix(1.0, b.z, 0.6);
		vec3 dim = mix(vec3(1.0), dusk, dusk_share);
		vec3 lit = alb * room * 1.25 * dim + alb * spell(v_pos, n) * 1.2;
		float rim = pow(1.0 - clamp(abs(dot(normalize(VIEW), geo)), 0.0, 1.0), 3.0);
		lit += (0.03 + 0.35 * alb) * rim * vec3(0.42, 0.66, 0.86);
		float line = pow(1.0 - clamp(abs(dot(normalize(VIEW), geo)), 0.0, 1.0), 1.6);
		lit += edge.rgb * edge.a * (0.14 + 1.1 * line) * 0.55;
		ALBEDO = alb * (1.0 - flash.a) * dim;
		EMISSION = mix(lit, flash.rgb * 1.5, flash.a);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * clamp(dot(NORMAL, LIGHT) * 0.92 + 0.08, 0.0, 1.0) * 0.80;
	} else {
		float a = ATTENUATION / (1.0 + ATTENUATION * 0.6);
		DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0) * a * LIGHT_COLOR * 0.62 / PI;
	}
}
