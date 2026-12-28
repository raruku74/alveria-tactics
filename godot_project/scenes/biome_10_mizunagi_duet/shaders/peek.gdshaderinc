// Masonry in front of a figure thins out in a circle round it. xyz = chest of the figure, w = radius (0 = nobody).
uniform vec4 peek[4];

bool thinned(vec3 p, vec3 to_eye, float dither) {
	for (int i = 0; i < 4; i++) {
		if (peek[i].w > 0.0) {
			vec3 d = p - peek[i].xyz;
			float along = dot(d, to_eye);
			if (along > 0.50 && p.y > peek[i].y - 0.40 && 1.0 - smoothstep(peek[i].w * 0.55, peek[i].w, length(d - to_eye * along)) > dither + 0.08) {
				return true;
			}
		}
	}
	return false;
}
