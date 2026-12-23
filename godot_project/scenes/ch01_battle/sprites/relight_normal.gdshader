shader_type canvas_item;
render_mode unshaded;

// Rounded relight normals for a row of 64 px cells: the slope of the blurred silhouette plus a little of the
// drawing's own light. Same recipe as elias_normals() in generate_battle_sprites.py, evaluated once per sheet.

const float CELL = 64.0;

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * size);
	float first = floor(p.x / CELL) * CELL;
	vec2 slope = vec2(0.0);
	float wide = 0.0;
	float fine = 0.0;
	vec2 fine_slope = vec2(0.0);
	for (int y = -7; y <= 7; y++) {
		for (int x = -7; x <= 7; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 q = p + o;
			float r2 = dot(o, o);
			float w = exp(-r2 / 18.0);  // sigma 3
			float f = exp(-r2 / 2.0);   // sigma 1
			wide += w;
			fine += f;
			if (q.x < first || q.x >= first + CELL || q.y < 0.0 || q.y >= size.y) {
				continue;
			}
			vec4 c = texelFetch(TEXTURE, ivec2(q), 0);
			float a = step(0.5, c.a);
			slope += a * w * o / 9.0;
			fine_slope += a * dot(c.rgb, vec3(0.3333)) * f * o;
		}
	}
	vec2 g = slope / wide * 7.0 + fine_slope / fine * 1.3;
	vec3 n = normalize(vec3(-g.x, g.y, 0.9));
	COLOR = vec4(n * 0.5 + 0.5, 1.0);
}
