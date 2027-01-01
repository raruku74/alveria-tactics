// What the leaf sheet shows, for plumes and flags: 16 x 16 cells of 64 pixels, see ART in tools/trees.py.
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(1.0e6, 1.0e6, 1.0, 1.0);
const float CELL = 0.0625;

// Baked light of the ground at a place: sky, noon bounce, lamps, evening bounce.
vec4 light_here(vec2 p) {
	vec2 q = (p - floor_rect.xy) / floor_rect.zw;
	vec2 e = min(q, 1.0 - q);
	return mix(vec4(0.92, 0.10, 0.0, 0.10), open_light(textureLod(floorlight_tex, q, 0.0)), clamp(min(e.x, e.y) * 20.0, 0.0, 1.0));
}
