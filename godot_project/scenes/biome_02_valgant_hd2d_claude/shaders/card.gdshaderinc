// The sprite as an upright card that turns round its foot only: it stands on the tile like a body, one texel = tall metres.
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float cells = 14.0;
uniform vec2 cell_px = vec2(128.0, 64.0);
uniform float frame = 0.0;
uniform float flip = 0.0;
uniform float tall = 0.0185;
uniform float foot = 60.0;
varying vec3 v_foot;
varying vec2 v_cell;       // texels inside the cell

vec4 at(vec2 c) {
	if (c.x < 0.0 || c.y < 0.0 || c.x >= cell_px.x || c.y >= cell_px.y) {
		return vec4(0.0);
	}
	return textureLod(sheet, (c + vec2(frame * cell_px.x, 0.0)) / vec2(cells * cell_px.x, cell_px.y), 0.0);
}

float solid(vec2 c) { return step(0.5, at(floor(c) + 0.5).a); }

vec3 stand(vec3 v, mat4 model, mat4 inv_view, out vec2 cell) {
	vec2 c = vec2(v.x + 0.5, 0.5 - v.y) * cell_px;
	cell = vec2(flip > 0.5 ? cell_px.x - c.x : c.x, c.y);
	vec3 o = model[3].xyz;
	vec3 r = normalize(vec3(inv_view[0].x, 0.0, inv_view[0].z));
	float lean = length(inv_view[2].xz);                    // cosine of the pitch: keeps the drawn proportions under a tilted camera
	return o + r * (c.x - cell_px.x * 0.5) * tall * lean + vec3(0.0, (foot - c.y) * tall, 0.0);
}
