// Light and air that every surface of the fortress shares. All values of the hour arrive as uniforms from stage/look.gd.

uniform sampler2DArray grain_tex : filter_nearest_mipmap, repeat_enable;     // light, slope x, slope y, patches
uniform sampler2DArray soft_tex : filter_linear_mipmap, repeat_enable;       // the same textures, read smoothly as noise
uniform vec3 sun_dir = vec3(0.45, -0.62, 0.64);
uniform vec3 sky_light = vec3(0.5);          // colour of the open sky on surfaces
uniform vec3 bounce_light = vec3(1.0);       // sunlight that comes back from walls
uniform vec3 fire_light = vec3(1.0, 0.5, 0.2);
uniform vec3 pour_light = vec3(0.0);         // the molten iron, 0 while the runner is cold
uniform vec3 shade_floor = vec3(0.05);       // the darkest a surface may get
uniform vec3 haze_color = vec3(0.5);
uniform float haze_amount = 1.0;
uniform float smoke_shade = 0.5;             // drifting shadows of the chimney smoke
uniform vec4 light_scale = vec4(1.25, 0.3, 5.0, 7.0);

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}

float soft(vec2 p) {
	return textureLod(soft_tex, vec3(p, 1.0), 0.0).a;
}

vec4 open_light(vec4 c) {
	return c * c * light_scale;
}

// Warm light close to a fire is folded back, so nothing burns out to white.
vec3 indoor(vec4 c) {
	vec3 w = c.b * fire_light + c.a * pour_light;
	return c.r * sky_light + c.g * bounce_light + w / (1.0 + 0.22 * max(w.r, max(w.g, w.b)));
}

float drift(vec3 p) {
	vec2 q = (p.xz - sun_dir.xz / sun_dir.y * p.y) * 0.021;
	float s = soft(q + vec2(TIME * 0.0034, TIME * 0.0021)) * 0.65 + soft(q * 2.3 - vec2(TIME * 0.0050, 0.0)) * 0.35;
	return 1.0 - smoke_shade * smoothstep(0.44, 0.62, s);
}

vec3 haze(vec3 c, vec3 p, vec3 eye) {
	vec2 o = max(max(vec2(-1.0, 0.0) - p.xz, p.xz - vec2(21.0, 27.0)), vec2(0.0));
	float behind = max(-p.z - 1.0, 0.0) + max(p.x - 24.0, 0.0);
	float d = length(o) * 0.75 + behind * 0.35;
	float k = 1.0 - exp(-pow(d / 17.0, 1.5) * haze_amount);
	k *= 1.0 - 0.45 * smoothstep(1.0, 9.0, p.y);
	return mix(c, haze_color, clamp(k, 0.0, 0.94));
}
