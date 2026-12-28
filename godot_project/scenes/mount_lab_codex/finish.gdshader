shader_type canvas_item;
render_mode unshaded;
// One pass over the lab's own viewport. UI is drawn afterwards.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float rim = smoothstep(0.43,1.67,dot(p,p));
	vec3 c = texture(TEXTURE,UV).rgb;
	c = (c-0.45)*1.047 + 0.45;
	COLOR = vec4(mix(c, c*vec3(0.61,0.61,0.73)+vec3(0.012,0.012,0.04),rim),1.0);
}
