shader_type sky;
// A clear autumn evening. Drawn in Godot's own background pass, so it can never cover anything on a phone.
uniform vec3 sky_top = vec3(0.16, 0.26, 0.46);
uniform vec3 sky_edge = vec3(0.92, 0.56, 0.30);
uniform vec3 haze_color = vec3(0.55, 0.36, 0.26);
uniform vec3 haze_glow = vec3(0.42, 0.20, 0.07);
uniform vec3 dusk = vec3(1.0);
uniform vec3 sun_dir = vec3(0.79, -0.50, -0.38);
uniform sampler2D soft_tex : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = max(d.y, 0.0);
	vec3 s = mix(sky_edge, sky_top, smoothstep(0.02, 0.62, y));
	vec2 p = d.xz / (y + 0.20);
	float a = textureLod(soft_tex, p * vec2(0.040, 0.085) + vec2(TIME * 0.0008, 0.0), 0.0).r;
	float b = textureLod(soft_tex, p * vec2(0.13, 0.24) + vec2(TIME * 0.0013, 0.1) + a * 0.10, 0.0).r;
	float c = smoothstep(0.50, 0.70, a * 0.62 + b * 0.38);
	s = mix(s, mix(vec3(0.95, 0.58, 0.40), vec3(0.62, 0.50, 0.56), y * 1.6), c * 0.62);
	vec2 way = normalize(d.xz + vec2(1e-5, 0.0));
	s = mix(haze_color + haze_glow * pow(max(dot(way, -normalize(sun_dir.xz)), 0.0), 2.0), s, smoothstep(0.0, 0.16, y));
	COLOR = s * dusk;
}
