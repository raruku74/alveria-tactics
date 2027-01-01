// Light, air and water that every surface of the steppe shares. All values of the hour arrive as uniforms from stage/look.gd.
// Everything is computed in linear light and leaves the 3D picture as HDR; finish.gdshader turns it into what the screen shows.
// Phone rule: nothing here or in any other shader of this folder reads the depth buffer or the picture on the screen.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;           // soft clouds, net of light, slope x, slope z of small waves
uniform vec3 sun_dir = vec3(0.34, -0.72, -0.60);                             // the way the light travels
uniform vec3 sun_light = vec3(1.0);          // colour and strength of the sun
uniform vec3 sky_light = vec3(0.5);          // colour of the open sky on surfaces: what makes shade blue-grey
uniform vec3 bounce_light = vec3(1.0);       // high sun that comes back from ground and walls (baked channel g)
uniform vec3 dusk_light = vec3(0.0);         // the same for the low evening sun (baked channel a)
uniform vec3 lamp_light = vec3(1.0, 0.6, 0.3);
uniform vec3 shade_floor = vec3(0.02);       // the darkest a surface may get
uniform vec3 haze_color = vec3(0.7, 0.8, 0.9);      // air near the horizon; the sky begins with the same colour
uniform vec3 haze_sun = vec3(0.0);           // what the sun adds to the air when one looks towards it
uniform float haze_from = 40.0;              // metres from the camera where the air begins to show
uniform float haze_len = 60.0;
uniform vec3 sky_low = vec3(0.6);            // the sky as water and metal throw it back, near the horizon and above
uniform vec3 sky_high = vec3(0.3);
uniform vec4 light_scale = vec4(1.25, 0.9, 5.0, 0.9);
uniform float level = -0.30;                 // the surface of the sea, metres
uniform vec3 water_body = vec3(0.05, 0.20, 0.25);
uniform sampler2D sea_tex : filter_linear, repeat_disable;                 // height of the bed, metres to posts, metres to the shore, lamps
uniform vec4 sea_rect = vec4(-45.0, -75.0, 110.0, 110.0);
// 風: one wind for everything. wind_dir is where it blows to (x, z), blown the metres it has carried the air so far: stage/stage.gd adds them up, so a wind that
// turns never makes the grass jump.
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform vec2 blown = vec2(0.0);
uniform float wind = 1.0;                    // 0 dead calm .. 1 the wind of the steppe
uniform float cloud_k = 0.5;                 // how dark the shadows of the clouds lie on the far plain
// 野火: what the fire and the hooves have done to every tile. r burnt, g in flames, b trampled, a smoke; one dot a tile, the noise makes real edges of it.
uniform sampler2D burn_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 burn_rect = vec4(1.0e6, 1.0e6, 1.0, 1.0);

vec4 burn_raw(vec2 p) {
	vec2 q = (p - burn_rect.xy) / burn_rect.zw;
	return q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0 ? textureLod(burn_tex, q, 0.0) : vec4(0.0);
}

vec4 burn_at(vec2 p) {
	vec4 b = burn_raw(p);
	if (b.r + b.g + b.b > 0.001) {
		float n = (textureLod(noise_tex, p * 0.37, 0.0).r - 0.5) * 0.9 + (textureLod(noise_tex, p * 1.3, 0.0).r - 0.5) * 0.35;
		b.rgb = smoothstep(vec3(0.30), vec3(0.62), b.rgb + n * step(0.001, b.rgb));
	}
	return b;
}

// A gust that runs over the plain with the wind: 0 quiet .. 1 the crest.
float gust_at(vec2 p) {
	return smoothstep(0.40, 0.66, textureLod(noise_tex, (p - blown) * 0.0270, 1.0).r * 0.7 + textureLod(noise_tex, (p - blown * 1.18) * 0.0610, 1.0).r * 0.3);
}

// Shadows of clouds far off; over the board the light stays even, so that no tile looks like another kind of ground.
float cloud_shade(vec2 p) {
	float far_ = smoothstep(14.0, 34.0, distance(p, vec2(12.0, 9.0)));
	return 1.0 - cloud_k * far_ * smoothstep(0.50, 0.62, textureLod(noise_tex, (p - blown * 1.6) * 0.0068 + 0.17, 0.0).r);
}

