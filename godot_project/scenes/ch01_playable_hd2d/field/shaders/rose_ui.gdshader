shader_type canvas_item;

// The rose window as an emblem for titles and phase changes.

uniform float open = 1.0;
uniform float spin = 0.12;
uniform vec3 line_tone : source_color = vec3(1.0, 0.86, 0.55);
uniform float glass_power = 0.55;
uniform vec3 wash : source_color = vec3(1.0);
uniform float washed = 0.0;

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.666, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = TIME * spin * (r > 0.56 ? 1.0 : -1.5);
	mat2 m = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec3 t = texture(TEXTURE, m * p * 0.5 + 0.5).rgb;
	float w = step(fract(atan(p.y, p.x) / 6.2831853 + 0.75), open);
	vec3 g = mix(mix(vec3(0.22, 0.24, 0.34), hue(t.b * 2.0), 0.72), wash, washed);
	float line = t.r * w;
	float glass = t.g * glass_power * smoothstep(0.4, 1.0, open);
	float a_out = clamp(max(line, glass), 0.0, 1.0) * step(r, 1.0);
	COLOR = vec4(mix(g, line_tone, clamp(line * 1.4, 0.0, 1.0)), a_out) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
