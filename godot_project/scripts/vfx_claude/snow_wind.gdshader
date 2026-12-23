shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// The blizzard itself. Flakes live on an endless belt along the wind; `travel` is the distance blown so far and
// `gust` the present speed, so the same flake is a long streak in the storm and a hanging dot when the air stops.
// Instance matrix: column 0 = (belt 0..1, height 0..1, depth 0..1), column 1 = (size px, visible above density, sway), column 2.x = seed

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform vec3 origin;
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec3 across = vec3(0.0, 0.0, 1.0);
uniform vec3 box = vec3(12.0, 4.2, 5.2);   // belt length, height, depth
uniform float travel = 0.0;
uniform float gust = 0.0;
uniform float fall = 0.0;
uniform float density = 0.0;
uniform float front = 99.0;                // the storm has only reached this far
uniform float seconds = 0.0;
uniform vec3 eye;                          // whirl centre
uniform float whirl = 0.0;
uniform float px = 0.0182;

varying flat vec2 v_state;

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	float rnd = MODEL_MATRIX[2].x;
	float pace = 0.72 + 0.56 * rnd;
	float s = fract(a.x + travel * pace / box.x);
	float y = fract(a.y - fall * (0.6 + 0.8 * rnd) / box.y - travel * 0.018);
	float along = (s - 0.5) * box.x;
	float wave = sin(along * 0.9 + rnd * 9.0 - travel * 0.35) * 0.22 + sin(seconds * 1.1 + rnd * 50.0) * 0.05 * b.z;
	vec3 p = origin + wind * along + across * ((a.z - 0.5) * box.z) + vec3(0.0, y * box.y + wave - 0.4, 0.0);
	vec3 v = wind * gust * pace + vec3(0.0, -gust * 0.07 + cos(along * 0.9 + rnd * 9.0 - travel * 0.35) * gust * 0.16, 0.0);
	if (whirl > 0.0) {                      // flakes near the target are caught and wrapped around it
		vec3 d = p - eye;
		float r = length(d.xz);
		float w = whirl * exp(-r * r * 0.42);
		float ang = w * 2.6;
		vec2 turned = vec2(d.x * cos(ang) - d.z * sin(ang), d.x * sin(ang) + d.z * cos(ang));
		p.xz = eye.xz + turned;
		v = mix(v, vec3(-turned.y, 0.35, turned.x) * gust * 0.9, clamp(w * 1.4, 0.0, 1.0));
	}
	vec3 pv = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec2 vv = (VIEW_MATRIX * vec4(v, 0.0)).xy;
	float speed = length(vv);
	float wide = b.x * px;
	float len = max(wide, speed * 0.030);
	vec2 dirv = speed > 0.2 ? vv / speed : vec2(0.0, 1.0);
	float seen = step(b.y, density) * step(along, front) * smoothstep(0.0, 0.05, s) * step(s, 0.97);
	vec2 q = (UV - 0.5) * seen;
	pv.xy += vec2(dirv.y, -dirv.x) * q.x * wide + dirv * q.y * len;
	VERTEX = pv;
	v_state = vec2(rnd, clamp(len / wide * 0.12, 0.0, 1.0));
}

void fragment() {
	float tail = UV.y;
	if (v_state.y > 0.25 && abs(UV.x - 0.5) > 0.5 * smoothstep(0.0, 0.35, min(tail, 1.0 - tail) + 0.12)) {
		discard;
	}
	vec3 col = v_state.x > 0.62 ? vec3(0.95, 0.99, 1.0) : (v_state.x > 0.28 ? vec3(0.62, 0.82, 0.96) : vec3(0.34, 0.52, 0.80));
	ALBEDO = paint(col);
	ALPHA = mix(0.95, 0.72, v_state.y);
}
