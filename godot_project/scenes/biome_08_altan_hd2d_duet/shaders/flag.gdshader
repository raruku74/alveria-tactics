shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// 部族旗・吹き流し: every cloth of the map in one draw, all of them flying where the wind blows, so they tell its direction at a glance.
// The mesh is a sheet of 1 x 1 (x away from the pole, y down); the instance stands where the cloth is tied, its scale is length and height.
// INSTANCE_CUSTOM = design on the sheet (-1 none), phase, how deep the end is cut in, 1 = a seam of gold. COLOR = dye.
#include "air.gdshaderinc"
#include "wind.gdshaderinc"
uniform float through = 0.62;                // how much light comes through the cloth
varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat vec4 v_who;
varying vec2 v_at;
varying vec2 v_size;

vec3 hang(vec2 q, vec3 tie, vec2 size, float ph, float gust) {
	float amp = (0.05 + 0.10 * q.x) * size.x * (0.6 + 0.6 * gust) * wind;
	float a = q.x * 7.0 / max(size.x, 0.6) * size.x - TIME * (5.2 + 1.5 * gust) + ph * 6.283;
	float fly = mix(1.25, 0.20, wind * (0.55 + 0.45 * gust));                     // in a lull the cloth sinks
	vec2 side = vec2(-wind_dir.y, wind_dir.x);
	vec3 p = vec3(0.0);
	p.xz = wind_dir * q.x * size.x * cos(fly) + side * sin(a + q.y * 1.1) * amp * q.x;
	p.y = -q.y * size.y - sin(fly) * q.x * size.x * 0.75 + cos(a * 0.7 + q.y) * amp * 0.35 * q.x;
	return tie + p;
}

void vertex() {
	vec3 tie = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 q = UV;
	float gust = gust_at(tie.xz);
	vec3 p = hang(q, tie, size, INSTANCE_CUSTOM.g, gust);
	vec3 a = hang(q + vec2(0.03, 0.0), tie, size, INSTANCE_CUSTOM.g, gust) - p, b = hang(q + vec2(0.0, 0.05), tie, size, INSTANCE_CUSTOM.g, gust) - p;
	v_nor = normalize(cross(b, a));
	v_pos = p;
	v_at = q;
	v_size = size;
	v_who = INSTANCE_CUSTOM;
	v_light = light_here(tie.xz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * v_nor);
}

void fragment() {
	float cut_ = v_who.b * (1.0 - abs(v_at.y * 2.0 - 1.0));
	if (v_at.x > 1.0 - cut_) {                                                  // swallow-tailed
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 n = normalize(v_nor);
	n *= dot(n, eye - v_pos) < 0.0 ? -1.0 : 1.0;
	vec3 alb = lin(COLOR.rgb);
	float pale = step(0.45, dot(alb, vec3(0.33)));
	if (v_who.a > 0.5) {
		vec2 m = min(v_at, vec2(1.0 - cut_ - v_at.x, 1.0 - v_at.y)) * v_size;
		float seam = min(m.y, m.x);
		float w = max(fwidth(seam), 0.002);
		vec3 gold = vec3(0.62, 0.36, 0.085);
		alb = mix(alb, gold, smoothstep(0.065 + w, 0.065 - w, seam));
		alb = mix(alb, alb * 0.55, smoothstep(w, -w, abs(seam - 0.072) - 0.006));
	}
	if (v_who.r > -0.5) {
		float side = min(v_size.x, v_size.y) * 0.84;
		vec2 c = (v_at - vec2(0.46, 0.5)) * v_size / side;
		c.x *= dot(wind_dir, vec2(0.866, 0.5)) > 0.0 ? 1.0 : -1.0;                // the horse always gallops with the wind
		if (abs(c.x) < 0.5 && abs(c.y) < 0.5) {
			vec2 uv = (vec2(v_who.r * 2.0, 6.0) + clamp(c + 0.5, 0.01, 0.99) * 2.0) * CELL;
			float ink = smoothstep(0.35, 0.65, texture(leaf_tex, uv).a);
			vec3 dye = pale > 0.5 ? vec3(0.055, 0.190, 0.420) : vec3(0.92, 0.89, 0.80);
			alb = mix(alb, dye, ink);
		}
	}
	float weave = texture(noise_tex, v_at * v_size * 0.9 + v_who.g).r;
	alb *= 0.86 + 0.26 * weave;
	vec4 lit = v_light;
	lit.r = max(lit.r, 0.60);
	float behind = smoothstep(0.0, 0.7, dot(n, sun_dir));
	vec3 glow = alb * 0.9 * sun_light * behind * through * 0.55;
	vec3 e = alb * around(lit, n) + glow;
	vec4 air = airy(v_pos, eye);
	ALBEDO = alb * (1.0 - air.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(e, air.rgb, air.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += sunlit(ALBEDO * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * sun_light);
	}
}
