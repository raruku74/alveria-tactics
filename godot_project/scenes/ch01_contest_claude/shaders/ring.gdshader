shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// A wave of light running outwards over the ground (kind 0) or a thin ring facing the camera (kind 1).

uniform vec3 color = vec3(1.0, 0.8, 0.4);
uniform float progress = 0.0;
uniform float cells = 60.0;
uniform float width = 0.16;
uniform float energy = 1.5;
uniform float bias = 0.35;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - bias / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 g = floor(UV * cells);
	vec2 p = (g + 0.5) / cells * 2.0 - 1.0;
	float r = length(p);
	float e = 1.0 - pow(1.0 - progress, 2.6);
	float w = width * (1.0 - progress) + 0.012;
	float edge = e * 0.94;
	float k = step(r, edge) * smoothstep(edge - w, edge, r);
	float fade = pow(1.0 - progress, 1.6);
	float torn = step(0.30 * progress, fract(sin(floor(atan(p.y, p.x) * 9.0) * 12.9) * 4375.5));   // breaks up as it runs out
	float a = floor(k * k * fade * torn * 5.0 + 0.5) / 5.0;
	if (a <= 0.0) {
		discard;
	}
	ALBEDO = mix(color, vec3(1.0), k * k * 0.55) * a * energy;
	ALPHA = a * 0.25;
}
