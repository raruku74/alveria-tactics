shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Full-screen accents above the composite: flash, dark edges closing in on the duel, and speed rays at the blow.

uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec2 centre = vec2(0.5);
uniform float close_in = 0.0;
uniform vec3 edge_tone : source_color = vec3(0.02, 0.03, 0.08);
uniform float rays = 0.0;
uniform vec3 ray_tone : source_color = vec3(1.0, 0.95, 0.85);
uniform float seed = 0.0;
uniform float aspect = 1.7778;
uniform float cells = 270.0;

float h1(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 47453.55);
}

void fragment() {
	vec2 uv = (floor(UV * vec2(cells * aspect, cells)) + 0.5) / vec2(cells * aspect, cells);
	vec2 p = (uv - centre) * vec2(aspect, 1.0);
	float r = length(p);
	float dark = close_in * smoothstep(0.26, 0.95, r) * 0.80;
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float k = 0.0;
	if (rays > 0.0) {
		float id = floor(ang * 150.0);
		float f = abs(fract(ang * 150.0) - 0.5) * 2.0;
		float start = mix(0.46, 0.92, h1(id));
		k = step(f, (r - start) * 1.1) * step(0.66, h1(id + 40.0)) * rays * rays;
	}
	vec3 c = edge_tone * dark + ray_tone * k * 0.55 + flash.rgb * flash.a;
	COLOR = vec4(c, clamp(dark + k * 0.30 + flash.a * 0.75, 0.0, 1.0));
}
