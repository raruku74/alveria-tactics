shader_type sky;
// Heavy cloud over the empire; rendered natively in Godot's background sky pass so it can never occlude foreground geometry on mobile GPUs.
uniform vec3 sky_top = vec3(0.2);
uniform vec3 sky_edge = vec3(0.4);
uniform vec3 haze_color = vec3(0.3);
uniform vec3 haze_glow = vec3(0.1);
uniform sampler2D soft_tex : filter_linear_mipmap, repeat_enable;

float soft_cloud(vec2 p) {
	return textureLod(soft_tex, p, 0.0).r;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = max(d.y, 0.0);
	vec2 p = d.xz / (y + 0.16);
	float a = soft_cloud(p * 0.060 + vec2(TIME * 0.0012, 0.0));
	float b = soft_cloud(p * 0.17 + vec2(TIME * 0.0020, 0.1) + a * 0.12);
	float c = a * 0.6 + b * 0.4;
	vec3 s = mix(sky_edge, sky_top, smoothstep(0.0, 0.55, y));
	s *= mix(0.62, 1.45, smoothstep(0.30, 0.70, c));
	vec2 xz = d.xz;
	float xz_len = max(length(xz), 0.0001);
	vec2 dir_xz = xz / xz_len;
	s = mix(haze_color + haze_glow * smoothstep(0.2, 1.0, dot(dir_xz, vec2(0.85, -0.52))) * 0.8, s, smoothstep(0.0, 0.22, y));
	COLOR = s;
}
