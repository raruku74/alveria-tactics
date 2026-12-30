// Light and air that every surface of the town shares. All values of the hour arrive as uniforms from stage/look.gd.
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
uniform float level = -0.35;                 // the surface of the river, metres; it moves
uniform float murk = 0.0;                    // 1: brown water of a flood
uniform vec3 water_body = vec3(0.05, 0.20, 0.25);
uniform sampler2D river_tex : filter_linear, repeat_disable;                 // height of the bed, metres to posts, metres to the shore, lamps
uniform vec4 river_rect = vec4(-40.0, -110.0, 100.0, 170.0);
uniform vec3 mist_color = vec3(0.8);
uniform float mist_k = 0.0;                  // 川霧: 0 none .. 1 thick, lies on the river and the low meadows
uniform sampler2D burn_tex : filter_linear, repeat_disable;                  // burning wheat: r how far a spot is burnt, g light of the flames
uniform vec4 burn_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float burn_on = 0.0;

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
	return mix(vec3(1.0), vec3(0.86, 0.66, 0.34), settle * w / (w + 0.30));
}

// All light that does not come straight from the sun. lit: the four baked channels; n: normal in the world.
vec3 around(vec4 lit, vec3 n) {
	return (lit.r * sky_light + lit.g * bounce_light + shade_floor * (0.55 + 0.45 * n.y)) * used_to(lit.b) + lit.a * dusk_light + fire(lit.b);
}

// What burning wheat throws on everything round it.
vec3 embers(vec3 p, vec3 n) {
	if (burn_on < 0.5) {
		return vec3(0.0);
	}
	float g = texture(burn_tex, (p.xz + n.xz * 0.5 - burn_rect.xy) / burn_rect.zw).g;
	float beat = 0.80 + 0.35 * texture(noise_tex, vec2(TIME * 0.37, p.x * 0.05)).r;
	return vec3(1.0, 0.36, 0.07) * g * g * 5.0 * beat * exp(-max(p.y - 1.2, 0.0) * 0.45);
}

// Air between a point and the eye: rgb its colour, a how much of the point it hides. Haze grows with the distance, mist lies low.
vec4 airy(vec3 p, vec3 eye) {
	vec3 to = p - eye;
	float far_ = length(to);
	vec3 dir = to / far_;
	float d = max(far_ - haze_from, 0.0) / haze_len;
	d *= 1.0 - 0.45 * smoothstep(6.0, 50.0, p.y);
	float k = 1.0 - exp(-d * sqrt(d + 0.02) * 1.15);
	float s = max(dot(dir, -sun_dir), 0.0);
	vec3 c = haze_color + haze_sun * (0.35 * s + 0.65 * pow(s, 6.0));
	if (mist_k > 0.002) {
		vec2 q = (p.xz - river_rect.xy) / river_rect.zw;
		float river = 1.0 - smoothstep(-1.0, 9.0, (texture(river_tex, q).b - 0.5) * 16.0);
		float roll = texture(noise_tex, p.xz * vec2(0.021, 0.034) + vec2(TIME * 0.0042, TIME * 0.0020)).r * 0.65 + texture(noise_tex, p.xz * 0.083 - vec2(TIME * 0.0061, 0.0)).r * 0.35;
		float lies = smoothstep(0.34, 0.66, roll + 0.16 * river);
		float thick = exp(-max(p.y + 0.35, 0.0) * mix(1.25, 0.80, river)) * mix(0.16, 0.80, river) * (0.35 + 0.95 * lies);
		thick *= min(0.62 / max(-dir.y, 0.16), 2.6) * mix(1.0, 1.7, smoothstep(18.0, 60.0, far_));
		float m = (1.0 - exp(-thick * mist_k)) * 0.90;
		c = mix(mist_color * (0.90 + 0.22 * lies) + haze_sun * 0.5 * s, c, k / max(k + m, 0.001) * k);
		k = 1.0 - (1.0 - k) * (1.0 - m);
	}
	return vec4(c, k);
}

vec3 sky_in(vec3 r) {
	return mix(sky_low, sky_high, smoothstep(0.02, 0.80, clamp(r.y, 0.0, 1.0)));
}

// Whatever lies below the surface loses its red, then its green, on the way through the water; nets of light run over it.
// x: metres of water above the point, 0 on dry land.
float drowned(vec3 p) {
	return max(level - p.y, 0.0);
}

vec3 sunk(vec3 alb, vec3 p, float d) {
	if (d <= 0.0) {
		return alb;
	}
	vec3 clear = exp(-d * mix(vec3(1.55, 0.52, 0.42), vec3(1.5, 1.9, 2.9), murk));
	float net = texture(noise_tex, p.xz * 0.43 + vec2(TIME * 0.012, TIME * 0.031)).g * texture(noise_tex, p.xz * 0.37 + vec2(-TIME * 0.015, TIME * 0.024) + 0.4).g;
	return alb * clear * (0.72 + 2.6 * net * smoothstep(0.02, 0.25, d) * (1.0 - 0.8 * murk) * exp(-d * 0.8));
}
