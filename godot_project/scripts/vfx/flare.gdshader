shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Soft diffraction at the core, hard four-point facets at high power.
uniform vec4 hue : source_color;
uniform float power;
uniform float rays;
uniform float spin;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * p;
	float r = length(p);
	float halo = exp(-r * r * 5.6) * 0.44 + exp(-r * 6.0) * 0.42;
	float spike = max(0.0, 1.0 - abs(p.y) * 62.0 - abs(p.x));
	spike += max(0.0, 1.0 - abs(p.x) * 80.0 - abs(p.y) * 1.8);
	float cross_flare = max(0.0, 1.0 - abs(p.x * p.y) * 135.0 - r * 1.4);
	float glint = (spike + cross_flare) * rays;
	ALBEDO = mix(hue.rgb, vec3(1.0), clamp(glint * 0.73, 0.0, 1.0));
	ALPHA = clamp(power * (halo + glint), 0.0, 1.0);
}
