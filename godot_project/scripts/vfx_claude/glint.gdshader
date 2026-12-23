shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Small bright things. Fast ones are drawn as streaks along their flight, slow ones as single pixels that
// twinkle into a tiny cross. Used for sparks, diamond dust and slivers of silver.

#include "res://scripts/vfx_claude/paint.gdshaderinc"
#include "res://scripts/vfx_claude/flecks.gdshaderinc"

uniform vec3 hot = vec3(1.0);
uniform vec3 cool = vec3(0.45, 0.80, 1.0);
uniform vec3 ember = vec3(0.12, 0.30, 0.62);
uniform float stretch = 0.05;     // seconds of flight drawn as a streak
uniform float twinkle = 0.0;      // 1 = blinks, for dust
uniform float wander = 0.0;       // sideways drift in metres
uniform float floor_y = 0.0;
uniform vec4 lamp_pos[2];         // xyz, radius: dust passing a lantern turns amber
uniform float px = 0.0182;        // metres per world pixel

varying flat vec4 v_state;        // heat, cross, amber, alpha

void vertex() {
	Fleck f = unpack_fleck(MODEL_MATRIX, clock, floor_y + 0.012);
	if (wander > 0.0) {
		f.pos.x += sin(f.age * (0.9 + f.rnd) + f.rnd * 40.0) * wander;
		f.pos.z += cos(f.age * (0.7 + f.rnd) + f.rnd * 70.0) * wander * 0.6;
	}
	vec3 pv = (VIEW_MATRIX * vec4(f.pos, 1.0)).xyz;
	vec2 vv = (VIEW_MATRIX * vec4(f.vel, 0.0)).xy;
	float speed = length(vv);
	float blink = 0.5 + 0.5 * sin(f.age * (5.0 + 9.0 * f.rnd) + f.rnd * 90.0);
	float is_cross = twinkle * step(0.93, blink) * step(0.45, f.rnd);
	float len = max(speed * stretch * (1.0 - f.k * 0.6), px);
	vec2 along = speed > 0.05 ? vv / speed : vec2(0.0, 1.0);
	float wide = max(f.size * (1.0 - f.k * 0.7), px * 1.05);
	if (is_cross > 0.5) {
		along = vec2(0.0, 1.0);
		len = px * 5.0;
		wide = px * 5.0;
	} else if (len < px * 2.0) {
		along = vec2(0.0, 1.0);
		len = wide;
	}
	vec2 q = (UV - 0.5) * fleck_alive(f);
	pv.xy += vec2(along.y, -along.x) * q.x * wide + along * q.y * len;
	VERTEX = pv;
	float amber = 0.0;
	for (int i = 0; i < 2; i++) {
		amber = max(amber, lamp_pos[i].w > 0.0 ? 1.0 - smoothstep(0.3, 1.0, distance(f.pos, lamp_pos[i].xyz) / lamp_pos[i].w) : 0.0);
	}
	float seen = twinkle > 0.5 ? step(0.30, blink) : 1.0;
	v_state = vec4(1.0 - f.k, is_cross, amber, seen * (1.0 - smoothstep(0.80, 1.0, f.k) * 0.6));
}

void fragment() {
	vec2 c = abs(UV - 0.5) * 2.0;
	if (v_state.y > 0.5) {
		if (min(c.x, c.y) > 0.22) {
			discard;
		}
	} else if (c.x + c.y * 0.55 > 1.05 || v_state.w < 0.05) {
		discard;
	}
	float heat = v_state.x - max(c.x, c.y) * 0.18;
	vec3 col = heat > 0.62 ? hot : (heat > 0.26 ? cool : ember);
	if (twinkle > 0.5) {
		col = v_state.y > 0.5 ? hot : mix(cool, hot, 0.35);
		col = mix(col, vec3(1.0, 0.80, 0.50), floor(v_state.z * 3.0 + 0.5) / 3.0);
	}
	ALBEDO = paint(col);
	ALPHA = v_state.w;
}
