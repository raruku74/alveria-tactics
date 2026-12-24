shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// A boiling sun on the pixel grid: a sphere computed in the quad, banded like a painted sprite.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float size = 1.0;
uniform float cells = 80.0;

void fragment() {
	vec2 p = ((floor(UV * cells) + 0.5) / cells * 2.0 - 1.0) * 1.35 / max(size, 0.02);
	float r = length(p);
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec2 s = vec2(atan(p.x, z + 0.35) * 0.42, p.y * 0.34);
	float n = texture(noise_tex, s + vec2(TIME * 0.55, TIME * -0.16)).r;
	n = texture(noise_tex, s * 1.7 + vec2(n * 0.35 - TIME * 0.35, n * 0.3)).r * 0.6 + n * 0.4;
	float heat = z * 0.55 + n * 1.05 - 0.28;
	heat = floor(clamp(heat, 0.0, 1.0) * 6.0 + 0.5) / 6.0;
	vec3 c = mix(vec3(0.62, 0.07, 0.03), vec3(1.0, 0.36, 0.06), smoothstep(0.1, 0.45, heat));
	c = mix(c, vec3(1.0, 0.78, 0.26), smoothstep(0.42, 0.72, heat));
	c = mix(c, vec3(1.0, 0.98, 0.82), smoothstep(0.72, 0.96, heat));
	float edge = 1.0 + (n - 0.5) * 0.30;
	float body = step(r, edge);
	float halo = max(0.0, 1.0 - (r - edge) / 0.36) * (1.0 - body);
	halo = floor(halo * halo * 4.0 + 0.4) / 4.0;
	if (body + halo <= 0.0) {
		discard;
	}
	ALBEDO = c * body * 1.25 + vec3(1.0, 0.34, 0.08) * halo * 0.55;
	ALPHA = body;
}
