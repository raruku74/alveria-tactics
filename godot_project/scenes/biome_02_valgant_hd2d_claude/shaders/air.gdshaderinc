// Light and air shared by everything on the stage. All values are linear; the hour sets them (stage/look.gd).
uniform vec4 light_scale = vec4(1.25, 0.6, 6.0, 8.0);
uniform vec3 sky_light = vec3(0.8, 0.9, 1.0);
uniform vec3 bounce_light = vec3(1.0);
uniform vec3 fire_light = vec3(1.0, 0.45, 0.15);
uniform vec3 pour_light = vec3(0.0);
uniform vec3 haze_color = vec3(0.3);
uniform vec3 haze_glow = vec3(0.1);          // the air above the foundries, north-east
uniform float haze_amount = 1.0;
uniform vec3 mist_color = vec3(0.3);
uniform float hour = 0.0;
uniform float low = 0.0;
uniform sampler2D soft_tex : filter_linear_mipmap, repeat_enable;     // cloud noise

float soft(vec2 p) { return textureLod(soft_tex, p, 0.0).r; }

// Aerial perspective is measured from the edge of the battlefield, not from the camera: the board stays clear at every zoom.
vec2 air(vec3 p) {
	vec2 o = max(max(vec2(-1.0, -2.0) - p.xz, p.xz - vec2(21.0, 27.0)), vec2(0.0));
	float far = 0.0;
	if (o.x + o.y > 0.0) {
		far = 1.0 - exp(-pow(length(o * vec2(1.0, 1.15)) / 62.0, 1.25) * haze_amount);
	}
	float deep = 0.0;
	if (p.y < -2.5) {
		deep = smoothstep(-2.5, -13.0, p.y);
		deep = clamp(deep * (0.52 + 0.78 * soft(p.xz * 0.021 + vec2(TIME * 0.0022, p.y * 0.012))), 0.0, 0.96);
	}
	return vec2(far, deep);
}

vec3 through(vec3 c, vec3 p, vec2 a) {
	if (a.x > 0.0) {
		float glow = exp(-length(p.xz - vec2(33.0, 6.0)) / 34.0 - max(p.y, 0.0) / 26.0);
		c = mix(c, haze_color + haze_glow * glow, a.x);
	}
	if (a.y > 0.0) {
		float veil = soft(p.xz * 0.030 + vec2(TIME * 0.0030, -TIME * 0.0016)) * 0.65 + soft(p.xz * 0.085 - vec2(TIME * 0.0040, 0.0)) * 0.35;
		c = mix(c, mist_color * (0.60 + 1.1 * veil), a.y);
	}
	return c;
}

vec3 haze(vec3 c, vec3 p) {
	return through(c, p, air(p));
}

float drift(vec3 p) {        // slow shade of clouds and smoke
	return mix(1.0, smoothstep(0.30, 0.62, soft(p.xz * 0.011 + vec2(TIME * 0.0030, TIME * 0.0012))), 0.34);
}
