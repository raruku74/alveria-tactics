shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, shadows_disabled;
// The face of a cut wall: dark rubble inside, a pale rim outside (COLOR.a = 1). It rides on the cut while that sinks.
#include "air.gdshaderinc"
#include "cut.gdshaderinc"
uniform float floor_y = 2.0;
uniform sampler2DArray skin_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_pos;
varying flat int v_kind;

void vertex() {
	v_kind = int(floor(UV.x / 64.0 + 0.0001));
	UV.x -= float(v_kind) * 64.0;
	VERTEX.y = min(cut_y, floor_y + 3.0);
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cut_y > floor_y + 2.6) {
		discard;
	}
	vec3 s = lin(texture(skin_tex, vec3(UV * 0.2109375 * 1.6, float(v_kind))).rgb) * 2.482;
	float rim = COLOR.a;
	vec3 light_ = sky_light * 0.95 + bounce_light * 0.10 + sun_light * 0.10 + dusk_light * 0.1 + lamp_light * 0.35 + shade_floor;
	vec3 c = lin(COLOR.rgb) * s * light_ * mix(0.80, 1.25, rim);
	float k = veil(v_pos, CAMERA_POSITION_WORLD);
	ALBEDO = vec3(0.0);
	EMISSION = mix(c, haze_color, k);
	ROUGHNESS = 1.0;
}
