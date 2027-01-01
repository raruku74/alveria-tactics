shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// 体力の輪: how much life a figure has left, as an open ring round its feet. It is drawn in front of walls, roofs and crowns, only the
// figure itself covers it.
uniform vec4 tone = vec4(0.4, 0.8, 1.0, 1.0);
uniform float hp = 1.0;
uniform float show = 0.0;
uniform float exposure = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float w = max(fwidth(r), 0.004);
	float turn = atan(p.x, p.y) / 6.2831853 + 0.5;                     // 0 at the back, round to 1
	float along = clamp((turn - 0.13) / 0.74, -1.0, 2.0);              // open at the back, where the figure stands
	float in_ = smoothstep(0.0, 0.015, along) * smoothstep(1.0, 0.985, along);
	float track = smoothstep(0.70 - w, 0.70 + w, r) * (1.0 - smoothstep(0.97 - w, 0.97 + w, r)) * in_;
	float bar = smoothstep(0.76 - w, 0.76 + w, r) * (1.0 - smoothstep(0.91 - w, 0.91 + w, r)) * in_ * step(along, hp);
	ALBEDO = mix(vec3(0.006, 0.012, 0.012), tone.rgb * tone.rgb * 1.35, bar) / exposure;
	ALPHA = max(track * 0.62, bar) * show;
}
