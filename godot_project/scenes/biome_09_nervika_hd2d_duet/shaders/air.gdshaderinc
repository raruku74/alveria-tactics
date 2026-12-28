// Light and air that every surface of the village shares. All values of the hour arrive as uniforms from stage/look.gd.
// Everything is computed in linear light and leaves the 3D picture as HDR; finish.gdshader turns it into what the screen shows.
// Phone rule: nothing here or in any other shader of this folder reads the depth buffer or the picture on the screen.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;           // soft clouds, net of light, slope x, slope z of small waves
uniform vec3 sun_dir = vec3(0.74, -0.59, -0.31);                             // the way the light travels
uniform vec3 sun_light = vec3(1.0);          // colour and strength of the sun or the moon
uniform vec3 sky_light = vec3(0.5);          // colour of the open sky on surfaces: what makes shade on snow blue
uniform vec3 bounce_light = vec3(1.0);       // noon sun that comes back from snow and walls (baked channel g)
uniform vec3 dusk_light = vec3(0.0);         // the same for the low evening sun (baked channel a)
uniform vec3 lamp_light = vec3(1.0, 0.6, 0.3);
uniform vec3 shade_floor = vec3(0.02);       // the darkest a surface may get
uniform vec3 haze_color = vec3(0.7, 0.8, 0.9);      // air near the horizon; the sky begins with the same colour
uniform vec3 haze_sun = vec3(0.0);           // what the sun adds to the air when one looks towards it
uniform float haze_from = 40.0;              // metres from the camera where the air begins to show
uniform float haze_len = 60.0;
uniform vec3 sky_low = vec3(0.6);            // the sky as ice and icicles throw it back, near the horizon and above
uniform vec3 sky_high = vec3(0.3);
uniform vec4 light_scale = vec4(1.25, 0.9, 5.0, 0.9);
uniform float level = -0.06;                 // the surface of the lake, metres: the mirror picture shows nothing below it
uniform vec3 snow_deep = vec3(0.55, 0.78, 1.0);     // light that has wandered through snow comes out in this colour
uniform float fresh = 0.0;                   // 降り積もる: snow of this night on everything that lies open to the sky
uniform float sparkle = 0.0;                 // single crystals that throw back the light
uniform vec3 sparkle_color = vec3(1.0);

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

// Close to a lamp the light is folded back a little, so that stone, wood and above all snow keep their colour.
vec3 fire(float b) {
	b *= b / (b + 0.55) * 1.55;                   // the circle of a lamp ends sooner, the night begins where it ends
	vec3 w = b * lamp_light;
	return w / (1.0 + 0.14 * max(w.r, max(w.g, w.b)));
}

// The eye gets used to a fire: near a lamp the blue of the sky steps back, so that snow turns amber there and not pink.
uniform float settle = 0.0;
vec3 used_to(float b) {
	float w = b * b / (b + 0.55) * 1.55 * lamp_light.r;
	return mix(vec3(1.0), vec3(0.80, 0.55, 0.16), settle * w / (w + 0.30));
}

// All light that does not come straight from the sun. lit: the four baked channels; n: normal in the world.
vec3 around(vec4 lit, vec3 n) {
	return (lit.r * sky_light + lit.g * bounce_light + shade_floor * (0.55 + 0.45 * n.y)) * used_to(lit.b) + lit.a * dusk_light + fire(lit.b);
}

// Haze between a point and the eye: 0 clear .. 1 gone.
float veil(vec3 p, vec3 eye) {
	float d = max(distance(p, eye) - haze_from, 0.0) / haze_len;
	d *= 1.0 - 0.45 * smoothstep(4.0, 40.0, p.y);
	return 1.0 - exp(-d * sqrt(d + 0.02) * 1.15);
}

vec3 air_color(vec3 p, vec3 eye) {
	vec3 d = normalize(p - eye);
	float s = max(dot(d, -sun_dir), 0.0);
	return haze_color + haze_sun * (0.35 * s + 0.65 * pow(s, 6.0));
}

vec3 sky_in(vec3 r) {
	return mix(sky_low, sky_high, smoothstep(0.02, 0.80, clamp(r.y, 0.0, 1.0)));
}

// Crystals that flash one after the other as the hour and the eye move, two pixels wide at most.
float crystals(vec2 p, float cell) {
	vec2 i = floor(p / cell);
	vec3 r = fract(sin(vec3(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)), dot(i, vec2(419.2, 371.9)))) * 43758.5453);
	vec2 d = p - (i + 0.2 + 0.6 * r.xy) * cell;
	float px = max(length(dFdx(p)), length(dFdy(p)));
	return smoothstep(px * 1.0, px * 0.2, length(d)) * pow(max(sin(TIME * (0.5 + 1.3 * r.z) + r.x * 40.0), 0.0), 12.0) * step(r.y, 0.24);
}

// How sunlight falls on snow: it reaches a little round every edge and comes out blue there.
vec3 on_snow(float nl) {
	float hard = max(nl, 0.0);
	float soft = clamp((nl + 0.28) / 1.28, 0.0, 1.0);
	return vec3(hard) * 0.90 + snow_deep * max(soft * soft - hard * 0.72, 0.0) * 0.42;
}
