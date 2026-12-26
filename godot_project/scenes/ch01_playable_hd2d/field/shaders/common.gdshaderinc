// The drowned cathedral: light that every surface shares.
// Sun = one shadowed DirectionalLight3D filtered through a mask of the north wall (stained glass, masonry, open sky).
// Sky, bounce and still firelight = baked per vertex (tools/bake.py) or read from a probe map.

uniform sampler2D gobo_tex : filter_linear_mipmap, repeat_disable;   // square-root encoded
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec4 gobo_rect = vec4(-6.0, 28.0, 14.0, -1.75);              // x0, width, height, plane z
uniform vec3 sun_dir = vec3(0.32, -0.60, 0.73);                      // the way the light travels
uniform vec3 dusk = vec3(1.0);                                       // combat staging multiplies the stage by this
uniform vec3 evening = vec3(1.0);                                    // what the sinking sun leaves of sky and bounce light
uniform float hour = 0.0;                                            // 0 golden, 0.5 crimson, 1 the sun is gone
uniform vec4 cast_light = vec4(0.0, 0.0, 0.0, 0.0);                  // spell light: world position, radius
uniform vec3 cast_color = vec3(0.0);

// Combat staging darkens the stage by "dusk", except in a pool of light around the two who fight.
uniform vec4 pool = vec4(0.0);                                       // x, z of both fighters
uniform vec2 pool_size = vec2(0.0, 2.4);                             // strength, radius

vec3 dusk_at(vec3 p) {
	if (pool_size.x <= 0.0) {
		return dusk;
	}
	vec2 ab = pool.zw - pool.xy;
	float t = clamp(dot(p.xz - pool.xy, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
	float d = length(p.xz - pool.xy - ab * t) / pool_size.y;
	return mix(dusk, vec3(1.10, 1.03, 0.94), pool_size.x * (1.0 - smoothstep(0.30, 1.0, d)));
}

vec3 wall_light(vec3 p, float soft) {
	float t = (gobo_rect.w - p.z) / sun_dir.z;
	t = p.z > gobo_rect.w - 0.9 ? min(t, 0.0) : t;       // joints and reveals inside the wall itself
	vec2 q = p.xy + sun_dir.xy * t;
	vec2 uv = vec2((q.x - gobo_rect.x) / gobo_rect.y, 1.0 - q.y / gobo_rect.z);
	if (t > 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0) {
		return vec3(1.0);
	}
	vec4 g = textureLod(gobo_tex, uv, clamp(-t * 0.13, 0.0, 2.2) + soft);
	return g.rgb * g.rgb * (1.0 + 2.4 * g.a);
}

vec3 through_wall(vec3 p) {
	return wall_light(p, 0.0);
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}

// Dust in the light and mist far off, gathered on the way from the eye to a surface. Every opaque surface does this for
// itself, so the beams stop exactly at whatever they touch and no depth or screen texture is ever read (Adreno GLES3).
uniform int air_steps = 10;
uniform float air_density = 0.021;
uniform vec3 air_sun = vec3(1.0, 0.73, 0.44);

float speckle(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

vec3 air(vec3 eye, vec3 p, vec2 frag) {
	vec3 dir = p - eye;
	float len = length(dir);
	dir /= len;
	vec3 t0 = (vec3(-4.0, 0.0, -1.5) - eye) / dir;
	vec3 t1 = (vec3(21.0, 10.5, 15.5) - eye) / dir;
	vec3 a = min(t0, t1);
	vec3 b = max(t0, t1);
	float near = max(max(a.x, a.y), max(a.z, 0.0));
	float far = min(min(b.x, b.y), min(b.z, len));
	vec3 acc = vec3(0.0);
	if (far > near && air_steps > 0) {
		float st = (far - near) / float(air_steps);
		float j = speckle(frag);
		for (int i = 0; i < air_steps; i++) {
			vec3 q = eye + dir * (near + (float(i) + j) * st);
			float dust = 0.42 + 1.15 * texture(noise_tex, q.xy * 0.13 + vec2(q.z * 0.09, TIME * 0.008)).r;
			acc += wall_light(q, 2.8) * dust * (0.55 + 0.45 * smoothstep(0.0, 5.0, q.y));
		}
		acc *= st * air_density * air_sun * (0.35 + 1.25 * pow(max(dot(dir, -sun_dir), 0.0), 2.0));
	}
	float haze = 1.0 - exp(-max(len - 44.0, 0.0) * 0.010);
	return (acc + vec3(0.32, 0.40, 0.44) * evening * haze * 0.4) * dusk;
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

// Animated caustic web: bright cell walls, two sheets multiplied.
vec2 web_cell(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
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

float web(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float a = 9.0;
	float b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = web_cell(i + g);
			o = 0.5 + 0.42 * sin(t + 6.2831 * o);
			float d = length(g + o - f);
			b = d < a ? a : min(b, d);
			a = min(a, d);
		}
	}
	return b - a;
}
