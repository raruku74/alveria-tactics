shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float age;
uniform float power;
uniform bool fork;

void fragment() {
	float along = UV.x;
	float reveal = smoothstep(-0.085, 0.0, age);
	float start = fork ? COLOR.r : 0.0;
	if (mix(start, 1.0, along) > reveal) { discard; }
	float tip = (fork ? 0.79 : 1.0) - 0.27 * smoothstep(0.05, 0.22, age);
	float wobble = sin(along * 58.0 + floor(age * 42.0) * 3.8) * 0.085;
	float d = abs(UV.y * 2.0 - 1.0 + wobble) / max(0.10, tip * (age < 0.0 ? 0.38 : 1.0));
	if (d > 1.0) { discard; }
	vec3 c = vec3(0.42, 0.07, 0.93);
	c = mix(c, vec3(0.19, 0.24, 1.0), step(d, 0.84));
	c = mix(c, vec3(0.24, 0.77, 1.0), step(d, 0.58));
	c = mix(c, vec3(0.93, 0.99, 1.0), step(d, 0.36 + 0.07 * COLOR.g));
	ALBEDO = c;
	ALPHA = power * (d > 0.84 ? 0.83 : 1.0);
}
