shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

// Alveria Tactics — stepped pixel flame (Y-billboard, opaque cutout, 12 fps like a hand-animated sprite).

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec2 grid = vec2(20.0, 28.0);
uniform float energy = 1.0;

void vertex() {
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 fwd = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = (floor(UV * grid) + 0.5) / grid;
	float t = floor(TIME * 12.0) / 12.0;
	float h = 1.0 - uv.y;
	float n = texture(noise_tex, vec2(uv.x * 0.55, uv.y * 0.45 + t * 0.85)).r;
	float sway = (texture(noise_tex, vec2(t * 0.21, uv.y * 0.3)).r - 0.5) * 0.35 * h;
	float width = mix(0.46, 0.04, pow(h, 0.85));
	float body = 1.0 - abs(uv.x - 0.5 + sway) / width;
	float heat = body - (1.0 - n) * (0.25 + h * 1.25) + 0.30;
	if (heat < 0.12) {
		discard;
	}
	vec3 col = vec3(0.86, 0.20, 0.06);
	col = mix(col, vec3(1.0, 0.48, 0.10), step(0.30, heat));
	col = mix(col, vec3(1.0, 0.80, 0.34), step(0.52, heat));
	col = mix(col, vec3(1.0, 0.96, 0.78), step(0.78, heat));
	ALBEDO = col * energy;
}
