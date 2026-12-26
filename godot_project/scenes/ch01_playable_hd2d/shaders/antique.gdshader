shader_type canvas_item;
// The Alveria world map as an old chart: quiet colours, vellum, ink along coasts and ridges, folds, dark rims.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 view = vec4(0.0, 0.0, 1.0, 1.0);          // the part of the map on screen: origin, size
uniform vec2 screen = vec2(1920.0, 1080.0);
uniform float saturation = 0.50;
uniform float contrast = 0.92;
uniform float vellum : hint_range(0.0, 1.0) = 0.46;
uniform float sepia : hint_range(0.0, 1.0) = 0.14;
uniform float vignette : hint_range(0.0, 1.0) = 0.62;
uniform float ink : hint_range(0.0, 1.0) = 0.62;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;      // the map develops out of blank vellum
float lum(vec3 c) { return dot(c, vec3(0.30, 0.55, 0.15)); }
void fragment() {
	vec2 uv = view.xy + UV * view.zw;
	vec2 px = UV * screen;
	vec2 paper = uv * vec2(16.0, 9.0);                   // vellum is glued to the map, not to the glass
	float n1 = texture(noise_tex, paper * 0.11).r;
	float n2 = texture(noise_tex, paper * 0.43 + 0.37).r;
	float n3 = texture(noise_tex, paper * 1.7 + 0.11).r;
	vec2 wob = (vec2(n2, texture(noise_tex, paper * 0.43 + 0.71).r) - 0.5) * 0.0022;
	vec3 c = texture(TEXTURE, uv + wob).rgb;
	vec2 e = vec2(1.0 / 1024.0, 1.0 / 576.0);
	float l = lum(c);
	float gx = lum(texture(TEXTURE, uv + wob + vec2(e.x, 0.0)).rgb) - lum(texture(TEXTURE, uv + wob - vec2(e.x, 0.0)).rgb);
	float gy = lum(texture(TEXTURE, uv + wob + vec2(0.0, e.y)).rgb) - lum(texture(TEXTURE, uv + wob - vec2(0.0, e.y)).rgb);
	float line = smoothstep(0.10, 0.46, length(vec2(gx, gy)));
	float sea = smoothstep(0.03, 0.20, c.b - max(c.r, c.g * 0.92));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	vec3 sheet = mix(vec3(0.80, 0.69, 0.49), vec3(0.92, 0.83, 0.64), n1 * 0.7 + n2 * 0.3);
	vec3 water = mix(vec3(0.43, 0.45, 0.42), vec3(0.62, 0.60, 0.51), n1) * (0.93 + 0.10 * n2);
	float wave = smoothstep(0.86, 1.0, sin((uv.y * 576.0 + sin(uv.x * 60.0) * 1.6 + n2 * 9.0) * 0.72)) * smoothstep(0.45, 0.62, n1 + n3 * 0.25);
	water = mix(water, vec3(0.27, 0.30, 0.31), wave * 0.38);
	vec3 land = mix(c * sheet * 1.55, c, 0.30);
	vec3 col = mix(mix(land, sheet * (0.55 + 0.6 * l), vellum * 0.55), water, sea * 0.92);
	col = mix(col, vec3(0.20, 0.12, 0.07), line * ink * (1.0 - sea * 0.55));
	col = mix(col, vec3(lum(col)) * vec3(1.16, 0.97, 0.70), sepia);
	col *= 0.90 + 0.16 * n3;
	float stain = smoothstep(0.60, 0.80, n1 * 0.7 + n2 * 0.35);
	col *= 1.0 - 0.14 * stain;
	vec2 f = abs(fract(uv * vec2(4.0, 2.0)) - 0.5) * 2.0;  // folds
	float crease = smoothstep(0.988, 1.0, 1.0 - f.x) + smoothstep(0.980, 1.0, 1.0 - f.y);
	col *= 1.0 - 0.13 * clamp(crease, 0.0, 1.0) * (0.5 + n2);
	float wait = smoothstep(reveal * 1.5 - 0.35, reveal * 1.5, n1 * 0.55 + length(UV - 0.5) * 0.62);
	col = mix(col, sheet * 0.80, reveal >= 1.0 ? 0.0 : wait);
	vec2 v = abs(UV - 0.5) * 2.0;
	float rim = pow(max(v.x, 0.0), 5.0) + pow(max(v.y, 0.0), 5.0) + dot(v, v) * 0.18;
	col = mix(col, col * vec3(0.30, 0.20, 0.15), clamp(rim * vignette, 0.0, 0.92));
	COLOR = vec4(col, 1.0);
}
