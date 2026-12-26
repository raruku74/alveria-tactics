shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;

// Stone, timber, gold and wax of the cathedral. Opaque only; pixel texture on world axes, baked light in the vertices.
// COLOR = tint rgb + openness, CUSTOM0 = square root of the baked light rgb + moss / wear mask.

#include "common.gdshaderinc"

uniform sampler2D grain_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // luminance, slope x, slope y, patches
uniform sampler2D floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 floor_rect = vec4(0.0, -2.0, 17.0, 17.0);
uniform int kind = 0;            // 0 stone, 1 wood, 2 gold, 3 wax
uniform float grain_ppm = 128.0;  // texels per metre
uniform float gi_scale = 1.6;
uniform vec3 gi_tint = vec3(1.02, 1.28, 1.62);
uniform vec4 peek[4];            // xyz = who must stay visible, w = radius (0 = off)
uniform float cutaway = 0.0;
uniform float marble = 0.0;     // the goddess: polished, nearly clean

varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_bake;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = NORMAL;
	v_bake = CUSTOM0;
}

void fragment() {
	bool mirror = CAMERA_POSITION_WORLD.y < 0.0;
	if (mirror && v_pos.y < 0.01) {
		discard;
	}
	float dither = bayer4(FRAGCOORD.xy);
	if (cutaway > dither) {
		discard;
	}
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	if (!mirror && !IN_SHADOW_PASS) {
		for (int i = 0; i < 4; i++) {
			if (peek[i].w > 0.0) {
				vec3 d = v_pos - peek[i].xyz;
				float along = dot(d, to_eye);
				if (along > 0.42 && v_pos.y > peek[i].y - 0.42) {
					float off = length(d - to_eye * along);
					if (1.0 - smoothstep(peek[i].w * 0.62, peek[i].w, off) > dither) {
						discard;
					}
				}
			}
		}
	}
	vec3 n = normalize(v_nor);
	vec3 an = abs(n);
	vec2 uv = an.y > max(an.x, an.z) ? v_pos.xz : (an.x > an.z ? v_pos.zy : v_pos.xy);
	bool drowned = v_pos.y < -0.004;
	if (drowned) {   // the water bends what lies under it
		uv += 0.030 * vec2(sin(v_pos.z * 5.0 + TIME * 1.3), cos(v_pos.x * 5.6 + TIME * 1.1)) * min(1.0, -v_pos.y * 4.0);
	}
	vec4 g = texture(grain_tex, uv * grain_ppm / vec2(textureSize(grain_tex, 0)));
	float patches = texture(grain_tex, uv * 0.031).a;
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	vec3 alb = tint * pow(g.r / 0.80, mix(1.9, 0.45, marble));
	vec2 slope = (g.gb - 0.5) * 2.0 * (1.0 - 0.8 * marble);
	float moss = v_bake.a;
	float gloss = 0.0;
	if (kind == 0) {
		alb *= mix(vec3(1.06, 0.99, 0.90), vec3(0.80, 0.88, 0.96), smoothstep(0.35, 0.66, patches) * (1.0 - 0.75 * marble));
		float tread = step(0.6, n.y);
		vec2 fuv = (v_pos.xz + (drowned ? 0.03 * vec2(sin(v_pos.z * 5.0 + TIME * 1.3), cos(v_pos.x * 5.6 + TIME * 1.1)) : vec2(0.0)) - floor_rect.xy) / floor_rect.zw;
		if (v_pos.y < 1.80 && v_pos.y > -0.6 && fuv.y < 1.0 && fuv.x > 0.0 && fuv.x < 1.0) {
			vec4 paint = texture(floor_tex, fuv);
			float riser = step(0.6, n.z) * smoothstep(0.96, 0.99, paint.a) * step(3.9, v_pos.z);   // the runner hangs down the steps
			float k = max(tread * paint.a, riser);
			alb = mix(alb, paint.rgb * (0.55 + 0.45 * g.r / 0.80), k);
			slope *= 1.0 - 0.6 * k;
		}
		float grow = moss + (patches - 0.5) * 1.3 + (g.a - 0.5) * 0.5 + 0.30 * n.y - 0.42 - 0.10 * smoothstep(1.5, 5.0, v_pos.y) - 0.22 * marble;
		float tuft = texture(grain_tex, uv * 0.55).r;
		float mk = smoothstep(0.02, 0.24, grow + (tuft - 0.80) * 0.9 + (g.r - 0.80) * 0.7);
		vec3 green = mix(vec3(0.060, 0.095, 0.030), vec3(0.185, 0.235, 0.060), clamp(g.r * 2.4 - 1.45 + n.y * 0.2 + (tuft - 0.8) * 1.2, 0.0, 1.0));
		alb = mix(alb, green, mk * 0.88 * step(0.0, v_pos.y));
		// soaked band and algae line above the water
		float soak = v_pos.y + 0.04 * sin(v_pos.x * 7.0 + v_pos.z * 9.0) + (g.a - 0.5) * 0.10;
		float wet = 1.0 - smoothstep(0.10, 0.20, soak);
		alb *= mix(vec3(1.0), vec3(0.66, 0.72, 0.72), wet);
		alb = mix(alb, vec3(0.040, 0.075, 0.045), (1.0 - smoothstep(0.02, 0.07, soak)) * 0.75 * (1.0 - tread));
		gloss = wet * tread;
	} else if (kind == 1) {
		float wet = 1.0 - smoothstep(0.02, 0.10, v_pos.y);
		alb *= mix(vec3(1.0), vec3(0.50, 0.52, 0.52), wet);
	}
	vec3 wn = n;
	if (an.y > max(an.x, an.z)) {
		wn = normalize(n + vec3(slope.x, 0.0, slope.y) * 0.75);
	} else if (an.x > an.z) {
		wn = normalize(n + vec3(0.0, slope.y, slope.x) * 0.75);
	} else {
		wn = normalize(n + vec3(slope.x, slope.y, 0.0) * 0.75);
	}
	vec3 gi = v_bake.rgb * v_bake.rgb * gi_scale * gi_tint * evening;
	if (kind == 0 && !drowned) {   // no paving stone may read as a pit: its corners sit in dark joints
		vec3 least = vec3(0.150, 0.185, 0.250) * evening * smoothstep(0.55, 0.9, n.y);
		gi = sqrt(gi * gi + least * least);
	}
	float ao = mix(0.55, 1.0, COLOR.a);
	vec3 amb = gi * ao * (1.0 + 0.55 * dot(wn - n, normalize(vec3(-0.4, 0.7, 0.4))));
	vec3 add = vec3(0.0);
	if (kind == 2) {   // old gilding: a warm and a cool band
		vec3 r = reflect(-to_eye, wn);
		float band = smoothstep(0.1, 0.9, r.y * 0.5 + 0.5);
		add = tint * (mix(vec3(0.10, 0.07, 0.10), vec3(1.0, 0.78, 0.48), pow(band, 3.0)) * 0.9 + pow(max(dot(r, -sun_dir), 0.0), 14.0) * 2.2);
	} else if (kind == 3) {
		add = vec3(1.0, 0.46, 0.14) * 0.55 * smoothstep(-0.10, 0.62, fract(v_pos.y * 0.0 + COLOR.a));
	} else if (gloss > 0.0) {
		vec3 r = reflect(-to_eye, wn);
		float film = smoothstep(0.30, 0.62, patches * 0.6 + g.r * 0.5) * gloss;      // puddles hold a piece of the sky
		add = vec3(1.0, 0.72, 0.46) * pow(max(dot(r, -sun_dir), 0.0), 22.0) * 0.7 * gloss + vec3(0.030, 0.070, 0.085) * evening * (0.35 + 1.1 * film);
	}
	if (drowned) {     // light is lost on the way down and back; the web of light dances on the stones
		float deep = -v_pos.y;
		float c = caustic(v_pos.xz * 0.21 + 0.37, TIME * 0.42 + 20.0);
		amb *= 1.0 + c * 1.6 * exp(-deep * 2.0);
		alb *= exp(-vec3(3.4, 0.90, 0.80) * deep * 1.35);
		add += vec3(0.010, 0.250, 0.275) * (1.0 - exp(-deep * 2.6)) * (0.35 + dot(gi, vec3(0.8)));
	}
	vec3 dim = dusk_at(v_pos);
	ALBEDO = alb * dim;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 1.0;
	EMISSION = (alb * amb + add) * dim + alb * spell(v_pos, wn);
	if (!mirror && !drowned) {
		EMISSION += air(CAMERA_POSITION_WORLD, v_pos, FRAGCOORD.xy);
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 c = v_pos.y < 0.0 ? vec3(0.75) : vec3(1.0);
		DIFFUSE_LIGHT += smoothstep(-0.02, 0.72, nl) * ATTENUATION * LIGHT_COLOR * through_wall(v_pos) * c / PI;
	} else {
		DIFFUSE_LIGHT += clamp(nl * 0.75 + 0.25, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
