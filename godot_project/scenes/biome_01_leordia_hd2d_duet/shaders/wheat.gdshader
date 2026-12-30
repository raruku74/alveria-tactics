shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_opaque;
// 麦: a MultiMesh of cards, one pixel as large as a pixel of the figures. INSTANCE_CUSTOM = drawing 0..4, height, random number, -.
// Wind runs over the field in long waves. burn_tex tells which stalks stand, burn or lie in ashes. Round a figure the stalks give way.
#include "air.gdshaderinc"
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-5.0, -5.0, 34.0, 28.0);
uniform float wind = 1.0;
uniform vec4 stood[8];                       // feet of people who stand in a field, w = 1 when used
uniform vec3 dye = vec3(1.0);
varying vec3 v_pos;
varying vec4 v_who;                          // height in the card 0..1, burnt, random, glow
varying float v_wave;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	vec3 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float up = 1.0 - UV.y;
	float burnt = 0.0, glow = 0.0;
	if (burn_on > 0.5) {
		vec4 b = textureLod(burn_tex, (foot.xz - burn_rect.xy) / burn_rect.zw, 0.0);
		burnt = smoothstep(0.30, 0.62, b.r + (c.b - 0.5) * 0.36);
		glow = smoothstep(0.10, 0.34, b.r + (c.b - 0.5) * 0.2) * (1.0 - smoothstep(0.72, 0.96, b.r + (c.b - 0.5) * 0.3));
	}
	float row = burnt > 0.5 ? 6.0 : 4.0;
	float k = burnt > 0.5 ? mod(c.r, 4.0) : c.r;
	UV = vec2((k + mix(0.003, 0.997, UV.x)) / 16.0, (row + mix(0.003, 0.997, UV.y)) / 16.0);
	float tall = c.g;
	for (int i = 0; i < 8; i++) {
		if (stood[i].w > 0.5) {
			vec2 d = foot.xz - stood[i].xz;
			float r = length(d);
			tall *= mix(0.42, 1.0, smoothstep(0.20, 0.62, r));
			foot.xz += d / max(r, 0.05) * smoothstep(0.55, 0.1, r) * 0.18;
		}
	}
	vec3 right = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	float gust = textureLod(noise_tex, foot.xz * vec2(0.030, 0.021) - vec2(TIME * 0.052, TIME * 0.018), 0.0).r;
	float wave = smoothstep(0.34, 0.72, gust);
	float sway = (0.10 * wave + 0.035 * sin(TIME * 2.1 + foot.x * 1.7 + foot.z * 1.1 + c.b * 3.0)) * up * up * wind * (1.0 - burnt);
	vec3 w = foot + right * VERTEX.x * 1.1852 + vec3(0.0, up * 1.1852 * tall * mix(1.0, 0.9, burnt), 0.0) + vec3(0.86, -0.18, 0.36) * sway;
	v_pos = w;
	v_wave = wave * (1.0 - burnt);
	v_who = vec4(up, burnt, c.b, glow);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * normalize(vec3(-0.10, 0.92, 0.40)));
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	float step_ = float(textureSize(leaf_tex, 0).x) * max(length(dFdx(UV)), length(dFdy(UV)));
	if (t.a < mix(0.5, 0.34, clamp(log2(max(step_, 1.0)) * 0.5, 0.0, 1.0))) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	vec4 lit = open_light(texture(floorlight_tex, (v_pos.xz - floor_rect.xy) / floor_rect.zw));
	lit.r = max(lit.r, 0.25);
	float low = smoothstep(0.02, 0.58, v_who.x);                                // little light gets down between the stalks
	vec3 alb = lin(t.rgb) * vec3(0.92, 0.86, 0.84) * dye * mix(0.58, 1.10, low) * (0.88 + 0.26 * v_who.z) * (1.0 + 0.16 * v_wave * v_who.x);
	alb *= 0.90 + 0.24 * texture(noise_tex, v_pos.xz * 0.055).r;
	alb = mix(alb, alb * 1.7 + vec3(0.020, 0.017, 0.015), v_who.y);
	float hot = v_who.w;
	vec3 add = vec3(0.0);
	if (hot > 0.01) {
		float lick = texture(noise_tex, vec2(v_pos.x * 0.6 + v_pos.z * 0.4, v_pos.y * 0.7 - TIME * 0.9)).r;
		alb *= mix(1.0, 0.30, hot * 0.8);
		add = vec3(1.0, 0.30, 0.04) * hot * smoothstep(0.42, 0.72, lick + 0.18 * hot) * 2.4;
	}
	vec3 e = alb * (around(lit, vec3(0.0, 0.8, 0.3)) * mix(0.70, 1.0, low) + embers(v_pos, vec3(0.0, 1.0, 0.0)) * (1.0 - 0.5 * v_who.y)) + add;
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - air.a) * used_to(lit.b) * mix(0.72, 1.0, low);
	EMISSION = mix(e, air.rgb, air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-0.12, 0.90, 0.42)), 0.0)).xyz);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0) * 0.35;
		SPECULAR_LIGHT += sunlit(ALBEDO * (smoothstep(-0.25, 1.0, dot(NORMAL, LIGHT)) * 0.98 + through) * ATTENUATION * sun_light);
	}
}
