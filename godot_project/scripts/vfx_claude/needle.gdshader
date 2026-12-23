shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// The thrust as a line of silver. First a hairline of one pixel, then it opens like an eyelid, then it frays into threads.

#include "res://scripts/vfx_claude/paint.gdshaderinc"

uniform vec3 start;
uniform vec3 axis = vec3(1.0, 0.0, 0.0);
uniform float reach = 6.0;
uniform float knot = 0.12;      // 0..1, the widest place (the wound)
uniform float width = 0.0;      // metres at the knot
uniform float hair = 1.2;       // minimum thickness in pixels
uniform float px = 0.0159;
uniform float head = 1.0;       // how far the line has shot, 0..1
uniform float tail = 0.0;       // where it has already gone out
uniform float fray = 0.0;       // 0..1
uniform float seconds = 0.0;
uniform sampler2D noise_tex : filter_nearest, repeat_enable;

varying flat float v_px;
varying float v_half;

void vertex() {
	float x = UV.x;
	float shape = x < knot ? pow(x / knot, 1.3) : pow(1.0 - (x - knot) / (1.0 - knot), 1.55);
	vec3 a = (VIEW_MATRIX * vec4(start, 1.0)).xyz;
	vec3 d = (VIEW_MATRIX * vec4(axis, 0.0)).xyz;
	vec2 n = normalize(vec2(-d.y, d.x));
	float w = max(width * shape, hair * px);
	float drift = fray * sin(x * 9.0 + seconds * 1.7) * 0.05;
	vec3 p = a + d * reach * x;
	p.xy += n * ((UV.y - 0.5) * (w + fray * 0.16) + drift);
	VERTEX = p;
	v_half = (w + fray * 0.16) / px;
	v_px = px;
}

void fragment() {
	if (UV.x > head || UV.x < tail) {
		discard;
	}
	float c = abs(UV.y - 0.5) * 2.0;
	vec3 white = vec3(1.0, 1.0, 0.985);
	vec3 silver = vec3(0.74, 0.82, 0.93);
	vec3 slate = vec3(0.36, 0.45, 0.68);
	vec3 col = c < 0.46 ? white : (c < 0.78 ? silver : slate);
	if (v_half < 3.0) {
		col = white;
	}
	float a = 1.0;
	if (fray > 0.0) {
		// strands: a few rows survive, each broken at its own places
		float row = floor(UV.y * max(v_half, 1.0));
		float n = texture(noise_tex, vec2(UV.x * 1.7 + row * 0.173, row * 0.31)).r;
		float keep = step(0.30 + fray * 0.40, n) * step(0.30 + 0.35 * fray, hash21(vec2(row, 5.0)));
		if (keep < 0.5) {
			discard;
		}
		col = mix(white, slate, clamp(fray * 1.1 - n * 0.3, 0.0, 1.0));
		a = 1.0 - smoothstep(0.70, 1.0, fray);
	}
	ALBEDO = paint(col);
	ALPHA = a;
}
