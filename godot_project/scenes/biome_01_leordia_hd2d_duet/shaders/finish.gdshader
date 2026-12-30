shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The last pass: glow, film curve, colours of the hour, and smooth edges where the renderer itself may
// not smooth them (on phones MSAA stays off). It reads the picture of the 3D viewport as an ordinary texture, never the screen.
uniform sampler2D world_tex : filter_linear, repeat_disable;
uniform sampler2D glow_a : filter_linear, repeat_disable;
uniform sampler2D glow_b : filter_linear, repeat_disable;
uniform sampler2D glow_c : filter_linear, repeat_disable;
uniform float exposure = 1.0;
uniform float saturation = 1.08;
uniform float contrast = 1.05;
uniform vec3 shadow_tint = vec3(1.0);
uniform vec3 light_tint = vec3(1.0);
uniform vec3 lift = vec3(0.0);
uniform float vignette = 0.2;
uniform float bloom = 0.6;
uniform float smooth_edges = 0.0;            // 1: a cheap edge filter in place of MSAA

float bright(vec3 c) {
	return sqrt(dot(c / (1.0 + c), vec3(0.30, 0.59, 0.11)));
}

vec3 world(vec2 uv) {
	if (smooth_edges < 0.5) {
		return texture(world_tex, uv).rgb;
	}
	vec2 px = 1.0 / vec2(textureSize(world_tex, 0));
	vec3 m = texture(world_tex, uv).rgb;
	float l = bright(m);
	float nw = bright(texture(world_tex, uv + vec2(-0.5, -0.5) * px).rgb), ne = bright(texture(world_tex, uv + vec2(0.5, -0.5) * px).rgb);
	float sw = bright(texture(world_tex, uv + vec2(-0.5, 0.5) * px).rgb), se = bright(texture(world_tex, uv + vec2(0.5, 0.5) * px).rgb);
	float lo = min(l, min(min(nw, ne), min(sw, se))), hi = max(l, max(max(nw, ne), max(sw, se)));
	if (hi - lo < max(0.035, hi * 0.10)) {
		return m;
	}
	vec2 dir = vec2(-((nw + ne) - (sw + se)), (nw + sw) - (ne + se));
	float cut = 1.0 / (min(abs(dir.x), abs(dir.y)) + max((nw + ne + sw + se) * 0.03, 0.008));
	dir = clamp(dir * cut, vec2(-6.0), vec2(6.0)) * px;
	vec3 a = 0.5 * (texture(world_tex, uv + dir * (1.0 / 3.0 - 0.5)).rgb + texture(world_tex, uv + dir * (2.0 / 3.0 - 0.5)).rgb);
	vec3 b = a * 0.5 + 0.25 * (texture(world_tex, uv - dir * 0.5).rgb + texture(world_tex, uv + dir * 0.5).rgb);
	float lb = bright(b);
	return lb < lo || lb > hi ? a : b;
}

void fragment() {
	vec2 uv = UV;
	vec3 c = world(uv);
	c += (texture(glow_a, uv).rgb * 0.30 + texture(glow_b, uv).rgb * 0.36 + texture(glow_c, uv).rgb * 0.40) * bloom;
	c *= exposure;
	c = 0.18 * pow(max(c, vec3(0.0)) / 0.18, vec3(contrast));
	c = c / pow(1.0 + pow(c, vec3(1.9)), vec3(1.0 / 1.9));                    // nothing burns out: the curve bends towards white
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = max(mix(vec3(l), c, saturation), vec3(0.0));
	c *= mix(shadow_tint, light_tint, smoothstep(0.01, 0.42, l));
	c = lift + c * (1.0 - lift);
	vec2 q = (UV - 0.5) * vec2(1.0, 0.92);
	c *= 1.0 - vignette * smoothstep(0.34, 0.80, length(q));
	c = mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0001)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(c + n / 255.0, 1.0);
}
