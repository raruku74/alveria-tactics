shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The last pass: far blur, glow, film curve, colours of the hour. In: linear HDR. Out: what the screen shows.
uniform sampler2D world_tex : filter_linear, repeat_disable;
uniform sampler2D half_tex : filter_linear, repeat_disable;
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
uniform float low = 0.0;

void fragment() {
	vec4 m = texture(world_tex, UV);
	vec3 c = m.rgb;
	if (low < 0.5) {
		c = mix(c, texture(half_tex, UV).rgb, smoothstep(0.02, 0.28, 1.0 - m.a));
	}
	c += (texture(glow_a, UV).rgb * 0.30 + texture(glow_b, UV).rgb * 0.36 + texture(glow_c, UV).rgb * 0.40) * bloom;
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
