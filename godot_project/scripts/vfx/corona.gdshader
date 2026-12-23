shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float age;
uniform float power;

void fragment() {
	if (UV.x > smoothstep(-0.085, 0.0, age)) { discard; }
	float d = abs(UV.y * 2.0 - 1.0);
	ALBEDO = mix(vec3(0.26, 0.05, 1.0), vec3(0.1, 0.57, 1.0), 1.0 - smoothstep(0.10, 0.48, d));
	ALPHA = exp(-4.8 * d) * power;
}
