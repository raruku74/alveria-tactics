shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// For models that replace a stand-in (a .glb below a tripo_slot_* node): their own colours, lit by the baked light of the
// place where they stand, wet and marked by the tide, and seen in the water like everything else.

#include "air.gdshaderinc"
#include "sea.gdshaderinc"
#include "peek.gdshaderinc"

uniform sampler2D color_tex : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D glow_map : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform float cut = 0.0;
uniform float relief = 0.0;
uniform float lamp_k = 0.0;
uniform float tone = 1.0;         // below 1.0 a model gets darker, should its texture be painted lighter than the stage
uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, sun bounce, lanterns, sea at chest height
uniform sampler2D probe_side : filter_linear, repeat_disable;    // lanterns left, right, sky left, right
uniform vec4 floor_rect = vec4(-1.0, -1.0, 30.0, 18.0);
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	bool from_below = !IN_SHADOW_PASS && CAMERA_POSITION_WORLD.y < 0.5;
	vec4 t = texture(color_tex, UV) * color * COLOR;
	t.rgb = pow(t.rgb, vec3(2.2)) * tone;                 // Compatibility hands colours over as they are painted
	if (t.a < cut || (from_below && v_pos.y < level - 0.02) || (!from_below && !IN_SHADOW_PASS && thinned(v_pos, to_eye, bayer4(FRAGCOORD.xy)))) {
		discard;
	}
	vec3 nm = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	vec3 vn = normalize(NORMAL + (TANGENT * nm.x + BINORMAL * nm.y) * relief);
	NORMAL = vn;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec2 at = (v_pos.xz + n.xz * 0.6 - floor_rect.xy) / floor_rect.zw;
	vec4 a = texture(probe_all, at);
	a = a * a * light_scale;
	vec4 b = texture(probe_side, at);
	b = b * b * light_scale.zzxx;
	float side = clamp(dot(n, vec3(0.866, 0.0, 0.5)) * 0.75 + 0.5, 0.0, 1.0);
	vec4 lit = vec4(a.r * (0.62 + 0.55 * n.y), a.g, mix(b.x, b.y, side) * 0.7, 0.0);
	vec3 alb = t.rgb;
	float gloss = 0.0;
	float grit = soft(vec2(v_pos.x + v_pos.z, v_pos.y) * 2.2);
	tide_marks(alb, gloss, v_pos, step(-1.5, -v_pos.y) * step(7.0, v_pos.x) * step(v_pos.x, 20.0), grit, bayer4(FRAGCOORD.xy), alb * 0.55);
	alb = mix(alb, alb * alb * 0.55 + alb * 0.44, soaked(v_pos, grit) * 0.8);
	vec3 amb = indoor(max(lit, vec4(0.0)));
	amb = sqrt(amb * amb + shade_floor * shade_floor * (0.55 + 0.45 * n.y));
	vec3 e = alb * amb + texture(glow_map, UV).rgb * glow.rgb * max(lamp_k, 0.25);
	float d = level - v_pos.y;
	v_threads = 0.0;
	v_dim = 1.0;
	if (d > 0.0 && !from_below) {
		vec3 through = pow(water_tint, vec3(d * 2.1));
		e = e * through + water_body * (1.0 - through) * 1.6;
		alb *= through;
		v_dim = 0.9;
	}
	if (from_below) {
		e += alb * sun_light * smoothstep(-0.02, 0.8, dot(n, -sun_dir)) * 0.20;
	}
	vec3 h = haze(vec3(0.0), v_pos, CAMERA_POSITION_WORLD);
	float clear = haze(vec3(1.0), v_pos, CAMERA_POSITION_WORLD).r - h.r;
	ALBEDO = alb * clear;
	EMISSION = e * clear + h;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += smoothstep(-0.02, 0.80, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR * drift(v_pos) * v_dim / PI;
	}
}
