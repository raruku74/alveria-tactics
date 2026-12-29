shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, shadows_disabled;
// The stream leaving over the edge of the rock into the valley. UV.x across, UV.y metres along the way.
#include "common.gdshaderinc"
varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	float a = soft(vec2(UV.x * 0.55, UV.y * 0.045 - t * 0.16));
	float b = soft(vec2(UV.x * 1.60 + 0.3, UV.y * 0.110 - t * 0.34));
	float k = a * 0.55 + b * 0.45;
	float rim = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	if (k + rim * 0.42 - 0.012 * UV.y < 0.52 + 0.10 * speckle(FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = mix(vec3(0.045, 0.075, 0.100), vec3(0.34, 0.39, 0.47), smoothstep(0.40, 0.62, k)) * evening;
	vec2 v = veil(v_pos);
	EMISSION = veiled(c, v_pos, v) * dusk_at(v_pos);
	ALBEDO = vec3(0.22) * (1.0 - v.x) * (1.0 - v.y);
	ROUGHNESS = 1.0;
}
