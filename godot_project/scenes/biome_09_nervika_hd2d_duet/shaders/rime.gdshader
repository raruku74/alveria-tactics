shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// つらら・氷瀑・氷塊: ice in the round, without any transparency: what one sees through it is computed, so it costs no sorting on a phone.
// UV.x carries the kind (64 for each): 0 icicles, falls, blocks   1 a still sheet   2 the black water of a fishing hole
#include "air.gdshaderinc"
#include "cut.gdshaderinc"
uniform float lamp_k = 0.0;
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = CUSTOM0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - v_pos);
	if (windowed(v_pos, eye, bayer4(FRAGCOORD.xy)) < 0.0) {
		discard;
	}
	vec3 n = v_nor / max(length(v_nor), 0.001);
	vec4 lit = open_light(v_light);
	vec4 a = texture(noise_tex, vec2(v_pos.x + v_pos.z * 0.6, v_pos.y * 0.35 + v_pos.z * 0.2) * 0.9);
	vec4 b = texture(noise_tex, v_pos.xz * 0.7 + v_pos.y * 0.31);
	vec3 wn = normalize(n + vec3(a.b - 0.5, (b.b - 0.5) * 0.4, a.a - 0.5) * (v_kind == 2 ? 0.15 : 0.55));
	float graze = pow(1.0 - clamp(dot(to_eye, wn), 0.0, 1.0), 3.0);
	vec3 body = lin(COLOR.rgb);
	vec3 deep = vec3(0.030, 0.200, 0.300);
	float milk = smoothstep(0.35, 0.70, a.r * 0.6 + b.r * 0.4);
	float run = texture(noise_tex, vec2((v_pos.x + v_pos.z) * 1.7, v_pos.y * 0.10 + v_pos.x * 0.4)).r * 0.6 + texture(noise_tex, vec2((v_pos.x - v_pos.z) * 4.3, v_pos.y * 0.22)).r * 0.4;       // ribs of white where the water ran
	milk = clamp(milk * 0.6 + smoothstep(0.46, 0.66, run) * (1.0 - abs(n.y)), 0.0, 1.0);
	vec3 alb = mix(deep, body, 0.30 + 0.62 * milk);
	if (v_kind == 1) {
		alb = mix(vec3(0.020, 0.120, 0.180), body * 0.85, 0.20 + 0.75 * milk);
	} else if (v_kind == 2) {
		alb = vec3(0.004, 0.012, 0.018);
	}
	float through = pow(max(dot(-to_eye, -sun_dir), 0.0), 2.0) * 0.35 + 0.20;      // light of the sky and the low sun shines through
	vec3 e = alb * around(lit, n) + body * snow_deep * lit.r * sky_light * through * (v_kind == 2 ? 0.0 : 1.0) + body * sun_light * snow_deep * 0.045 * lit.r * (v_kind == 2 ? 0.0 : 1.0);
	e += (sky_in(reflect(-to_eye, wn)) * lit.r + fire(lit.b) * 0.8) * (0.07 + 0.75 * graze);
	float k = veil(v_pos, eye);
	ALBEDO = alb * (1.0 - k);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = mix(e, air_color(v_pos, eye), k);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		vec3 c = ALBEDO * clamp(nl * 0.75 + 0.25, 0.0, 1.0);
		c += vec3(min(pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 90.0) * 2.4, 2.5)) * step(0.0, nl);
		SPECULAR_LIGHT += sunlit(c * ATTENUATION * sun_light);
	}
}
