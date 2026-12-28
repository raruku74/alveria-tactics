shader_type sky;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform bool dusk;

void sky() {
	vec3 d = EYEDIR;
	vec3 horizon = dusk ? vec3(1.0,0.68,0.42) : vec3(0.92,0.91,0.72);
	vec3 high = dusk ? vec3(0.30,0.22,0.48) : vec3(0.18,0.48,0.75);
	float band = texture(clouds, vec2(d.x*0.87,d.y*3.1)).x;
	float fine = texture(clouds, vec2(d.x*1.96,d.y*7.9)).x;
	float sun = length(d.xy - vec2(0.19,0.014));
	vec3 sky = mix(horizon,high,smoothstep(-0.06,0.28,d.y + 0.17*(band-0.5)));
	sky += (0.25*exp(-sun*10.0) + 0.55*(1.0-smoothstep(0.034,0.036,sun))) * vec3(1.0,0.91,0.66);
	COLOR = sky + 0.16*smoothstep(0.55,0.8,0.7*band+0.3*fine);
}
