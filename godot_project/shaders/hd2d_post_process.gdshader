shader_type canvas_item;

// Alveria Tactics — Phase B HD-2D Screen-Space Post-Processor
// Ported & expanded from reference/hd2d-nano-banana-3-pipeline (hd2d_post.gdshader).
// 100% renderer-independent (identical visual output on gl_compatibility PC & Android Mobile).

uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform vec2 u_texel_size = vec2(0.00052083, 0.00092593);

// Master toggles
uniform bool u_post_enabled = true;
uniform bool u_low_spec = false;

// 1) Tilt-Shift Miniature DoF (Top & Bottom screen-space diorama blur; center focus band stays 100% sharp)
uniform float u_dof_strength : hint_range(0.0, 1.0) = 0.85;
uniform float u_dof_focus_center : hint_range(0.2, 0.8) = 0.56;
uniform float u_dof_focus_half_width : hint_range(0.05, 0.45) = 0.22;
uniform float u_dof_transition : hint_range(0.05, 0.40) = 0.22;
uniform float u_dof_blur_radius : hint_range(0.5, 10.0) = 5.4;

// 2) Warm HD-2D Bloom (Bright-extract + multi-ring glow; avoids blooming mid-tone stone walls)
uniform float u_bloom_strength : hint_range(0.0, 1.5) = 0.62;
uniform float u_bloom_threshold : hint_range(0.4, 1.0) = 0.86;
uniform float u_bloom_soft_knee : hint_range(0.05, 0.4) = 0.14;
uniform float u_bloom_warm_bias : hint_range(0.0, 1.0) = 0.65;
uniform float u_bloom_radius : hint_range(0.5, 4.0) = 1.65;

// 3) Vignette
uniform float u_vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float u_vignette_inner : hint_range(0.1, 0.9) = 0.40;
uniform float u_vignette_outer : hint_range(0.3, 1.4) = 0.92;
uniform vec3 u_vignette_color : source_color = vec3(0.025, 0.035, 0.075);

// 4) HD-2D Filmic Color Grading
uniform float u_exposure : hint_range(0.5, 1.6) = 0.99;
uniform float u_contrast : hint_range(0.7, 1.4) = 1.07;
uniform float u_saturation : hint_range(0.5, 1.5) = 1.04;
uniform vec3 u_shadow_tint : source_color = vec3(0.94, 0.96, 1.03);
uniform vec3 u_highlight_tint : source_color = vec3(1.04, 0.99, 0.91);
uniform float u_grade_strength : hint_range(0.0, 1.0) = 0.75;

