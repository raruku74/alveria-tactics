shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1; // smoke is not a wall: keeps hd2d_sprite_hidden's outline off units behind it

// Broken pieces. Real tumbling geometry: every turn moves a facet through the same ink ramp as the crystal.

#include "res://scripts/vfx_claude/paint.gdshaderinc"
#include "res://scripts/vfx_claude/flecks.gdshaderinc"

uniform float floor_y = 0.0;
uniform vec3 inks[5];

varying vec3 v_pos;
varying flat float v_tone;
varying flat float v_k;

void vertex() {
	Fleck f = unpack_fleck(MODEL_MATRIX, clock, floor_y + 0.02);
	float turn = f.age * (5.0 + 13.0 * f.rnd) * (1.0 - 0.45 * f.k) + f.rnd * 50.0;
	vec3 ax = normalize(vec3(fract(f.rnd * 13.7) - 0.5, fract(f.rnd * 5.3) - 0.5, fract(f.rnd * 29.1) - 0.4));
	vec3 p = VERTEX * f.size * fleck_alive(f) * (1.0 - smoothstep(0.72, 1.0, f.k));
	p = p * cos(turn) + cross(ax, p) * sin(turn) + ax * dot(ax, p) * (1.0 - cos(turn));
	v_pos = (VIEW_MATRIX * vec4(f.pos + p, 1.0)).xyz;
	VERTEX = v_pos;
	v_tone = COLOR.r;
	v_k = f.k;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(v_pos), dFdy(v_pos)));
	n *= sign(n.z);
	float l = dot(n, normalize(vec3(-0.45, 0.62, 0.55))) * 0.75 + 0.18 + (v_tone - 0.5) * 0.35;
	int i = l > 0.86 ? 4 : (l > 0.62 ? 3 : (l > 0.40 ? 2 : (l > 0.20 ? 1 : 0)));
	ALBEDO = paint(inks[i]);
}
