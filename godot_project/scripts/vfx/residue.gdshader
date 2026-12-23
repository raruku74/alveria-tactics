shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float age;
uniform bool fire;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = clamp(age, 0.0, 1.0);
	float noise = texture(noise_tex, p * 0.58).r;
	float fade = smoothstep(0.08, 0.28, t) * (1.0 - smoothstep(0.53, 1.0, t));
	float track = 0.54 + 0.065 * sin(11.0 * a + noise * 4.3) + (noise - 0.53) * 0.47;
	float scar = 1.0 - smoothstep(0.04, 0.27, abs(r - track));
	float cooling = smoothstep(0.24, 0.45, noise) * (1.0 - smoothstep(0.69, 0.88, r));
	float wave = sin(a * 6.0 - t * 17.0 + noise * 7.0) * 0.5 + 0.5;
	float lights = (1.0 - smoothstep(0.008, 0.037, abs(r - track))) * smoothstep(0.50, 0.85, wave);
	float facets = pow(max(0.0, cos(a * 13.0 + noise * 8.0)), 8.0) * scar;
	vec3 color = fire ? vec3(0.97, 0.17, 0.01) : vec3(0.27, 0.18, 0.99);
	float filaments = max(lights, facets * 0.80);
	vec3 spark = mix(color, fire ? vec3(1.0, 0.83, 0.21) : vec3(0.57, 0.94, 1.0), lights * lights);
	ALBEDO = mix(vec3(0.04, 0.01, 0.084) + 0.15 * color, spark, filaments);
	ALPHA = fade * cooling * max(scar * 0.57, filaments);
}
