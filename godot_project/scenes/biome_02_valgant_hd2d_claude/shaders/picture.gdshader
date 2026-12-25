shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The world at full resolution, its glow, and the grade of the hour. No blur, no outline, no reduction.
uniform sampler2D world_tex : filter_linear, repeat_disable;
uniform sampler2D glow_a : filter_linear, repeat_disable;
uniform sampler2D glow_b : filter_linear, repeat_disable;
uniform sampler2D glow_c : filter_linear, repeat_disable;
uniform float exposure = 1.0;
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float vignette = 0.2;
uniform float bloom = 0.5;
uniform vec4 shadow_tint = vec4(1.0);
uniform vec4 light_tint = vec4(1.0);
uniform float low = 0.0;

void fragment() {
	vec3 c = texture(world_tex, UV).rgb;
	if (low < 0.5) {                                        // a breath of sharpness against the softness of filtering
		vec2 px = 1.0 / vec2(textureSize(world_tex, 0));
		vec3 n = texture(world_tex, UV + vec2(px.x, 0.0)).rgb + texture(world_tex, UV - vec2(px.x, 0.0)).rgb + texture(world_tex, UV + vec2(0.0, px.y)).rgb + texture(world_tex, UV - vec2(0.0, px.y)).rgb;
		c = max(c + clamp((c - n * 0.25) * 0.16, vec3(-0.03), vec3(0.03)), vec3(0.0));
	}
	c = pow(c, vec3(2.2));
	vec3 g = pow(texture(glow_a, UV).rgb, vec3(2.0)) * 0.40 + pow(texture(glow_b, UV).rgb, vec3(2.0)) * 0.55 + pow(texture(glow_c, UV).rgb, vec3(2.0)) * 0.75;
	c = (c + g * bloom * (1.0 - c * 0.6)) * exposure;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = max(mix(vec3(l), c, saturation), vec3(0.0));
	c *= mix(shadow_tint.rgb, light_tint.rgb, smoothstep(0.02, 0.50, l));
	c = pow(c, vec3(1.0 / 2.2));
	vec3 s = c * c * (3.0 - 2.0 * c);
	c = mix(c, s, contrast);
	vec2 q = (UV - 0.5) * vec2(1.0, 0.86);
	c *= 1.0 - vignette * smoothstep(0.28, 0.78, length(q)) ;
	c += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
	COLOR = vec4(c, 1.0);
}
