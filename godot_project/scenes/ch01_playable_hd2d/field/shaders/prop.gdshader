shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Tripo props inside the cathedral: master texture on the pixel grid, probe light, coloured sun. Opaque only.

#include "common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D probe_tex : filter_linear, repeat_disable;
uniform vec4 probe_rect = vec4(-3.0, -3.0, 24.0, 24.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float joint = 0.8;
uniform float sat = 0.8;
uniform float cloth_wave = 0.0;
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float ember = 0.0;
uniform vec2 keep_y = vec2(-100.0, 100.0);
uniform float gone = 0.0;
uniform vec4 peek[4];
varying vec3 v_pos;
varying vec3 v_nor;
varying vec3 v_loc;

void vertex() {
	v_loc = VERTEX;
	if (cloth_wave > 0.0) {
		float hang = smoothstep(0.86, 0.25, VERTEX.y) * step(0.24, VERTEX.y) * step(0.0, VERTEX.z + 0.012);
		float ph = TIME * 2.2 + VERTEX.x * 9.0 - VERTEX.y * 7.0;
		VERTEX.z += (sin(ph) + 0.4 * sin(ph * 1.9)) * cloth_wave * hang * smoothstep(0.015, 0.06, abs(VERTEX.x));
	}
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y < 0.0 && v_pos.y < 0.01) || v_loc.y < keep_y.x || v_loc.y > keep_y.y || gone > bayer4(FRAGCOORD.xy)) {
		discard;
	}
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	if (!IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y > 0.0) {
		for (int i = 0; i < 4; i++) {
			if (peek[i].w > 0.0) {
				vec3 d = v_pos - peek[i].xyz;
				float along = dot(d, to_eye);
				if (along > 0.42 && 1.0 - smoothstep(peek[i].w * 0.62, peek[i].w, length(d - to_eye * along)) > bayer4(FRAGCOORD.xy)) {
					discard;
				}
			}
		}
	}
	vec3 col = texture(albedo_tex, UV, -0.7).rgb;
	float wide = dot(texture(albedo_tex, UV, 2.2).rgb, vec3(0.299, 0.587, 0.114));
	float here = dot(col, vec3(0.299, 0.587, 0.114));
	col *= clamp(pow(clamp(here / max(wide, 0.01), 0.25, 2.0), joint), 0.30, 1.45);
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, sat);
	vec3 t = tint;
	if (dye.a > 0.0) {
		float hi = max(col.r, max(col.g, col.b));
		float lo = min(col.r, min(col.g, col.b));
		float cloth = smoothstep(0.42, 0.58, lo) * (1.0 - smoothstep(0.10, 0.25, hi - lo));
		float fold = sin(v_loc.x * 42.0 + sin(v_loc.y * 9.0) * 0.9 + TIME * 1.1);
		t = mix(t, dye.rgb * (0.80 + 0.16 * step(-0.35, fold) + 0.16 * step(0.55, fold)), cloth * dye.a);
	}
	col *= t;
	vec3 gi = texture(probe_tex, (v_pos.xz - probe_rect.xy) / probe_rect.zw).rgb * evening;
	vec3 dim = dusk_at(v_pos);
	ALBEDO = col * dim;
	ROUGHNESS = 1.0;
	float hot = ember * smoothstep(0.40, 0.62, v_loc.y) * smoothstep(0.30, 0.55, texture(albedo_tex, UV).r) * smoothstep(0.05, 0.2, texture(albedo_tex, UV).r - texture(albedo_tex, UV).b);
	EMISSION = col * gi * (0.62 + 0.38 * v_nor.y) * dim + vec3(1.0, 0.36, 0.08) * hot * 1.6 + col * spell(v_pos, v_nor);
	if (CAMERA_POSITION_WORLD.y > 0.0) {
		EMISSION += air(CAMERA_POSITION_WORLD, v_pos, FRAGCOORD.xy);
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += smoothstep(-0.05, 0.75, nl) * ATTENUATION * LIGHT_COLOR * through_wall(v_pos) / PI;
	} else {
		DIFFUSE_LIGHT += clamp(nl * 0.7 + 0.3, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
