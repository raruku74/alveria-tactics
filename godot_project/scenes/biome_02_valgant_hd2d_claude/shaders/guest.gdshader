shader_type spatial;
render_mode ambient_light_disabled;
// For a .glb put below a tripo_slot_* node: its own textures, lit by the light probes of the place where it stands.
#include "air.gdshaderinc"
#include "probe.gdshaderinc"
uniform sampler2D color_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_map : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform float cut = 0.0;
uniform float relief = 0.0;
uniform float cut_y = 100.0;
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(color_tex, UV) * color * COLOR;
	if (t.a < cut || (v_pos.y > cut_y && !IN_SHADOW_PASS)) {
		discard;
	}
	vec3 nm = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (TANGENT * nm.x + BINORMAL * nm.y) * relief);
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec4 lit = probe(v_pos.xz + n.xz * 0.6, clamp(dot(n, INV_VIEW_MATRIX[0].xyz) * 0.75 + 0.5, 0.0, 1.0));
	vec3 warm = lit.z * fire_light + lit.w * pour_light;
	vec3 c = t.rgb * (lit.x * (0.62 + 0.5 * n.y) * sky_light + lit.y * bounce_light + warm / (1.0 + 0.2 * warm.r)) + texture(glow_map, UV).rgb * glow.rgb;
	vec2 h = air(v_pos);
	EMISSION = haze(c, v_pos);
	ALBEDO = t.rgb * (1.0 - h.x) * (1.0 - h.y);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR * ATTENUATION * drift(v_pos) / PI;
}
