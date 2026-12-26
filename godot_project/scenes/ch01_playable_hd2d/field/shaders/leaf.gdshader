shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_opaque;

// Ivy, blossom, reeds and lilies: opaque cutout cards. COLOR = baked light, INSTANCE_CUSTOM = cell, kind, sway phase, size.

#include "common.gdshaderinc"

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 peek[4];
varying vec3 v_pos;
varying flat vec4 v_info;
varying vec3 v_gi;

void vertex() {
	v_info = INSTANCE_CUSTOM;
	v_gi = COLOR.rgb;
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = INSTANCE_CUSTOM.w;
	vec2 q = VERTEX.xy * size;
	float sway = sin(TIME * 1.3 + INSTANCE_CUSTOM.z * 6.28 + at.x * 0.8) * 0.6 + sin(TIME * 2.9 + INSTANCE_CUSTOM.z * 17.0) * 0.25;
	vec3 w;
	if (INSTANCE_CUSTOM.y < 0.5) {
		vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
		float bend = (INSTANCE_CUSTOM.x > 3.5 && INSTANCE_CUSTOM.x < 5.5) ? (VERTEX.y + 0.5) : 0.5;
		w = at + right * (q.x + sway * 0.075 * size * bend) + vec3(0.0, q.y, 0.0);
	} else if (INSTANCE_CUSTOM.y < 1.5) {
		vec3 n = MODEL_MATRIX[2].xyz;
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		w = at + right * (q.x + sway * 0.03 * size * (0.5 - VERTEX.y)) + vec3(0.0, q.y - size * 0.5, 0.0) + n * 0.05 * (0.5 - VERTEX.y);
	} else {
		vec3 r = MODEL_MATRIX[2].xyz;
		w = at + r * q.x + vec3(-r.z, 0.0, r.x) * q.y + vec3(sway * 0.02, 0.0, 0.0);
	}
	v_pos = w;
	VERTEX = w;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	NORMAL = vec3(0.0, 1.0, 0.0);
	UV = (UV + vec2(mod(INSTANCE_CUSTOM.x, 4.0), floor(INSTANCE_CUSTOM.x * 0.25))) / vec2(4.0, 2.0);
}

void fragment() {
	vec4 c = texture(leaf_tex, UV, -0.8);
	if (c.a < 0.42 || (CAMERA_POSITION_WORLD.y < 0.0 && v_pos.y < 0.06)) {
		discard;
	}
	if (!IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y > 0.0) {
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
		for (int i = 0; i < 4; i++) {
			if (peek[i].w > 0.0) {
				vec3 d = v_pos - peek[i].xyz;
				float along = dot(d, to_eye);
				if (along > 0.3 && 1.0 - smoothstep(peek[i].w * 0.62, peek[i].w, length(d - to_eye * along)) > bayer4(FRAGCOORD.xy)) {
					discard;
				}
			}
		}
	}
	c.rgb *= vec3(0.95, 0.90, 0.88) * mix(1.0, 0.56, smoothstep(0.30, 0.95, dot(c.rgb, vec3(0.33))));     // white petals keep their drawing in the sun
	vec3 dim = dusk_at(v_pos);
	ALBEDO = c.rgb * dim;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	EMISSION = c.rgb * v_gi * 1.25 * evening * dim + c.rgb * spell(v_pos, vec3(0.0, 1.0, 0.0));
	if (CAMERA_POSITION_WORLD.y > 0.0) {
		EMISSION += air(CAMERA_POSITION_WORLD, v_pos, FRAGCOORD.xy);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float thin = 0.44 + 0.34 * pow(max(dot(-VIEW, -normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz)), 0.0), 2.0);
		DIFFUSE_LIGHT += thin * mix(0.25, 1.0, ATTENUATION) * LIGHT_COLOR * through_wall(v_pos) / PI;
	} else {
		DIFFUSE_LIGHT += 0.55 * ATTENUATION * LIGHT_COLOR / PI;
	}
}
