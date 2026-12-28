shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Small moving water: fountain, channel, chute. UV.x = 64 * kind + 2 + metres across, UV.y = metres along the flow.
// 0 a still round face with rings, 1 falling water, 2 foam, 3 water that runs in a channel.
#include "air.gdshaderinc"
uniform vec3 seam_light = vec3(0.9);
varying vec3 v_pos;
varying vec4 v_light;
varying flat int v_kind;

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	UV.x -= float(v_kind) * 64.0 + 2.0;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_light = CUSTOM0;
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	vec4 lit = open_light(v_light);
	vec3 white = seam_light * (0.35 + 0.65 * clamp(lit.r * 1.2, 0.0, 1.0)) + fire(lit.b) * 0.5;
	vec3 body = water_body * 1.3 + fire(lit.b) * 0.05;
	vec3 c;
	float a;
	if (v_kind == 0) {
		vec2 q = UV - 2.0;                                                         // from the middle, metres
		float r = length(q);
		float wave = sin(r * 46.0 - TIME * 7.0) * exp(-r * 2.0);
		vec2 s = q / max(r, 0.02) * wave * 0.16 + swell(v_pos.xz * 1.7) * 0.16;
		vec3 n = normalize(vec3(s.x, 1.0, s.y));
		float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.0);
		vec3 h = normalize(to_eye - sun_dir);
		float spec = pow(max(dot(n, h), 0.0), 160.0);
		float net = threads(v_pos.xz * 1.8);
		c = body + sky_in(reflect(-to_eye, n)) * (0.16 + 0.8 * graze) * lit.r + white * (spec * 2.0 + net * 0.10 + smoothstep(0.75, 1.0, wave) * 0.3);
		a = clamp(0.36 + graze * 0.6 + spec, 0.0, 1.0);
	} else if (v_kind == 1) {
		float n = texture(noise_tex, vec2(UV.x * 2.2 + v_pos.x * 0.7, UV.y * 0.34 - TIME * 0.62)).r * 0.55 + texture(noise_tex, vec2(UV.x * 5.3 + v_pos.z, UV.y * 0.8 - TIME * 1.15)).r * 0.45;
		float f = smoothstep(0.36, 0.66, n);
		c = mix(body * 1.6 + sky_low * 0.25 * lit.r, white, f);
		a = mix(0.30, 0.90, f);
	} else if (v_kind == 2) {
		vec2 q = UV - 2.0;
		float r = length(q);
		float n = texture(noise_tex, q * 1.9 + vec2(TIME * 0.09, -TIME * 0.07)).g + texture(noise_tex, q * 3.1 - vec2(TIME * 0.05, TIME * 0.11)).g * 0.7;
		c = white;
		a = clamp(n * 1.2 - r * 1.6 + 0.15, 0.0, 0.85);
	} else {
		vec2 s = texture(noise_tex, vec2(UV.x * 1.3, UV.y * 0.45 - TIME * 0.24)).ba - 0.5;
		vec3 n = normalize(vec3(s.x * 0.5, 1.0, s.y * 0.5));
		float streak = smoothstep(0.55, 0.74, texture(noise_tex, vec2(UV.x * 2.6, UV.y * 0.22 - TIME * 0.33)).r);
		c = body * 0.8 + sky_in(reflect(-to_eye, n)) * 0.35 * lit.r + white * streak * 0.55;
		a = 0.42 + 0.45 * streak;
	}
	float k = veil(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = mix(c, haze_color, k);
	ALPHA = a;
}
