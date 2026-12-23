shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Alveria Tactics — tactical tiles draped over the real surfaces (stair treads, ladder face, wall tops).
// 32 texels per tile, so one overlay pixel is about one world pixel in the battle view.
// COLOR.rgba = 1 where the north / east / south / west neighbour is NOT part of the same area.

uniform vec4 color : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform vec4 accent : source_color = vec4(0.8, 0.95, 1.0, 1.0);
uniform int style = 0;      // 0 area, 1 diagonal stripes, 2 pulsing alarm, 3 corner brackets, 4 path ribbon
uniform float fill = 0.30;
const float GRID = 32.0;

void fragment() {
	vec3 col = color.rgb;
	float a = 0.0;
	if (style == 4) {
		float side = abs(UV.y - 0.5) * 2.0;
		float dash = step(fract(UV.x * 2.0 - TIME * 0.9), 0.62);
		col = mix(color.rgb, accent.rgb, dash * step(side, 0.45));
		a = side > 0.72 ? 0.85 : 1.0;
		col = side > 0.72 ? color.rgb * 0.22 : col;
	} else {
		vec2 g = floor(clamp(UV, 0.0, 0.9999) * GRID);
		vec2 h = GRID - 1.0 - g;
		vec4 d = vec4(g.y, h.x, h.y, g.x);                // texels to north, east, south, west
		vec4 open_d = mix(vec4(99.0), d, step(0.5, COLOR));
		float rim = min(min(open_d.x, open_d.y), min(open_d.z, open_d.w));
		float any = min(min(d.x, d.y), min(d.z, d.w));
		float checker = mod(g.x + g.y, 2.0);
		if (style == 0) {
			a = fill * (0.80 + 0.40 * checker);
			a += 0.14 * step(any, 0.5);                    // faint tile grid
			a += 0.22 * step(rim, 4.5) * checker;          // dithered inner glow of the area
			if (rim < 1.5) {
				a = 0.95;
				col = accent.rgb;
			}
		} else if (style == 1) {
			float band = mod(g.x + g.y, 8.0);
			a = band < 3.0 ? 0.62 : 0.10;
			if (rim < 1.5) {
				a = 0.90;
				col = accent.rgb;
			}
		} else if (style == 2) {
			float beat = floor((0.5 + 0.5 * sin(TIME * 5.0)) * 4.0) / 4.0;
			a = 0.22 + 0.26 * beat;
			float ring = floor(1.0 + beat * 2.0);
			if (any >= ring && any < ring + 2.5) {
				a = 0.95;
				col = mix(color.rgb, accent.rgb, 0.25 + 0.75 * beat);
			}
			if (abs(g.x - g.y) < 1.5 || abs(g.x - h.y) < 1.5) {
				a = max(a, 0.34 + 0.30 * beat);
			}
		} else {
			float beat = floor((0.5 + 0.5 * sin(TIME * 4.0)) * 3.0) * 0.5;
			vec2 e = min(g, h);
			float m = min(e.x, e.y);
			float mx = max(e.x, e.y);
			a = step(1.0 + beat, m) * step(m, 3.0 + beat) * step(mx, 11.0 + beat);
			col = mix(color.rgb, accent.rgb, step(m, 1.6 + beat));
			a = max(a, fill * checker);
		}
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * color.a;
}
