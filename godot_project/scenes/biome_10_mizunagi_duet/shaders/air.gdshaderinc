// Light, air and sea that every surface of the bay shares. All values of the hour arrive as uniforms from stage/look.gd.

uniform sampler2DArray grain_tex : filter_nearest_mipmap, repeat_enable;     // light, slope x, slope y, patches
uniform sampler2DArray soft_tex : filter_linear_mipmap, repeat_enable;       // the same textures, read smoothly as noise
uniform vec3 sun_dir = vec3(0.4, -0.66, 0.64);
uniform vec3 sun_light = vec3(1.0);          // colour and strength of the sun, for the mirror picture and for light under water
uniform vec3 sky_light = vec3(0.5);          // colour of the open sky on surfaces
uniform vec3 bounce_light = vec3(1.0);       // sunlight that comes back from sand and walls
uniform vec3 lamp_light = vec3(1.0, 0.6, 0.3);
uniform vec3 glimmer = vec3(0.3);            // light the sea throws upwards
uniform vec3 shade_floor = vec3(0.05);       // the darkest a surface may get
uniform vec3 haze_color = vec3(0.5);
uniform float haze_amount = 1.0;
uniform float cloud = 0.3;                   // drifting shadows of the clouds
uniform vec4 light_scale = vec4(1.25, 0.4, 5.0, 1.0);
uniform float px_per_m = 40.0;

uniform float level = -0.9;                  // where the sea stands now, metres
uniform float wet_line = -0.85;              // up to here the ground is still wet from the last water
uniform vec3 water_tint = vec3(0.55, 0.82, 0.86);     // what one metre of water leaves of the light
uniform vec3 water_body = vec3(0.02, 0.10, 0.12);     // what the water itself gives back
uniform vec3 sky_low = vec3(0.6);            // the sky as the sea mirrors it, near the horizon and above
uniform vec3 sky_high = vec3(0.3);
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;     // the bay seen from below the surface, see stage/mirror.gd
uniform float mirror_on = 1.0;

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

// Warm light close to a lantern is folded back, so nothing burns out to white.
vec3 indoor(vec4 c) {
	vec3 w = c.b * lamp_light;
	return c.r * sky_light + c.g * bounce_light + w / (1.0 + 0.22 * max(w.r, max(w.g, w.b)));
}

float drift(vec3 p) {
	vec2 q = (p.xz - sun_dir.xz / sun_dir.y * p.y) * 0.019;
	float s = soft(q + vec2(TIME * 0.0030, TIME * 0.0019)) * 0.65 + soft(q * 2.3 - vec2(TIME * 0.0044, 0.0)) * 0.35;
	return 1.0 - cloud * smoothstep(0.46, 0.62, s);
}

// Bright threads that cross each other: light focused by the waves.
float threads(vec2 p) {
	float a = soft(p * 0.105 + vec2(TIME * 0.0062, TIME * 0.0040));
	float b = soft(p * 0.118 + vec2(0.37 - TIME * 0.0054, 0.61 + TIME * 0.0033));
	float k = 1.0 - smoothstep(0.0, 0.055, abs(a - b));
	return k * k;
}

vec3 haze(vec3 c, vec3 p, vec3 eye) {
	vec2 o = max(max(vec2(-3.0, -2.0) - p.xz, p.xz - vec2(30.0, 18.0)), vec2(0.0));
	float behind = max(-p.z - 3.0, 0.0) + max(p.x - 31.0, 0.0);
	float d = length(o) * 0.55 + behind * 0.45;
	float k = 1.0 - exp(-pow(d / 17.0, 1.5) * haze_amount);
	float rim = min(min(p.x + 34.0, 62.0 - p.x), min(p.z + 35.0, 48.0 - p.z));       // the modelled land ends here: gone into the air before that
	return mix(c, haze_color, max(clamp(k, 0.0, 0.94), 1.0 - smoothstep(1.0, 13.0, rim)));
}

// The mirror picture where a level surface at p lies. The picture is made for the height of the sea; other heights are shifted.
vec4 mirrored_at(vec3 p, mat4 view, mat4 proj, vec2 shake, vec2 size) {
	vec4 c = proj * view * vec4(p - vec3(0.0, 2.0 * (p.y - level), 0.0), 1.0);
	vec2 uv = c.xy / c.w * 0.5 + 0.5;
	uv.y = 1.0 - uv.y;
	uv += shake;
	uv = (floor(uv * size) + 0.5) / size;
	return textureLod(mirror_tex, uv, 0.0) * mirror_on;
}

vec3 sky_in(vec3 r, float n) {
	return mix(sky_low, sky_high, clamp(smoothstep(0.35, 1.0, r.y) + (n - 0.5) * 0.9, 0.0, 1.0));
}
