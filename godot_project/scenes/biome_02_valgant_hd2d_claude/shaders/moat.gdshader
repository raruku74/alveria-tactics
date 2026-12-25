shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The moat. It mirrors what is already on the screen: the walls behind the water are known planes, the mirrored ray is met
// with them and the picture is read there. river = 1: the stream at the bottom of the gorge, only sky and rapids.
#include "air.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 water_deep = vec3(0.03, 0.06, 0.07);
uniform vec3 water_sky = vec3(0.35, 0.4, 0.47);
uniform vec3 sun_dir = vec3(0.7, -0.6, -0.3);
uniform vec3 sun_color = vec3(1.0);
uniform float bridge = 1.0;
uniform vec3 lip = vec3(12.05, 19.3, 0.0);
uniform float spill = 0.0;
uniform float river = 0.0;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	vec2 run = vec2(-TIME * mix(0.012, 0.06, river), TIME * mix(0.004, 0.03, river));
	return soft(p * vec2(0.09, 0.14) + run) * 0.55 + soft(p * vec2(0.27, 0.35) + run * 1.7 + 0.3) * 0.30 + soft(p * vec2(0.80, 0.95) - run * 2.0) * 0.15;
}

void wall(inout float t, inout float top, vec3 r, float z, float x0, float x1, float h) {
	float k = (z - v_pos.z) / r.z;
	float x = v_pos.x + r.x * k;
	if (k > 0.0 && k < t && x > x0 && x < x1 && v_pos.y + r.y * k < h) {
		t = k;
		top = h;
	}
}

void fragment() {
	vec2 p = v_pos.xz;
	float h = swell(p);
	float e = 0.05;
	vec2 s = vec2(swell(p + vec2(e, 0.0)) - h, swell(p + vec2(0.0, e)) - h) / e;
	vec3 n = normalize(vec3(-s.x * 0.16, 1.0, -s.y * 0.16));
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(d, n);
	r.y = abs(r.y);
	vec3 mir = water_sky * (0.55 + 0.55 * soft(r.xz * 0.35 + TIME * 0.002)) + haze_glow * 0.3;
	float t = 1e5, top = 0.0;
	if (r.z < -0.01 && river < 0.5) {
		wall(t, top, r, 18.46, 5.45, 7.62, 12.5);
		wall(t, top, r, 18.46, 12.46, 14.63, 12.5);
		wall(t, top, r, 18.22, 7.62, 12.46, 9.0);
		wall(t, top, r, 18.05, -0.5, 20.0, 1.7);
		wall(t, top, r, 17.6, 24.0, 47.0, 5.3);
		wall(t, top, r, 19.3, 20.2, 24.0, 11.0);
	}
	if (t < 1e4) {
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_pos + r * t, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 m = min(uv, 1.0 - uv);
		vec3 stone = sky_light * 0.045 + fire_light * 0.03;
		mir = low > 0.5 ? stone : mix(stone, texture(screen_tex, clamp(uv, 0.002, 0.998)).rgb, smoothstep(0.0, 0.06, min(m.x, m.y)));
	}
	// the underside of the bridges
	float tb = (-0.12 - v_pos.y) / max(r.y, 0.01);
	vec2 q = p + r.xz * tb;
	float under = max(bridge * smoothstep(1.35, 1.10, abs(q.x - 10.0)), smoothstep(0.62, 0.45, abs(q.x - 2.5))) * step(18.0, q.y) * step(q.y, 21.0) * (1.0 - river);
	mir = mix(mir, water_deep * 0.8, under * 0.85);
	float fres = clamp(0.20 + 0.80 * pow(1.0 - max(dot(-d, n), 0.0), 3.0), 0.0, 1.0);
	// how much water lies over the stones
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 u = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z * 2.0 - 1.0, 1.0);
	float thick = max(length(u.xyz / u.w) - length(VERTEX), 0.0);
	vec3 bed = texture(screen_tex, SCREEN_UV + n.xz * 0.012 * clamp(thick, 0.0, 1.0)).rgb;
	vec3 body = mix(bed * (water_deep * 6.0 + 0.10), water_deep, 1.0 - exp(-thick * 1.7));
	vec3 c = mix(body, mir, fres * 0.92 + 0.06);
	float foam_n = soft(p * 0.9 + vec2(-TIME * 0.02, 0.0)) * 0.6 + soft(p * 2.3) * 0.4;
	float foam = smoothstep(0.30, 0.02, thick + (0.5 - foam_n) * 0.30) * smoothstep(0.46, 0.66, foam_n);
	foam = max(foam, river * smoothstep(0.50, 0.70, swell(p * 1.7)) * 1.6);
	c = mix(c, water_sky * 0.75 + 0.02, foam * 0.32);
	vec3 half_ = normalize(-sun_dir - d);
	c += sun_color * pow(max(dot(normalize(vec3(-s.x * 0.5, 1.0, -s.y * 0.5)), half_), 0.0), 220.0) * 1.1 * (1.0 - under);
	// the light of the sky breaks on the ripples into short streaks that run and vanish
	float r1 = soft(p * vec2(0.62, 1.55) + vec2(-TIME * 0.021, TIME * 0.013)), r2 = soft(p * vec2(0.83, 2.05) + vec2(TIME * 0.017, -TIME * 0.019) + 0.37);
	float grain = clamp(length(fwidth(p)) * 26.0 - 0.35, 0.0, 1.0);                       // from afar the streaks melt into a sheen
	float streak = mix(smoothstep(0.27, 0.47, r1 * r2), 0.20, grain);
	float patch_ = smoothstep(0.38, 0.62, soft(p * vec2(0.045, 0.10) + vec2(-TIME * 0.004, 0.2)));
	c += (water_sky * 0.50 + sun_color * 0.20) * streak * (0.10 + 0.90 * patch_) * (1.0 - under * 0.85) * (1.0 - river);
	float dl = length((p - lip.xy) * vec2(1.0, 1.2));
	c += pour_light * (exp(-dl * 1.4) * 0.60 + exp(-dl * 0.5) * 0.14) * (0.45 + 1.1 * smoothstep(0.38, 0.62, h)) * (1.0 - river);
	float ring = smoothstep(0.55, 1.0, sin(dl * 15.0 - TIME * 7.0)) * smoothstep(1.7, 0.25, dl) * spill;
	c = mix(c, vec3(1.0, 0.55, 0.22), ring * 0.4);
	c = mix(c, vec3(1.6, 0.85, 0.30), smoothstep(0.24, 0.08, dl) * spill);
	ALBEDO = haze(c, v_pos);
	ALPHA = clamp(thick * 14.0, 0.0, 1.0);
}
