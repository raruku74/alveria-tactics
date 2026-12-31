// Baked light of the solid world. CUSTOM0 = square root of (sky, sun bounce, fires, -) / light_scale.
uniform vec4 light_scale = vec4(1.25, 0.6, 6.0, 8.0);
uniform vec3 sky_light = vec3(0.80, 0.84, 1.16);
uniform vec3 bounce_light = vec3(7.0, 3.9, 2.0);
uniform vec3 fire_light = vec3(1.0, 0.40, 0.12);

vec3 firelight(float k) {
	vec3 warm = k * fire_light;
	return warm / (1.0 + 0.16 * max(warm.r, warm.g));
}
