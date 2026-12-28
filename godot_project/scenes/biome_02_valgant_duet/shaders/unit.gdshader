shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, ambient_light_disabled, specular_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

// People on the board. The drawing keeps its own colours; sky, furnace and molten iron tint it from the side they come from.

#include "air.gdshaderinc"
#include "card.gdshaderinc"

uniform sampler2D probe_all : filter_linear, repeat_disable;     // sky, sun bounce, fire, molten iron
uniform sampler2D probe_side : filter_linear, repeat_disable;    // fire left, fire right, iron left, iron right
uniform vec4 floor_rect = vec4(-1.0, 0.0, 22.0, 27.0);
uniform float hour = 0.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying float v_rim;

void fragment() {
	vec2 tx = 1.0 / vec2(cells * cell_px.x, cell_px.y);
	vec4 t = texture(sheet, UV);
	if (card_scale < 0.75) {                     // from afar four texels share one pixel: take their mean, not one of them
		t = vec4(0.0);
		vec3 dark = vec3(1.0);
		for (int i = 0; i < 4; i++) {
			vec4 c = texture(sheet, UV + (vec2(float(i & 1), float(i >> 1)) - 0.5) * tx);
			t += vec4(c.rgb * step(0.5, c.a), step(0.5, c.a));
			dark = c.a > 0.5 && dot(c.rgb, vec3(1.0)) < dot(dark, vec3(1.0)) ? c.rgb : dark;
		}
		t = vec4(mix(t.rgb / max(t.a, 1.0), dark, t.a < 3.5 ? 0.85 : 0.35), t.a >= 1.5 ? 1.0 : 0.0);     // the drawn outline must survive
	}
	if (t.a < 0.5) {
		discard;
	}
	float s = flip ? -1.0 : 1.0;
	float l1 = solid(UV - vec2(tx.x * s, 0.0));
	float r1 = solid(UV + vec2(tx.x * s, 0.0));
	float u1 = solid(UV - vec2(0.0, tx.y));
	vec2 slope = vec2(0.0);
	for (int i = 1; i <= 3; i++) {
		float k = float(i * i);
		slope.x += solid(UV - vec2(tx.x * k * s, 0.0)) - solid(UV + vec2(tx.x * k * s, 0.0));
		slope.y += solid(UV + vec2(0.0, tx.y * k)) - solid(UV - vec2(0.0, tx.y * k));
	}
	vec3 n = normalize(vec3(slope.x, slope.y, 1.7));
	NORMAL = n;
	vec2 at = (v_pos.xz - floor_rect.xy) / floor_rect.zw;
	vec4 a = texture(probe_all, at);
	a = a * a * light_scale;
	vec4 b = texture(probe_side, at);
	b = b * b * light_scale.zzww;
	float right_ = clamp(n.x * 0.75 + 0.5, 0.0, 1.0);
	float fire = mix(b.x, b.y, right_);
	float iron = mix(b.z, b.w, right_);
	vec3 warm = fire * fire_light + iron * pour_light;
	warm /= 1.0 + 0.55 * max(warm.r, max(warm.g, warm.b));
	vec3 room = mix(vec3(0.66), sky_light / max(max(sky_light.r, sky_light.g), sky_light.b), 0.50) * mix(0.62, 0.46, hour) + sky_light * a.r * 0.17;
	vec3 e = t.rgb * (room + warm * 0.85);
	// one texel of rim: cold sky from above left, fire from its own side
	float thin = card_scale < 0.75 ? 0.45 : 1.0;
	float up = (1.0 - min(u1, l1)) * thin;
	e += (0.05 + 0.45 * t.rgb) * up * sky_light * 0.36;
	e += (0.10 + 0.55 * t.rgb) * ((1.0 - l1) * (b.x * fire_light + b.z * pour_light) + (1.0 - r1) * (b.y * fire_light + b.w * pour_light)) * thin * 0.65 / (1.0 + 0.4 * max(b.x + b.y, b.z + b.w));
	v_rim = up;
	ALBEDO = t.rgb * (1.0 - flash.a);
	EMISSION = mix(e, flash.rgb * 1.4, flash.a);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * drift(v_pos) / PI * (0.10 + 0.13 * smoothstep(-0.7, 0.4, nl) + v_rim * 0.30);
	}
}
