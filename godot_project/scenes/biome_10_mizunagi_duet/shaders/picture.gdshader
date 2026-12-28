shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The last pass: whole-number enlargement of the small world picture, colour grading, glow, soft rims.

uniform sampler2D world_tex : filter_nearest, repeat_disable;
uniform sampler2D half_tex : filter_linear, repeat_disable;
uniform sampler2D glow_tex : filter_linear, repeat_disable;
uniform sampler2D wide_tex : filter_linear, repeat_disable;
uniform vec2 world_px = vec2(484.0, 274.0);
uniform float zoom = 4.0;
uniform float margin = 2.0;
uniform float margin_y = 2.0;
uniform vec2 scroll = vec2(0.0);
uniform float exposure = 1.0;
uniform float saturation = 1.08;
uniform float contrast = 1.05;
uniform vec4 shadow_tint = vec4(1.0);
uniform vec4 light_tint = vec4(1.0);
uniform float vignette = 0.36;
uniform float bloom = 0.6;
uniform float knee = 0.86;
uniform float low = 0.0;
uniform float levels = 46.0;
uniform vec3 lift = vec3(0.05);              // the colour of the deepest shadow

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0;
}

void fragment() {
	vec2 at = UV / SCREEN_PIXEL_SIZE / zoom + vec2(margin, margin_y) + scroll;
	vec2 uv = at / world_px;
	vec3 c = texture(world_tex, uv).rgb;
	float soft_top = smoothstep(0.105, 0.0, UV.y) * 0.62;
	float soft_low = smoothstep(0.925, 1.0, UV.y) * 0.85;
	float s = max(soft_top, soft_low);
	if (s > 0.0) {
		vec2 px = 1.0 / world_px;
		float r = 0.6 + 2.6 * s;
		vec3 b = texture(half_tex, uv).rgb * 2.0;
		b += texture(half_tex, uv + px * vec2(r, r * 0.4)).rgb + texture(half_tex, uv + px * vec2(-r, -r * 0.4)).rgb + texture(half_tex, uv + px * vec2(-r * 0.4, r)).rgb + texture(half_tex, uv + px * vec2(r * 0.4, -r)).rgb;
		c = mix(c, b / 6.0, smoothstep(0.0, 0.45, s));
	}
	vec3 g = texture(glow_tex, uv).rgb * 0.55 + texture(wide_tex, uv).rgb * 0.95;
	g *= vec3(1.0, 0.88, 0.74);
	c = 1.0 - (1.0 - min(c, vec3(1.0))) * (1.0 - min(g * bloom, vec3(0.92)));
	c *= exposure;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float strong = (max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(max(c.r, max(c.g, c.b)), 0.02);
	c = mix(vec3(l), c, mix(saturation, 0.94, smoothstep(0.25, 0.95, strong)));      // greys wake up, banners stay cloth
	c = mix(c, (c - 0.5) * contrast + 0.5, 1.0 - smoothstep(0.55, 1.0, l));
	c *= mix(shadow_tint.rgb, light_tint.rgb, smoothstep(0.10, 0.70, l));
	vec2 q = (UV - 0.5) * vec2(1.0, 0.92);
	c *= 1.0 - vignette * smoothstep(0.30, 0.78, length(q));
	c = lift + max(c, vec3(0.0)) * (1.0 - lift);                      // the darkest place is a dark blue or violet, never black
	// nothing burns out: above the knee the curve bends towards 0.97
	c = max(c, vec3(0.0));
	float room = 0.97 - knee;
	c = mix(c, knee + room * (1.0 - exp(-(c - knee) / room)), step(knee, c));
	if (s < 0.6) {
		float d = bayer4(floor(at)) - 0.5;
		c = mix(floor(c * levels + 0.5 + d * 0.7) / levels, c, s / 0.6);
	}
	COLOR = vec4(c, 1.0);
}
