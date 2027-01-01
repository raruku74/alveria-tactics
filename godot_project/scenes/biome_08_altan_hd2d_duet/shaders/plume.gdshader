shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// 背の高い穂草: one plume of tall grass each, hundreds in one draw. INSTANCE_CUSTOM = turn, number of its drawing, 1 on the far plain, phase. They bow where the wind
// blows, part round people (press), shrivel when the fire has passed (burn_tex) and lie down where horses ran.
#include "air.gdshaderinc"
#include "wind.gdshaderinc"
uniform vec4 press[16];                      // people in the grass: x, z, radius, how deep
uniform int press_n = 0;
uniform float mow = 0.0;                     // 1: the grass ducks, so that marks on the tiles can be read
varying vec3 v_pos;
varying vec4 v_light;
varying vec3 v_burn;                         // black, glowing, shadow of a cloud
varying float v_up;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float h = length(MODEL_MATRIX[1].xyz);
	float up = 1.0 - UV.y;
	float who = INSTANCE_CUSTOM.a;
	vec4 burn = burn_raw(foot.xz);
	float bite = (who - 0.5) * 0.5;
	float black = smoothstep(0.35, 0.60, burn.r + bite * step(0.001, burn.r));
	float flat_ = smoothstep(0.35, 0.60, burn.b + bite * step(0.001, burn.b)) * (1.0 - black);
	vec2 away = vec2(0.0);
	float low = 0.0;
	for (int i = 0; i < min(press_n, 16); i++) {
		vec2 d = foot.xz - press[i].xy;
		float k = smoothstep(press[i].z, press[i].z * 0.35, length(d)) * press[i].w;
		away += d / max(length(d), 0.05) * k;
		low = max(low, k);
	}
	h *= mix(1.0, 0.42, black) * mix(1.0, 0.50, low) * mix(1.0, 0.34, flat_) * mix(1.0, INSTANCE_CUSTOM.b > 0.5 ? 1.0 : 0.30, mow);
	float gust = gust_at(foot.xz);
	float ph = TIME * (2.1 + 0.5 * who) + foot.x * 0.9 + foot.z * 0.7 + who * 5.0;
	vec2 bow = wind_dir * (0.16 + 0.34 * gust + (0.05 + 0.08 * gust) * sin(ph)) * wind * mix(1.0, 0.15, black) + away * 0.55 + vec2(cos(who * 40.0), sin(who * 40.0)) * flat_ * 0.9;
	float turn = INSTANCE_CUSTOM.r;
	vec3 right = vec3(0.866 * cos(turn) - 0.5 * sin(turn), 0.0, 0.5 * cos(turn) + 0.866 * sin(turn));
	float w = h * mix(0.92, 1.25, max(black, flat_));
	vec3 p = foot + right * (UV.x - 0.5) * w + vec3(bow.x, 0.0, bow.y) * h * up * up * 0.8;
	p.y += up * h * (1.0 - 0.28 * dot(bow, bow)) - 0.02;
	v_pos = p;
	v_up = up;
	v_burn = vec3(black, burn.g * (0.4 + who), cloud_shade(foot.xz));
	v_light = light_here(foot.xz);
	float k = INSTANCE_CUSTOM.g;
	float cell = black > 0.5 ? 6.0 + mod(k, 4.0) : k;
	UV = (vec2(cell + clamp(who > 0.5 ? UV.x : 1.0 - UV.x, 0.02, 0.98), clamp(UV.y, 0.02, 0.98))) * CELL;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p + vec3(0.0, 0.10, 0.0), 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	float far_off = clamp(log2(max(1024.0 * max(length(dFdx(UV)), length(dFdy(UV))), 1.0)), 0.0, 2.0) * 0.5;
	if (t.a < mix(0.5, 0.36, far_off)) {
		discard;
	}
	vec3 alb = min(lin(t.rgb) * vec3(0.80, 0.68, 0.38), vec3(0.95));
	alb = mix(alb, alb * vec3(1.02, 0.86, 0.62), 0.0);
	alb = mix(alb, vec3(0.022, 0.019, 0.018) * (0.5 + 2.0 * t.g), v_burn.x);
	vec4 lit = v_light;
	lit.r = max(lit.r, 0.5);
	float deep = mix(0.42, 1.0, smoothstep(0.0, 0.6, v_up));
	vec3 e = alb * around(lit, vec3(0.0, 0.8, 0.4)) * deep * 1.10 + vec3(1.0, 0.30, 0.05) * v_burn.y * smoothstep(0.2, 0.9, t.g + v_up * 0.3) * 2.4;
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = alb * deep * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(-0.18, 0.80, 0.52, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float through = pow(max(dot(-VIEW, LIGHT), 0.0), 2.0) * 0.55;                 // plumes glow when the sun stands behind them
		SPECULAR_LIGHT += sunlit(ALBEDO * (0.42 + 0.50 * max(dot(NORMAL, LIGHT), 0.0) + through) * ATTENUATION * v_burn.z * sun_light);
	}
}
