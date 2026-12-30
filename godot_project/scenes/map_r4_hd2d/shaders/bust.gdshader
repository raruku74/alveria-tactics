shader_type canvas_item;
// A portrait or a pixel figure: fades out at the foot and at the inner side, steps back while someone else speaks.
uniform float dim : hint_range(0.0, 1.0) = 0.0;
uniform float foot = 0.86;          // where the fade starts, 1 = no fade
uniform vec4 rim : source_color = vec4(1.0, 0.72, 0.42, 0.0);
uniform vec2 rim_dir = vec2(1.0, -0.6);
varying vec2 local;
varying vec4 tint;
uniform vec2 box = vec2(100.0);
void vertex() { tint = COLOR; local = VERTEX / max(box, vec2(1.0)); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float edge = c.a - texture(TEXTURE, UV + rim_dir * TEXTURE_PIXEL_SIZE * 5.0).a;
	c.rgb += rim.rgb * rim.a * clamp(edge, 0.0, 1.0);
	float grey = dot(c.rgb, vec3(0.30, 0.55, 0.15));
	c.rgb = mix(c.rgb, mix(vec3(grey), c.rgb, 0.55) * vec3(0.36, 0.40, 0.56), dim);
	c.a *= foot >= 1.0 ? 1.0 : 1.0 - smoothstep(foot, 1.0, local.y);
	COLOR = c * tint;       // COLOR already holds the picture here, so only the vertex colour is multiplied in
}