// Metres to the edge of the land, negative in the water. Off the map of the water there is only land.
float shore_at(vec2 p) {
	vec2 q = (p - sea_rect.xy) / sea_rect.zw;
	vec2 e = min(q, 1.0 - q) * sea_rect.zw;
	return mix(8.0, (texture(sea_tex, q).b - 0.5) * 16.0, clamp(min(e.x, e.y) * 0.25, 0.0, 1.0));
}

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
	return mix(want, pow((max(want, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), sun_folded);      // the engine's own curve has no straight foot
}

vec4 open_light(vec4 c) {
	return c * c * light_scale;
}

// Close to a lamp the light is folded back a little, so that stone and wood keep their colour.
vec3 fire(float b) {
	b *= b / (b + 0.55) * 1.55;                   // the circle of a lamp ends sooner, the evening begins where it ends
	vec3 w = b * lamp_light;
	return w / (1.0 + 0.14 * max(w.r, max(w.g, w.b)));
}

// The eye gets used to a fire: near a lamp the blue of the sky steps back, so that stone turns amber there and not pink.
uniform float settle = 0.0;
vec3 used_to(float b) {
	float w = b * b / (b + 0.55) * 1.55 * lamp_light.r;
	return mix(vec3(1.0), vec3(0.80, 0.90, 1.0), settle * w / (w + 0.30));
}

// All light that does not come straight from the sun. lit: the four baked channels; n: normal in the world.
vec3 around(vec4 lit, vec3 n) {
	return (lit.r * sky_light + lit.g * bounce_light + shade_floor * (0.55 + 0.45 * n.y)) * used_to(lit.b) + lit.a * dusk_light + fire(lit.b);
}

// Air between a point and the eye: rgb its colour, a how much of the point it hides. The plain runs out into it before one sees its end.
vec4 airy(vec3 p, vec3 eye) {
	vec3 to = p - eye;
	float far_ = length(to);
	vec3 dir = to / far_;
	float d = max(far_ - haze_from, 0.0) / haze_len;
	d *= 1.0 - 0.45 * smoothstep(8.0, 60.0, p.y);
	float k = 1.0 - exp(-d * sqrt(d + 0.02) * 1.15);
	float s = max(dot(dir, -sun_dir), 0.0);
	return vec4(haze_color + haze_sun * (0.35 * s + 0.65 * pow(s, 6.0)), k);
}

// Embers in burnt grass and wood: cells that breathe, and a crest of light where the fire stands now. burn = burn_at().
vec3 embers(vec3 p, vec4 burn) {
	float a = texture(noise_tex, p.xz * 1.7 + p.y * 0.9).r, b = texture(noise_tex, p.xz * 4.3 - p.y * 1.7 + 0.3).r;
	float beat = 0.6 + 0.4 * sin(TIME * 2.1 + a * 30.0);
	float cell = smoothstep(0.54, 0.66, a * 0.5 + b * 0.5);
	return vec3(1.0, 0.24, 0.035) * (cell * beat * burn.a * burn.r * 2.6 + burn.g * (0.5 + 2.0 * smoothstep(0.40, 0.62, b)) * 2.2);
}

vec3 sky_in(vec3 r) {
	return mix(sky_low, sky_high, smoothstep(0.02, 0.80, clamp(r.y, 0.0, 1.0)));
}

// Whatever lies below the surface loses its red, then its blue, on the way through the water: sand turns olive green. Nets of light run over it.
// The result of drowned(): metres of water above the point, 0 on dry land.
uniform vec3 water_clear = vec3(1.55, 0.800, 1.050);      // how much of red, green and blue a metre of water takes
float drowned(vec3 p) {
	return max(level - p.y, 0.0);
}

vec3 sunk(vec3 alb, vec3 p, float d) {
	if (d <= 0.0) {
		return alb;
	}
	vec3 clear = exp(-d * water_clear);
	float net = texture(noise_tex, p.xz * 0.33 + vec2(TIME * 0.011, TIME * 0.019)).g * texture(noise_tex, p.xz * 0.29 + vec2(-TIME * 0.013, TIME * 0.016) + 0.4).g;
	return alb * clear * (0.80 + 2.4 * net * smoothstep(0.02, 0.25, d) * exp(-d * 0.45));
}
