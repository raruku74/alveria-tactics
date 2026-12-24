shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Stained glass seen from the nave, with the evening sun behind it.

uniform sampler2D glass_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec2 glass_size = vec2(17.0, 11.0);
uniform vec3 dusk = vec3(1.0);
uniform vec3 sun_dir;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 g = texture(glass_tex, vec2(v_pos.x / glass_size.x, 1.0 - v_pos.y / glass_size.y));
	if (g.a < 0.5) {
		discard;
	}
	vec3 eye = normalize(v_pos - CAMERA_POSITION_WORLD);
	float sun = pow(max(dot(eye, -sun_dir), 0.0), 3.0);
	ALBEDO = g.rgb * (0.80 + 0.70 * sun) * mix(vec3(1.0), dusk, 0.55);
}
