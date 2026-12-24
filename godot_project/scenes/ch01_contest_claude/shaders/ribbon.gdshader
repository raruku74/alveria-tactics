shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Blades of wind and bolts. UV.x runs along the ribbon, UV.y across; `head` and `tail` cut the visible part.

uniform vec3 color = vec3(0.6, 1.0, 0.8);
uniform float head = 1.0;
uniform float tail = 0.0;
uniform float energy = 1.4;

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float u = (UV.x - tail) / max(head - tail, 0.001);
	if (u < 0.0 || u > 1.0) {
		discard;
	}
	float body = smoothstep(0.0, 0.5, u) * (1.0 - y * y);
	body = floor(body * 5.0 + 0.5) / 5.0;
	if (body <= 0.0) {
		discard;
	}
	ALBEDO = mix(color, vec3(1.0), smoothstep(0.45, 1.0, body)) * body * energy;
	ALPHA = body * 0.45;
}