vec3 bright_extract(vec2 uv) {
	vec3 c = texture(source_tex, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float hi = max(c.r, max(c.g, c.b));
	float metric = max(lum, hi * 0.92);
	float mask = smoothstep(u_bloom_threshold, u_bloom_threshold + u_bloom_soft_knee, metric);
	float warm = 1.0 + u_bloom_warm_bias * clamp(c.r - c.b, 0.0, 1.0);
	return c * mask * warm;
}

vec3 sample_bloom_high(vec2 uv) {
	// Resolution-independent bloom step normalized to 640x360 virtual grid (same feel on 1080p & 1440p)
	vec2 px = vec2(1.0 / 640.0, 1.0 / 360.0) * u_bloom_radius;
	vec3 acc = bright_extract(uv) * 0.20;
	acc += bright_extract(uv + vec2( 2.0,  0.0) * px) * 0.085;
	acc += bright_extract(uv + vec2(-2.0,  0.0) * px) * 0.085;
	acc += bright_extract(uv + vec2( 0.0,  2.0) * px) * 0.085;
	acc += bright_extract(uv + vec2( 0.0, -2.0) * px) * 0.085;
	acc += bright_extract(uv + vec2( 2.0,  2.0) * px) * 0.055;
	acc += bright_extract(uv + vec2(-2.0,  2.0) * px) * 0.055;
	acc += bright_extract(uv + vec2( 2.0, -2.0) * px) * 0.055;
	acc += bright_extract(uv + vec2(-2.0, -2.0) * px) * 0.055;
	acc += bright_extract(uv + vec2( 5.0,  0.0) * px) * 0.042;
	acc += bright_extract(uv + vec2(-5.0,  0.0) * px) * 0.042;
	acc += bright_extract(uv + vec2( 0.0,  5.0) * px) * 0.042;
	acc += bright_extract(uv + vec2( 0.0, -5.0) * px) * 0.042;
	acc += bright_extract(uv + vec2( 4.0,  4.0) * px) * 0.028;
	acc += bright_extract(uv + vec2(-4.0,  4.0) * px) * 0.028;
	acc += bright_extract(uv + vec2( 4.0, -4.0) * px) * 0.028;
	acc += bright_extract(uv + vec2(-4.0, -4.0) * px) * 0.028;
	return acc;
}

vec3 sample_bloom_low(vec2 uv) {
	// Ultra-lightweight 5-tap single-ring bloom for low-spec / mobile power-saving mode
	vec2 px = vec2(1.0 / 640.0, 1.0 / 360.0) * (u_bloom_radius * 2.4);
	vec3 acc = bright_extract(uv) * 0.36;
	acc += bright_extract(uv + vec2( px.x,  px.y)) * 0.16;
	acc += bright_extract(uv + vec2(-px.x,  px.y)) * 0.16;
	acc += bright_extract(uv + vec2( px.x, -px.y)) * 0.16;
	acc += bright_extract(uv + vec2(-px.x, -px.y)) * 0.16;
	return acc;
}

vec3 sample_tilt_shift(vec2 uv) {
	vec3 sharp = texture(source_tex, uv).rgb;
	if (u_dof_strength <= 0.005) {
		return sharp;
	}
	float dist_from_focus = max(0.0, abs(uv.y - u_dof_focus_center) - u_dof_focus_half_width);
	float blur_mask = smoothstep(0.0, max(0.001, u_dof_transition), dist_from_focus) * u_dof_strength;
	if (blur_mask < 0.015) {
		return sharp;
	}

	// Scale blur radius proportionally to 1080p reference height so 1080p & 1440p look identical
	vec2 px = u_texel_size * (u_dof_blur_radius * blur_mask);

	if (u_low_spec) {
		vec3 b_low = sharp * 0.28;
		b_low += texture(source_tex, clamp(uv + vec2( px.x,  px.y), vec2(0.0), vec2(1.0))).rgb * 0.18;
		b_low += texture(source_tex, clamp(uv + vec2(-px.x,  px.y), vec2(0.0), vec2(1.0))).rgb * 0.18;
		b_low += texture(source_tex, clamp(uv + vec2( px.x, -px.y), vec2(0.0), vec2(1.0))).rgb * 0.18;
		b_low += texture(source_tex, clamp(uv + vec2(-px.x, -px.y), vec2(0.0), vec2(1.0))).rgb * 0.18;
		return mix(sharp, b_low, blur_mask);
	}

	// 13-tap dual-ring diorama bokeh kernel (smooth miniature tilt-shift without boxy ghosting)
	vec3 b = sharp * 0.16;
	// Inner ring (radius 1.0)
	b += texture(source_tex, clamp(uv + vec2( px.x, 0.0), vec2(0.0), vec2(1.0))).rgb * 0.10;
	b += texture(source_tex, clamp(uv - vec2( px.x, 0.0), vec2(0.0), vec2(1.0))).rgb * 0.10;
	b += texture(source_tex, clamp(uv + vec2(0.0,  px.y), vec2(0.0), vec2(1.0))).rgb * 0.10;
	b += texture(source_tex, clamp(uv - vec2(0.0,  px.y), vec2(0.0), vec2(1.0))).rgb * 0.10;
	b += texture(source_tex, clamp(uv + vec2( px.x,  px.y) * 0.72, vec2(0.0), vec2(1.0))).rgb * 0.07;
	b += texture(source_tex, clamp(uv + vec2(-px.x,  px.y) * 0.72, vec2(0.0), vec2(1.0))).rgb * 0.07;
	b += texture(source_tex, clamp(uv + vec2( px.x, -px.y) * 0.72, vec2(0.0), vec2(1.0))).rgb * 0.07;
	b += texture(source_tex, clamp(uv + vec2(-px.x, -px.y) * 0.72, vec2(0.0), vec2(1.0))).rgb * 0.07;
	// Outer ring (radius 1.85)
	vec2 px2 = px * 1.85;
	b += texture(source_tex, clamp(uv + vec2( px2.x,  px2.y * 0.45), vec2(0.0), vec2(1.0))).rgb * 0.04;
	b += texture(source_tex, clamp(uv + vec2(-px2.x,  px2.y * 0.45), vec2(0.0), vec2(1.0))).rgb * 0.04;
	b += texture(source_tex, clamp(uv + vec2( px2.x * 0.45, -px2.y), vec2(0.0), vec2(1.0))).rgb * 0.04;
	b += texture(source_tex, clamp(uv + vec2(-px2.x * 0.45, -px2.y), vec2(0.0), vec2(1.0))).rgb * 0.04;
	return mix(sharp, b, blur_mask);
}

vec3 apply_color_grade(vec3 col) {
	if (u_grade_strength <= 0.005) {
		return col;
	}
	vec3 g = col * u_exposure;
	// Contrast around filmic mid-gray (0.45)
	g = (g - vec3(0.45)) * u_contrast + vec3(0.45);
	g = max(g, vec3(0.0));
	// Saturation
	float lum = dot(g, vec3(0.299, 0.587, 0.114));
	g = mix(vec3(lum), g, u_saturation);
	// Split toning: cool shadows, warm lantern-lit highlights
	float hl_w = smoothstep(0.22, 0.80, lum);
	vec3 split_tint = mix(u_shadow_tint, u_highlight_tint, hl_w);
	g *= split_tint;
	return mix(col, clamp(g, 0.0, 1.0), u_grade_strength);
}

void fragment() {
	vec2 uv = UV;
	if (!u_post_enabled) {
		COLOR = vec4(texture(source_tex, uv).rgb, 1.0);
	} else {
		vec3 col = sample_tilt_shift(uv);

		if (u_bloom_strength > 0.005) {
			vec3 bloom = u_low_spec ? sample_bloom_low(uv) : sample_bloom_high(uv);
			col += bloom * u_bloom_strength;
		}

		col = apply_color_grade(col);

		if (u_vignette_strength > 0.005) {
			float dist = length((uv - vec2(0.5)) * vec2(1.0, 0.90));
			float vig = smoothstep(u_vignette_inner, u_vignette_outer, dist);
			col = mix(col, u_vignette_color, vig * u_vignette_strength);
		}

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
