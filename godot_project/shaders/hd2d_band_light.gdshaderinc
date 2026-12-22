// Alveria Tactics — shared 3-step "pixel art ramp" lighting for every world surface.
// Include AFTER shader_type/render_mode. Works per-light in gl_compatibility and mobile.

group_uniforms band_light;
uniform float band_softness : hint_range(0.005, 0.5) = 0.035;
uniform float light_knee : hint_range(0.0, 2.0) = 0.55; // compresses near-lamp hot spots (no white-out)
group_uniforms;

float band3(float ndl) {
	return 0.10
		+ 0.38 * smoothstep(0.10 - band_softness, 0.10 + band_softness, ndl)
		+ 0.52 * smoothstep(0.52 - band_softness, 0.52 + band_softness, ndl);
}

void light() {
	float att = ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) {
		att = att / (1.0 + att * light_knee);
	}
	DIFFUSE_LIGHT += band3(dot(NORMAL, LIGHT)) * att * LIGHT_COLOR / PI;
}
