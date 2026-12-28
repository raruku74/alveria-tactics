// People on the board. The drawing keeps its own shading; colour and strength of the light come from the place where they stand:
// sky, sand and lamps from the baked probes, the sun and its shadows from the scene itself.
#include "air.gdshaderinc"
#include "card.gdshaderinc"

uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, noon bounce, lamps, evening bounce
uniform sampler2D probe_side : filter_linear, repeat_disable;    // lamps left, right, sky left, right
uniform vec4 floor_rect = vec4(-3.0, -3.0, 28.0, 24.0);
uniform float night = 0.0;                                       // 0 day .. 1 night: people stay readable by lamp and moon
uniform vec4 flash = vec4(1.0, 1.0, 1.0, 0.0);
varying float v_edge;
varying vec2 v_sunk;

void fragment() {
	vec2 w = vec2(length(vec2(dFdx(UV.x), dFdy(UV.x))), length(vec2(dFdx(UV.y), dFdy(UV.y))));
	vec4 t = drawing(UV, w);
	if (t.a < 0.5) {
		discard;
	}
	t.rgb /= t.a;
	// a soft body under the flat drawing: the outline tells which way it curves
	ivec2 q = ivec2(floor(UV));
	vec2 bend = vec2(0.0);
	for (int i = 1; i <= 3; i++) {
		int k = i * i;
		bend.x += dot_at(q - ivec2(k, 0)).a - dot_at(q + ivec2(k, 0)).a;
		bend.y += dot_at(q + ivec2(0, k)).a - dot_at(q - ivec2(0, k)).a;
	}
	bend.x *= flip ? -1.0 : 1.0;
	vec3 n = normalize(vec3(bend.x, bend.y, 1.9));
	NORMAL = n;
	v_edge = 1.0 - dot_at(q - ivec2(0, 1)).a;
	vec2 at = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
	vec4 a = open_light(texture(probe_all, at));
	vec4 b = texture(probe_side, at);
	b = b * b * light_scale.zzxx;
	float right_ = clamp(n.x * 0.85 + 0.5, 0.0, 1.0);
	vec3 alb = pow(lin(t.rgb), vec3(mix(0.94, 0.80, night))) * 1.10;
	float feet = smoothstep(-2.0, 26.0, v_row);                                 // little light reaches the shoes
	vec3 amb = sky_light * mix(b.z, b.w, right_) * 0.95 + (a.g * bounce_light + a.a * dusk_light) * mix(1.7, 0.8, feet);
	amb += fire(mix(b.x, b.y, right_)) * 1.05 + shade_floor * 1.8;
	amb *= mix(0.55, 1.0, feet) * (1.32 + 0.63 * night);                          // figures stay readable in the deepest shade
	vec3 e = alb * amb;
	v_sunk = vec2(0.0, 1.0);
#ifdef BELOW
	if (v_pos.y < level) {
		discard;
	}
	e += alb * sun_light * 0.35;
	ALBEDO = vec3(0.0);
	EMISSION = e;
#else
	if (in_pool(v_pos)) {                                                        // whoever wades is wet to the knee
		vec3 through = pow(water_tint, vec3((level - v_pos.y) * 2.6));
		e = e * through + water_body * (1.0 - through) * 1.5;
		alb *= through;
	}
	ALBEDO = alb * (1.0 - flash.a);
	EMISSION = mix(e, flash.rgb * 2.2, flash.a);
#endif
	ROUGHNESS = 1.0;
}

void light() {
#ifndef BELOW
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		SPECULAR_LIGHT += sunlit(ALBEDO * sun_light * ATTENUATION * (0.30 + 0.46 * smoothstep(-0.75, 0.65, nl) + (0.14 + 0.35 * night) * v_edge));
	}
#endif
}
