shader_type canvas_item;
render_mode unshaded;

// Alveria Tactics — HD-2D compositor.
//   crisp low-res world (premultiplied alpha)  ->  over soft HD backdrop
//   -> HD bloom + lamp glow -> grade -> vignette
// Depth of field: the far distance is soft because the backdrop lives on its own layer (so gate
// battlements stay razor sharp in front of it); the only screen-space blur is the bottom lip.

uniform sampler2D source_tex : filter_linear, repeat_disable;
uniform sampler2D backdrop_tex : filter_linear, repeat_disable;
uniform sampler2D bloom_tex : filter_linear, repeat_disable;
uniform vec2 u_source_size = vec2(480.0, 270.0);
uniform vec2 u_source_uv_scale = vec2(1.0); // crops the partial pixel when the window is not divisible
uniform bool u_pixel_grid = true;

uniform bool u_post_enabled = true;
uniform bool u_low_spec = false;
uniform bool u_has_backdrop = false;
uniform vec3 u_clear_color = vec3(0.05, 0.06, 0.13);

// 1) Depth of field
uniform float u_dof_strength = 0.8;
uniform float u_dof_backdrop_blur = 1.6;  // backdrop texels
uniform float u_dof_bottom_start = 0.92;
uniform float u_dof_bottom_radius = 5.0;  // 1080p pixels
uniform float u_dof_top_end = 0.0;        // 0 = off; tilt-shift band at the top of the frame
uniform float u_dof_top_radius = 4.0;
uniform vec2 u_scroll = vec2(0.0);        // sub-pixel camera remainder in world pixels (pixel-snapped camera)

// Foreground frame layer (already blurred, premultiplied alpha)
uniform sampler2D foreground_tex : filter_linear, repeat_disable, hint_default_transparent;
uniform float u_foreground_opacity = 0.0;

// Evening light shafts from an off-screen sun
uniform float u_shaft_strength = 0.0;
uniform vec2 u_shaft_origin = vec2(-0.15, -0.35);
uniform vec3 u_shaft_color = vec3(1.0, 0.62, 0.40);

// 2) Bloom + lamp glow
uniform float u_bloom_strength = 0.55;
uniform int u_glow_count = 0;
uniform vec4 u_glow_pos[10];   // xy = screen UV, z = radius (screen heights), w = energy
uniform vec3 u_glow_color[10];
uniform float u_aspect = 1.7778;

// 3) Vignette
uniform float u_vignette_strength = 0.3;
uniform float u_vignette_inner = 0.45;
uniform float u_vignette_outer = 0.95;
uniform vec3 u_vignette_color = vec3(0.03, 0.03, 0.08);

// 4) Grade
uniform float u_grade_strength = 1.0;
uniform float u_exposure = 1.0;
uniform float u_contrast = 1.05;
uniform float u_saturation = 1.05;
uniform vec3 u_shadow_tint = vec3(0.96, 0.96, 1.04);
uniform vec3 u_highlight_tint = vec3(1.04, 1.0, 0.94);
uniform float u_color_levels = 28.0; // 0 = off; gentle palette reduction with a 4x4 ordered dither
uniform float u_dither = 0.20;

vec4 world_sharp(vec2 uv) {
	vec2 suv = uv * u_source_uv_scale + u_scroll / u_source_size;
	if (!u_pixel_grid) {
		return texture(source_tex, suv);
	}
	vec2 tc = suv * u_source_size - 0.5;
	vec2 i = floor(tc);
	vec2 w = clamp((tc - i - 0.5) / max(fwidth(tc), vec2(0.001)) + 0.5, 0.0, 1.0);
	return texture(source_tex, (i + w + 0.5) / u_source_size);
}

vec4 world_blur(vec2 uv, float radius) {
	vec2 px = vec2(1.0 / (1080.0 * u_aspect), 1.0 / 1080.0) * radius;
	vec4 acc = vec4(0.0);
	int taps = u_low_spec ? 6 : 12;
	for (int i = 0; i < taps; i++) {
		float a = float(i) * 2.399963;
		float r = sqrt((float(i) + 0.5) / float(taps));
		acc += texture(source_tex, clamp(uv + vec2(cos(a), sin(a)) * r * px, vec2(0.0), vec2(1.0)) * u_source_uv_scale + u_scroll / u_source_size);
	}
	return acc / float(taps);
}

