shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Still water in a basin or a salt pan. COLOR = radius / 4, number of the pool, kind (0 fountain, 0.25 .. brine, greener or rosier), 1 at the rim.
#include "air.gdshaderinc"
varying vec3 v_pos;
varying vec4 v_light;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_light = CUSTOM0;
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	vec4 lit = open_light(v_light);
	int kind = int(COLOR.b * 4.0 + 0.5);
	lit.r = max(lit.r, kind == 0 ? 0.55 : 0.42);
	vec4 w = texture(noise_tex, v_pos.xz * (kind == 0 ? 0.55 : 0.23) + vec2(TIME * 0.021, TIME * 0.029));
	float ring = kind == 0 ? sin(length(UV) * 26.0 - TIME * 5.0) * 0.10 * smoothstep(0.15, 0.5, length(UV)) : 0.0;
	vec3 n = normalize(vec3((w.b - 0.5) * (kind == 0 ? 0.9 : 0.35) + ring * UV.x, 1.0, (w.a - 0.5) * (kind == 0 ? 0.9 : 0.35) + ring * UV.y));
	if (kind == 1) {                                                             // a brook: the water runs towards the fall in long threads
		w = texture(noise_tex, vec2(v_pos.x * 0.62, v_pos.z * 0.11 - TIME * 0.055));
		n = normalize(vec3((w.b - 0.5) * 0.5, 1.0, (w.a - 0.5) * 0.3));
	}
	vec3 r = reflect(-to_eye, n);
	float graze = pow(1.0 - clamp(dot(to_eye, n), 0.0, 1.0), 3.0);
	vec3 body = kind == 1 ? vec3(0.050, 0.180, 0.145) : (kind == 2 ? vec3(0.200, 0.420, 0.320) : (kind == 3 ? vec3(0.640, 0.300, 0.265) : vec3(0.070, 0.300, 0.290)));
	vec3 light_ = around(lit, vec3(0.0, 1.0, 0.0)) + sun_light * 0.42 * smoothstep(0.3, 0.8, lit.r);
	float f = kind == 1 ? 0.07 + 0.34 * graze : 0.16 + 0.60 * graze;
	vec3 col = mix(body * light_, sky_in(vec3(r.x, abs(r.y), r.z)) * clamp(lit.r * 1.2, 0.25, 1.0) + fire(lit.b) * 0.5, f);
	float foam = kind == 1 ? smoothstep(0.52, 0.72, w.r) * 0.40 + smoothstep(0.72, 1.0, COLOR.a) * 0.25 : kind == 0 ? smoothstep(0.62, 0.80, length(UV) + (w.g - 0.3) * 0.5) * 0.35 * w.g * 1.6 : 0.0;
	col = mix(col, light_ * 0.9, clamp(foam, 0.0, 0.6));
	vec4 air = airy(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = mix(col, air.rgb, air.a);
	ALPHA = kind == 0 ? 0.86 : 0.97;
}
