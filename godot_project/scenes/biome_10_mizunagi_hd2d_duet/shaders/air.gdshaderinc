// Light, air and sea that every surface of the bay shares. All values of the hour arrive as uniforms from stage/look.gd.
// Everything is computed in linear light and leaves the 3D picture as HDR; shaders/finish.gdshader turns it into what the screen shows.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;           // soft clouds, net of foam, slope x, slope z of a choppy sea
uniform vec3 sun_dir = vec3(0.4, -0.66, 0.64);
uniform vec3 sun_light = vec3(1.0);          // colour and strength of the sun or the moon
uniform vec3 sky_light = vec3(0.5);          // colour of the open sky on surfaces
uniform vec3 bounce_light = vec3(1.0);       // sunlight that comes back from sand and walls
uniform vec3 lamp_light = vec3(1.0, 0.6, 0.3);
uniform vec3 glimmer = vec3(0.3);            // light the sea throws upwards
uniform vec3 shade_floor = vec3(0.02);       // the darkest a surface may get
uniform vec3 haze_color = vec3(0.5);
uniform float haze_from = 40.0;              // metres from the camera where the air begins to show
uniform float haze_len = 60.0;
uniform float cloud = 0.3;                   // drifting shadows of the clouds
uniform vec4 light_scale = vec4(1.25, 0.4, 5.0, 1.0);

uniform float level = -0.9;                  // where the sea stands now, metres
uniform float wet_line = -0.85;              // up to here the ground is still wet from the last water
uniform vec3 water_tint = vec3(0.55, 0.82, 0.86);     // what one metre of water leaves of the light
uniform vec3 water_body = vec3(0.02, 0.10, 0.12);     // what the water itself gives back
uniform vec3 sky_low = vec3(0.6);            // the sky as the sea mirrors it, near the horizon and above
uniform vec3 sky_high = vec3(0.3);
uniform sampler2D mirror_tex : filter_linear, repeat_disable;     // the bay seen from below the surface, see stage/mirror.gd
uniform float mirror_on = 1.0;

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}

vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec4 open_light(vec4 c) {
	return c * c * light_scale;
}

// Close to a lantern the light is folded back a little, so paper and wood keep their colour.
vec3 fire(float b) {
	vec3 w = b * lamp_light;
	return w / (1.0 + 0.10 * max(w.r, max(w.g, w.b)));
}

float drift(vec3 p) {
	vec2 q = (p.xz - sun_dir.xz / sun_dir.y * p.y) * 0.011;
	float s = textureLod(noise_tex, q + vec2(TIME * 0.0022, TIME * 0.0014), 0.0).r * 0.65 + textureLod(noise_tex, q * 2.3 - vec2(TIME * 0.0031, 0.0), 1.0).r * 0.35;
	return 1.0 - cloud * smoothstep(0.46, 0.66, s);
}

// Light that the waves focus on the bed: two nets that drift through each other.
float threads(vec2 p) {
	float a = texture(noise_tex, p * 0.170 + vec2(TIME * 0.0120, TIME * 0.0070)).g;
	float b = texture(noise_tex, p * 0.205 + vec2(0.37 - TIME * 0.0090, 0.61 + TIME * 0.0110)).g;
	return min(a, b) * 2.2 + a * b;
}

// Slope of the sea at a spot, three sizes of waves that run at their own pace.
vec2 swell(vec2 p) {
	vec2 a = texture(noise_tex, p * 0.052 + vec2(TIME * 0.0050, TIME * 0.0092)).ba - 0.5;
	vec2 b = texture(noise_tex, p * vec2(0.137, 0.149) + vec2(-TIME * 0.0121, TIME * 0.0176)).ba - 0.5;
	vec2 c = texture(noise_tex, p * vec2(0.41, 0.37) + vec2(TIME * 0.0310, TIME * 0.0270)).ba - 0.5;
	return a * 0.95 + b * 0.80 + c * 0.55;
}

float veil(vec3 p, vec3 eye) {
	float d = max(distance(p, eye) - haze_from, 0.0) / haze_len;
	return 1.0 - exp(-d * sqrt(d) * 1.9);
}

vec3 sky_in(vec3 r) {
	float up = clamp(r.y, 0.0, 1.0);
	float c = textureLod(noise_tex, r.xz / (up + 0.35) * 0.16 + TIME * 0.0012, 0.0).r;
	return mix(sky_low, sky_high, clamp(smoothstep(0.10, 0.92, up) + (c - 0.5) * 0.75, 0.0, 1.0));
}

// The mirror picture where a level surface at p lies. It is made for the height of the sea; other heights are shifted.
vec4 mirrored_at(vec3 p, mat4 view, mat4 proj, vec2 shake) {
	vec4 c = proj * view * vec4(p.x, 2.0 * level - p.y, p.z, 1.0);
	vec2 uv = c.xy / c.w * 0.5 + 0.5;
	uv.y = 1.0 - uv.y;
	return textureLod(mirror_tex, clamp(uv + shake, vec2(0.002), vec2(0.998)), 0.0) * mirror_on;
}
