// Baked light at chest height, four samples per metre of the board.
uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, sun bounce, fire, molten iron
uniform sampler2D probe_side : filter_linear, repeat_disable;    // fire left, fire right, iron left, iron right
uniform vec4 floor_rect = vec4(-1.0, 0.0, 22.0, 27.0);

vec4 probe_sides(vec2 xz) {
	vec4 b = texture(probe_side, (xz - floor_rect.xy) / floor_rect.zw);
	return b * b * light_scale.zzww;
}

vec4 probe(vec2 xz, float right_) {
	vec4 a = texture(probe_all, (xz - floor_rect.xy) / floor_rect.zw);
	a = a * a * light_scale;
	vec4 b = probe_sides(xz);
	return vec4(a.xy, mix(b.x, b.y, right_), mix(b.z, b.w, right_));
}
