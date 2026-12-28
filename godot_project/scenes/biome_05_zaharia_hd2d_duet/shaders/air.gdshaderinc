// Light and air that every surface of the oasis shares. All values of the hour arrive as uniforms from stage/look.gd.
// Everything is computed in linear light and leaves the 3D picture as HDR; finish.gdshader turns it into what the screen shows.
// Phone rule: nothing here or in any other shader of this folder reads the depth buffer or the picture on the screen.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;           // soft clouds, net of light, slope x, slope z of small waves
uniform vec3 sun_dir = vec3(0.57, -0.77, -0.30);                             // the way the light travels
uniform vec3 sun_light = vec3(1.0);          // colour and strength of the sun or the moon
uniform vec3 sky_light = vec3(0.5);          // colour of the open sky on surfaces: what makes shade blue
uniform vec3 bounce_light = vec3(1.0);       // noon sun that comes back from sand and walls (baked channel g)
uniform vec3 dusk_light = vec3(0.0);         // the same for the low evening sun (baked channel a)
uniform vec3 lamp_light = vec3(1.0, 0.6, 0.3);
uniform vec3 shade_floor = vec3(0.02);       // the darkest a surface may get
uniform vec3 haze_color = vec3(0.8, 0.7, 0.6);      // air near the horizon; the sky begins with the same colour
uniform vec3 haze_sun = vec3(0.0);           // what the sun adds to the air when one looks towards it
uniform float haze_from = 40.0;              // metres from the camera where the air begins to show
uniform float haze_len = 60.0;
uniform vec3 sky_low = vec3(0.6);            // the sky as it is mirrored, near the horizon and above
uniform vec3 sky_high = vec3(0.3);
uniform vec4 light_scale = vec4(1.25, 0.5, 5.0, 0.5);

uniform float level = -0.3;                  // height of the water of the pool, metres
uniform vec4 pool_rect = vec4(-8.0, 4.0, 40.0, 22.0);                        // the pool lies in here; no water anywhere else
uniform vec3 water_tint = vec3(0.30, 0.82, 0.84);     // what one metre of water leaves of the light
uniform vec3 water_body = vec3(0.01, 0.22, 0.25);     // what the water itself gives back

uniform float heat = 0.0;                    // how much the hot air makes far things dance

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}

// The Compatibility renderer hands painted colours over as they are, so every shader opens them itself.
vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

// Godot 4.8 (Compatibility) adds a light that throws shadows in a second pass and sends that pass through linear_to_srgb(), also when the
// picture is linear as it is here. Unattended, every sunlit colour turns pale and flat. sunlit() cancels it: write
//     SPECULAR_LIGHT += sunlit(ALBEDO * light);
// in light() and leave DIFFUSE_LIGHT alone. Should a later Godot no longer do this, set SUN_FOLDED in stage/look.gd to false.
uniform float sun_folded = 1.0;
vec3 sunlit(vec3 want) {
	return mix(want, pow((max(want, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)) - 0.00083, sun_folded);
}

vec4 open_light(vec4 c) {
	return c * c * light_scale;
}

// Close to a lamp the light is folded back a little, so that stone and wood keep their colour.
vec3 fire(float b) {
	vec3 w = b * lamp_light;
	return w / (1.0 + 0.10 * max(w.r, max(w.g, w.b)));
}

// All light that does not come straight from the sun. lit: the four baked channels; n: normal in the world.
vec3 around(vec4 lit, vec3 n) {
	return lit.r * sky_light + lit.g * bounce_light + lit.a * dusk_light + fire(lit.b) + shade_floor * (0.55 + 0.45 * n.y);
}

// Light that small waves focus on the bed: two nets that drift through each other.
float threads(vec2 p) {
	float a = texture(noise_tex, p * 0.200 + vec2(TIME * 0.0120, TIME * 0.0070)).g;
	float b = texture(noise_tex, p * 0.245 + vec2(0.37 - TIME * 0.0090, 0.61 + TIME * 0.0110)).g;
	return min(a, b) * 2.4 + a * b;
}

// Slope of the pool at a spot, three sizes of ripples that run at their own pace.
vec2 swell(vec2 p) {
	vec2 a = texture(noise_tex, p * 0.090 + vec2(TIME * 0.0050, TIME * 0.0082)).ba - 0.5;
	vec2 b = texture(noise_tex, p * vec2(0.217, 0.239) + vec2(-TIME * 0.0121, TIME * 0.0156)).ba - 0.5;
	vec2 c = texture(noise_tex, p * vec2(0.61, 0.57) + vec2(TIME * 0.0310, TIME * 0.0250)).ba - 0.5;
	return a * 0.95 + b * 0.80 + c * 0.55;
}

// Haze between a point and the eye: 0 clear .. 1 gone. It lies thicker in the valley than on the heights.
float veil(vec3 p, vec3 eye) {
	float d = max(distance(p, eye) - haze_from, 0.0) / haze_len;
	d *= 1.0 + 0.9 * smoothstep(-2.0, -18.0, p.y);
	return 1.0 - exp(-d * sqrt(d + 0.02) * 1.15);
}

vec3 air_color(vec3 p, vec3 eye) {
	vec3 d = normalize(p - eye);
	float s = max(dot(d, -sun_dir), 0.0);
	return haze_color + haze_sun * (0.35 * s + 0.65 * pow(s, 6.0));
}

// 陽炎: far things sway a little, the more the farther and the lower they stand. For vertex().
vec3 dance(vec3 p, vec3 eye) {
	float d = smoothstep(45.0, 130.0, distance(p, eye)) * heat;
	return d <= 0.0 ? vec3(0.0) : vec3(sin(TIME * 2.3 + p.y * 1.9 + p.x * 0.7) + 0.6 * sin(TIME * 3.7 + p.y * 4.1), 0.7 * sin(TIME * 2.9 + p.x * 0.9 + p.z * 0.6), 0.0) * 0.085 * d;
}

vec3 sky_in(vec3 r) {
	return mix(sky_low, sky_high, smoothstep(0.02, 0.80, clamp(r.y, 0.0, 1.0)));
}

bool in_pool(vec3 p) {
	vec2 q = p.xz - pool_rect.xy;
	return p.y < level && all(greaterThan(q, vec2(0.0))) && all(lessThan(q, pool_rect.zw));
}

// Colour seen through the water above it. Returns what the sun still does down there: x = threads of light, y = share that is left.
vec2 sunk(inout vec3 e, inout vec3 alb, vec3 p, vec3 n, vec3 to_eye) {
	if (!in_pool(p)) {
		return vec2(0.0, 1.0);
	}
	float d = level - p.y;
	float path = d * (1.0 + 0.55 / max(to_eye.y, 0.25));
	vec3 through = pow(water_tint, vec3(path * 0.80));
	float t = threads(p.xz + sun_dir.xz * d) * smoothstep(0.0, 0.16, d) * exp(-d * 0.55) * smoothstep(0.1, 0.8, n.y);
	e *= 1.0 + 0.8 * t;
	e = e * through + water_body * (1.0 - through);
	alb *= through;
	return vec2(t, mix(1.0, 0.80, smoothstep(0.0, 1.0, d)));
}
