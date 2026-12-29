// The mountain fort: light and air that every surface shares.
// Sun = one DirectionalLight3D with a shadow map. Sky, bounced sunlight and fires = baked per corner (tools/build.py) or, for people and
// markers, read from a small map of the board. No depth and no screen texture is read anywhere (Adreno GLES3).

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D soft_tex : filter_linear_mipmap, repeat_enable;    // slow cloud noise
uniform vec3 sun_dir = vec3(0.79, -0.50, -0.38);                     // the way the light travels
uniform vec3 dusk = vec3(1.0);                                       // combat staging multiplies the stage by this
uniform vec3 evening = vec3(1.0);                                    // what the sinking sun leaves of sky and bounce light
uniform float hour = 0.0;                                            // 0 late afternoon, 1 the sun touches the hills
uniform vec4 cast_light = vec4(0.0, 0.0, 0.0, 0.0);                  // spell light: world position, radius
uniform vec3 cast_color = vec3(0.0);
uniform vec4 pool = vec4(0.0);                                       // combat staging keeps its light round the fighters: x, z of both
uniform vec2 pool_size = vec2(0.0, 2.4);                             // strength, radius
uniform vec3 haze_color = vec3(0.55, 0.36, 0.26);
uniform vec3 haze_glow = vec3(0.42, 0.20, 0.07);                     // towards the sun
uniform vec3 mist_color = vec3(0.20, 0.23, 0.33);                    // cold air in the gorge and over the valley

vec3 dusk_at(vec3 p) {
	if (pool_size.x <= 0.0) {
		return dusk;
	}
	vec2 ab = pool.zw - pool.xy;
	float t = clamp(dot(p.xz - pool.xy, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
	float d = length(p.xz - pool.xy - ab * t) / pool_size.y;
	return mix(dusk, vec3(1.10, 1.03, 0.94), pool_size.x * (1.0 - smoothstep(0.30, 1.0, d)));
}

vec3 through_wall(vec3 p) {            // nothing colours the sun here
	return vec3(1.0);
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}

float speckle(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

float soft(vec2 p) {
	return textureLod(soft_tex, p, 0.0).r;
}

vec3 air(vec3 eye, vec3 p, vec2 frag) {        // on the board itself the air is clear
	return vec3(0.0);
}

// Aerial perspective is measured from the edge of the battlefield, not from the camera: the board stays clear at every zoom.
// x = distance, y = cold mist in the depth.
vec2 veil(vec3 p) {
	vec2 o = max(max(vec2(-2.0, -6.0) - p.xz, p.xz - vec2(20.0, 17.0)), vec2(0.0));
	float far = 0.0;
	if (o.x + o.y > 0.0) {
		far = 0.93 * (1.0 - exp(-pow(length(o) / 88.0, 1.2)));
	}
	float deep = 0.0;
	if (p.y < -1.6) {
		deep = smoothstep(-1.6, -17.0, p.y);
		deep = clamp(deep * (0.62 + 0.62 * soft(p.xz * 0.016 + vec2(TIME * 0.0020, p.y * 0.010))), 0.0, 0.90);
	}
	return vec2(far, deep);
}

vec3 veiled(vec3 c, vec3 p, vec2 a) {
	if (a.y > 0.0) {
		c = mix(c, mist_color * (0.72 + 0.6 * soft(p.xz * 0.030 + vec2(TIME * 0.0030, -TIME * 0.0016))), a.y);
	}
	if (a.x > 0.0) {
		vec2 way = normalize(p.xz - vec2(8.5, 7.0));
		c = mix(c, haze_color + haze_glow * pow(max(dot(way, -normalize(sun_dir.xz)), 0.0), 2.0), a.x);
	}
	return c;
}

vec3 spell(vec3 p, vec3 n) {
	if (cast_light.w <= 0.0) {
		return vec3(0.0);
	}
	vec3 d = cast_light.xyz - p;
	float r = length(d) / cast_light.w;
	float k = max(1.0 - r, 0.0);
	return cast_color * k * k * (0.35 + 0.65 * max(dot(n, normalize(d)), 0.0));
}

// Folded light on moving water (after the well-known tileable caustic by joltz0r): soft knots joined by threads.
float caustic(vec2 uv, float time) {
	vec2 p = mod(uv * 6.2831853, 6.2831853) - 250.0;
	vec2 i = p;
	float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float t = time * (1.0 - 3.5 / float(n + 1));
		i = p + vec2(cos(t - i.x) + sin(t + i.y), sin(t - i.y) + cos(t + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + t) / 0.005), p.y / (cos(i.y + t) / 0.005)));
	}
	c = 1.17 - pow(c / 4.0, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}
