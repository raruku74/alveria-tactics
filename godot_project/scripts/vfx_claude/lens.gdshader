shader_type canvas_item;
render_mode unshaded;

// Finish on top of the compositor, at output resolution: gathers the light around the two units, bends the air at the
// shock front, and for the held frame turns the picture into three inks.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform bool plain = false;        // Low-Spec: no screen read, darkness only
uniform float aspect = 1.7778;
uniform vec2 at_caster = vec2(0.3, 0.6);
uniform vec2 at_target = vec2(0.7, 0.6);
uniform float dark = 0.0;
uniform vec3 cold = vec3(0.70, 0.84, 1.10);
uniform float mono = 0.0;
uniform vec2 shock_at = vec2(0.5);
uniform float shock_age = -1.0;
uniform float shock_power = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 a = (uv - at_caster) * vec2(aspect, 1.0);
	vec2 b = (uv - at_target) * vec2(aspect, 1.0);
	vec2 ab = b - a;
	float along = clamp(dot(-a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	float near = length(a + ab * along);     // distance to the segment between both units
	float keep = exp(-near * near * 5.5);
	float veil = dark * (1.0 - keep);
	if (plain) {
		COLOR = vec4(vec3(0.020, 0.028, 0.075) , clamp(veil * 0.80 + mono * 0.55 * (1.0 - keep * 0.55), 0.0, 0.92));
	} else {
		if (shock_age >= 0.0) {
			vec2 d = (uv - shock_at) * vec2(aspect, 1.0);
			float r = length(d);
			float wave = r - shock_age * 1.9;
			float s = exp(-wave * wave * 900.0) * shock_power * exp(-shock_age * 6.0);
			uv -= d / max(r, 0.001) * s * 0.020 * vec2(1.0 / aspect, 1.0);
		}
		vec3 c = textureLod(screen, uv, 0.0).rgb;
		c *= mix(vec3(1.0), mix(cold * 0.20, vec3(1.0), keep), dark);
		float l = dot(c, vec3(0.30, 0.59, 0.11));
		vec3 ink = vec3(0.012, 0.016, 0.050);
		ink = mix(ink, vec3(0.085, 0.110, 0.230), smoothstep(0.16, 0.20, l));
		ink = mix(ink, vec3(0.330, 0.400, 0.600), smoothstep(0.34, 0.38, l));
		ink = mix(ink, vec3(0.940, 0.965, 1.000), smoothstep(0.66, 0.72, l));
		c = mix(c, ink, mono);
		COLOR = vec4(c, 1.0);
	}
}
