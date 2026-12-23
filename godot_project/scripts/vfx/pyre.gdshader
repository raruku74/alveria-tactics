shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

uniform float age;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
varying float h;
varying float rise;
varying float shard;

// Each real 3D tongue curls around a separate axis. Thin the crown first and let the
// last tongues lift off the paving, instead of uniformly fading a static flame.
void vertex() {
	h = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	shard = INSTANCE_CUSTOM.r;
	float birth = INSTANCE_CUSTOM.g * 0.082 - 0.045;
	float t = max(0.0, age - birth);
	float phase = t * 9.0 + shard * TAU;
	float grow = 1.0 - pow(1.0 - min(t / 0.18, 1.0), 3.0);
	float end = smoothstep(0.21 + shard * 0.14, 0.80 + shard * 0.13, age);
	rise = grow * (1.0 - end);
	float twist = h * (1.2 + shard);
	float bulge = pow(1.0 - h, 0.84) * (0.97 + 0.25 * sin(h * 9.0 + shard * TAU));
	VERTEX.xz = VERTEX.xz * INSTANCE_CUSTOM.a * bulge + vec2(cos(twist), sin(twist)) * INSTANCE_CUSTOM.b * (0.64 + 1.1 * h);
	VERTEX.xz *= mix(1.0, 0.60, end);
	VERTEX.x += h * grow * (0.20 * sin(phase - h * 6.5) + 0.18 * h);
	VERTEX.z += h * 0.135 * sin(phase * 1.34 - h * 7.0);
	VERTEX.y = 0.012 + h * grow * (1.0 + 0.06 * sin(phase) - 0.34 * end) + end * 0.38;
}

void fragment() {
	vec2 p = vec2(UV.x * 0.84 + 2.0 * shard, h * 0.46 - age * 1.44);
	float n = texture(noise_tex, p).r * 0.65 + texture(noise_tex, p * vec2(2.24, 1.40)).r * 0.35;
	float curl = cos(UV.x * 18.85 + h * 8.0 - age * 11.0);
	float heat = 1.04 - 0.90 * h + (n - 0.54) * 1.66 + 0.11 * curl - 0.13 * shard;
	heat -= 0.90 * (1.0 - rise) + 0.28 * (1.0 - abs(NORMAL.z));
	if (heat < 0.06 || rise < 0.03) { discard; }
	vec3 col = mix(vec3(0.72, 0.025, 0.072), vec3(1.0, 0.105, 0.014), step(0.18, heat));
	col = mix(col, vec3(1.0, 0.36, 0.008), step(0.37, heat));
	col = mix(col, vec3(1.0, 0.70, 0.048), step(0.55, heat));
	col = mix(col, vec3(1.0, 0.90, 0.39), step(0.76, heat));
	ALBEDO = mix(col, vec3(1.0, 1.0, 0.91), step(0.91, heat));
	ALPHA = heat < 0.20 ? 0.63 : 0.95;
}
