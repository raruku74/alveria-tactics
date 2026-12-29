// 断面カット: a window in the wall, only round a figure that really stands behind it and never larger than the figure. The rest of the
// building stays as it is, and its shadow stays whole, because separate plain bodies throw it. world/cuts.gd fills in the figures. From biome_09_nervika_hd2d_duet.
uniform vec4 window[10];                     // chest of the hidden figure in the world, how far its window is open 0..1
uniform float close_by = 0.0;                // whatever comes this close to the camera (metres) fades out
uniform vec3 cut_edge = vec3(0.95, 0.80, 0.52);

// Below 0: gone. 0..1: on the rim of a window (1 = the inner line). 2: whole.
float windowed(vec3 p, vec3 eye, float dither) {
	if (distance(p, eye) < close_by * (0.90 + 0.20 * dither)) {
		return -1.0;
	}
	float out_ = 2.0;
	for (int i = 0; i < 10; i++) {
		if (window[i].w <= 0.001) {
			break;                               // the open ones come first
		}
		{
			vec3 to = eye - window[i].xyz;
			float len = length(to);
			vec3 dir = to / len;
			vec3 d = p - window[i].xyz;
			float along = dot(d, dir);
			if (along > 0.22) {
				vec3 q = (d - dir * along) / max(1.0 - along / len, 0.05);
				vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
				vec2 m = vec2(dot(q, side), dot(q, cross(dir, side)));
				vec2 e = abs(m) / vec2(0.66, 0.82);
				float r = pow(e.x * e.x * e.x + e.y * e.y * e.y, 0.3333) + (texture(noise_tex, m * 0.55 + window[i].xz * 0.1).r - 0.5) * 0.10;
				float k = r - window[i].w;
				if (k < 0.0) {
					return -1.0;
				}
				float w = max(fwidth(r) * 1.4, 0.030);
				if (k < w * 2.0) {
					out_ = min(out_, k / (w * 2.0));
				}
			}
		}
	}
	return out_;
}
