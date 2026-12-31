shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
// 雲海: the sea of clouds below the rims. A graded net of about nine thousand triangles whose corners rise and fall with cloud_tex, so the billows have
// real outlines; the finer folds come from its slopes. No depth texture, no picture of the screen: what dips into the clouds melts by itself (airy()).
#include "air.gdshaderinc"
varying vec3 v_pos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 b = billows(textureLod(cloud_tex, drift_a(w.xz), 1.0), textureLod(cloud_tex, drift_b(w.xz), 2.0));
	w.y = cloud_top + (b.x - 0.5) * CLOUD_HIGH;
	v_pos = w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to = v_pos - eye;
	float far_ = length(to);
	vec3 dir = to / far_;
	vec4 w = billows(texture(cloud_tex, drift_a(v_pos.xz)), texture(cloud_tex, drift_b(v_pos.xz)));
	vec4 fine = texture(cloud_tex, v_pos.xz * vec2(0.127, 0.157) + vec2(-TIME * 0.0021, TIME * 0.0012));
	w.yz += (fine.gb - 0.5) * 0.75 * smoothstep(220.0, 40.0, far_);
	w.x = clamp(w.x + (fine.r - 0.5) * 0.30, 0.0, 1.0);
	vec3 col = cloud_color(w, dir);
	float d = max(far_ - haze_from, 0.0) / (haze_len * 2.2);
	float k = 1.0 - exp(-d * sqrt(d + 0.02));
	float s = max(dot(dir, -sun_dir), 0.0);
	ALBEDO = mix(col, haze_color + haze_sun * (0.35 * s + 0.65 * pow(s, 6.0)), k * 0.85);
	// where the sheet tears one looks into blue vapour, never into nothing
	float a = clamp(w.w * (1.25 + 0.5 * fine.r) - 0.15, 0.0, 1.0);
	ALBEDO = mix(haze_color * 0.62 + cloud_dim * 0.10, ALBEDO, a * a * (3.0 - 2.0 * a));
	ALPHA = mix(0.80, 1.0, a);
}
