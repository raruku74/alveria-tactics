shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// The pressure front of a heavy blow, laid over the finished picture as light and shade. The shared version bends the
// screen through a screen texture; this one reads nothing back, so Adreno never has to copy the frame (SPEC 1).
uniform vec2 origin;
uniform float age;

void fragment() {
	vec2 ratio = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length((SCREEN_UV - origin) * ratio);
	float f = clamp(age / 0.32, 0.0, 1.0);
	float wide = 0.026 + 0.030 * f;
	float band = (r - (0.065 + 0.54 * (1.0 - pow(1.0 - f, 2.0)))) / wide;
	float crest = exp(-band * band * 2.2) * (1.0 - f);
	float trough = exp(-(band + 1.5) * (band + 1.5) * 1.4) * (1.0 - f);
	COLOR = vec4(vec3(1.0, 0.95, 0.86) * crest * 0.26, trough * 0.20);
}
