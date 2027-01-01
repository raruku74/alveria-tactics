// Crowns of trees in front of a figure open softly round it, bough by bough; and whatever comes too close
// to the camera fades out. peek: xyz = chest of the figure, w = radius (0 = nobody).
uniform vec4 peek[6];
uniform int peek_n = 0;                      // so many of them are in use: with none the loop costs nothing
uniform float close_by = 4.0;                // metres from the camera within which nothing may stand in the picture

bool thinned(vec3 p, vec3 eye, vec3 to_eye, float dither) {
	dither = clamp(smoothstep(0.30, 0.70, texture(noise_tex, vec2(p.x + p.y * 0.7, p.z - p.y * 0.6) * 0.95).r) * 0.75 + dither * 0.25, 0.0, 0.98);      // twig by twig, not dot by dot
	if (distance(p, eye) < close_by * (0.82 + 0.36 * dither)) {
		return true;
	}
	for (int i = 0; i < min(peek_n, 6); i++) {
		if (peek[i].w > 0.0) {
			vec3 d = p - peek[i].xyz;
			float along = dot(d, to_eye);
			if (along > 0.35 && p.y > peek[i].y - 0.30 && 1.0 - smoothstep(peek[i].w * 0.52, peek[i].w * 1.24, length(d - to_eye * along)) > 0.12 + dither * 0.84) {
				return true;
			}
		}
	}
	return false;
}