vec3 backdrop(vec2 uv) {
	if (!u_has_backdrop) {
		return u_clear_color;
	}
	vec2 px = u_dof_backdrop_blur * u_dof_strength / vec2(textureSize(backdrop_tex, 0));
	vec3 acc = texture(backdrop_tex, uv).rgb * 0.28;
	acc += texture(backdrop_tex, uv + px * vec2(1.0, 0.5)).rgb * 0.18;
	acc += texture(backdrop_tex, uv + px * vec2(-0.5, 1.0)).rgb * 0.18;
	acc += texture(backdrop_tex, uv + px * vec2(-1.0, -0.5)).rgb * 0.18;
	acc += texture(backdrop_tex, uv + px * vec2(0.5, -1.0)).rgb * 0.18;
	return acc;
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int x = q.x ^ q.y;
	int v = ((x & 1) << 3) | ((q.y & 1) << 2) | ((x & 2)) | ((q.y & 2) >> 1);
	return (float(v) + 0.5) / 16.0 - 0.5;
}

vec3 grade(vec3 c) {
	vec3 g = c * u_exposure;
	g = max((g - 0.42) * u_contrast + 0.42, vec3(0.0));
	float lum = dot(g, vec3(0.299, 0.587, 0.114));
	g = mix(vec3(lum), g, u_saturation);
	g *= mix(u_shadow_tint, u_highlight_tint, smoothstep(0.18, 0.75, lum));
	return mix(c, g, u_grade_strength);
}

void fragment() {
	vec2 uv = UV;
	vec4 w = world_sharp(uv);
	if (!u_post_enabled) {
		COLOR = vec4(w.rgb + u_clear_color * (1.0 - w.a), 1.0);
	} else {
		if (u_pixel_grid && u_color_levels > 1.0) {
			float d = bayer4(floor(uv * u_source_uv_scale * u_source_size + u_scroll)) * u_dither;
			w.rgb = floor(w.rgb * u_color_levels + 0.5 + d) / u_color_levels;
		}
		float lip = smoothstep(u_dof_bottom_start, 1.0, uv.y) * u_dof_strength;
		if (lip > 0.01) {
			w = mix(w, world_blur(uv, u_dof_bottom_radius * lip), smoothstep(0.0, 0.35, lip));
		}
		float crest = (1.0 - smoothstep(0.0, max(u_dof_top_end, 0.001), uv.y)) * u_dof_strength * step(0.001, u_dof_top_end);
		if (crest > 0.01) {
			w = mix(w, world_blur(uv, u_dof_top_radius * crest), smoothstep(0.0, 0.35, crest));
		}
		vec3 col = w.rgb + backdrop(uv) * (1.0 - clamp(w.a, 0.0, 1.0));

		vec3 light = texture(bloom_tex, uv).rgb * u_bloom_strength;
		for (int i = 0; i < u_glow_count; i++) {
			vec2 d = (uv - u_glow_pos[i].xy) * vec2(u_aspect, 1.0) / max(u_glow_pos[i].z, 0.001);
			float r2 = dot(d, d);
			light += u_glow_color[i] * u_glow_pos[i].w * (exp(-r2 * 14.0) * 0.45 + exp(-r2 * 2.6) * 0.20);
		}
		if (u_shaft_strength > 0.0) {
			vec2 sd = (uv - u_shaft_origin) * vec2(u_aspect, 1.0);
			float ang = atan(sd.y, sd.x);
			float ray = sin(ang * 31.0 + TIME * 0.05) * 0.5 + sin(ang * 53.0 - TIME * 0.035 + 1.3) * 0.32 + sin(ang * 97.0 + 0.7) * 0.18;
			ray = smoothstep(-0.10, 0.85, ray) * (1.0 - smoothstep(0.55, 1.75, length(sd)));
			light += u_shaft_color * ray * u_shaft_strength;
		}
		col = 1.0 - (1.0 - clamp(col, 0.0, 1.0)) * exp(-light); // screen-style add: glow can never clip to flat white

		if (u_foreground_opacity > 0.0) {
			vec4 fg = texture(foreground_tex, uv) * u_foreground_opacity;
			col = fg.rgb + col * (1.0 - fg.a);
		}

		col = grade(col);
		float vig = smoothstep(u_vignette_inner, u_vignette_outer, length((uv - 0.5) * vec2(1.0, 0.9)));
		col = mix(col, u_vignette_color, vig * u_vignette_strength);
		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
