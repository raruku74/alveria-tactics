shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// The shape of a wagon behind a house. Every pixel is drawn once: the stencil closes it. loud: see actor_hidden.gdshader; the dark outline
// comes from wagon_hull.gdshader.

uniform vec4 tone : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform float loud = 0.0;

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0) {
		discard;
	}
	float rim = smoothstep(0.35, 0.85, 1.0 - clamp(abs(dot(normalize(VIEW), normalize(NORMAL))), 0.0, 1.0));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dark = COLOR.g < 0.34 ? 0.62 : 1.0;                 // iron and timber below the canvas
	vec3 bright = tone.rgb * dark * (n.y > 0.55 ? 1.45 : (n.x + n.z > 0.5 ? 1.05 : 0.62));
	ALBEDO = mix(tone.rgb * mix(0.40, 1.1, rim), mix(bright, mix(tone.rgb, vec3(1.0), 0.30) * 1.7, rim * 0.6), loud);
	ALPHA = tone.a * mix(mix(0.53, 0.85, rim), 0.97, loud);
}
