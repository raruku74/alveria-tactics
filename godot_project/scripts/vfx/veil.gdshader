shader_type canvas_item;
render_mode unshaded;

uniform float darkness;
uniform vec2 caster;
uniform vec2 target;

void fragment() {
	vec2 ratio = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float a = length((UV - caster) * ratio);
	float b = length((UV - target) * ratio * vec2(1.0, 0.67));
	float edge = smoothstep(0.055, 0.60, min(a * 1.4, b));
	float shaft = 1.0 - smoothstep(0.04, 0.42, abs(UV.x - target.x));
	COLOR = vec4(0.016, 0.012, 0.074, darkness * edge * (1.0 - 0.70 * shaft));
}
