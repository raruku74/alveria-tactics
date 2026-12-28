shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// For models that replace a stand-in (a .glb below a tripo_slot_* node): their own colours, lit by the baked light of the
// place where they stand, so the hour, the furnace and the pour reach them like everything else.

#include "air.gdshaderinc"
#include "peek.gdshaderinc"

uniform sampler2D color_tex : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D glow_map : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform float cut = 0.0;
uniform float relief = 0.0;
uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, sun bounce, fire, molten iron at chest height
uniform sampler2D probe_side : filter_linear, repeat_disable;    // fire left, fire right, iron left, iron right
uniform vec4 floor_rect = vec4(-1.0, 0.0, 22.0, 27.0);
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	vec4 t = texture(color_tex, UV) * color * COLOR;
	if (t.a < cut || (!IN_SHADOW_PASS && thinned(v_pos, to_eye, bayer4(FRAGCOORD.xy)))) {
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
	b = b * b * light_scale.zzww;
	float side = clamp(dot(n, INV_VIEW_MATRIX[0].xyz) * 0.75 + 0.5, 0.0, 1.0);
	vec4 lit = vec4(a.r * (0.62 + 0.55 * n.y), a.g, mix(b.x, b.y, side) * 0.7, mix(b.z, b.w, side) * 0.7);
	vec3 amb = indoor(max(lit, vec4(0.0)));
	amb = sqrt(amb * amb + shade_floor * shade_floor * (0.55 + 0.45 * n.y));
	vec3 h = haze(vec3(0.0), v_pos, CAMERA_POSITION_WORLD);
	float clear = haze(vec3(1.0), v_pos, CAMERA_POSITION_WORLD).r - h.r;
	ALBEDO = t.rgb * clear;
	EMISSION = (t.rgb * amb + texture(glow_map, UV).rgb * glow.rgb) * clear + h;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += smoothstep(-0.02, 0.80, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR * drift(v_pos) / PI;
	}
}
