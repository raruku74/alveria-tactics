shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, ambient_light_disabled, specular_disabled, fog_disabled;
stencil_mode write, compare_always, 1;
// People on the board: nearest-neighbour drawings, tinted by the sky, the sun and the fires of the place where they stand.
#include "air.gdshaderinc"
#include "probe.gdshaderinc"
#include "card.gdshaderinc"
uniform vec3 sun_dir = vec3(0.7, -0.6, -0.3);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying float v_rim;

void vertex() {
	vec2 cell;
	vec3 p = stand(VERTEX, MODEL_MATRIX, INV_VIEW_MATRIX, cell);
	v_cell = cell;
	v_foot = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xyz *= 1.0 - 0.10 / length(v.xyz);
	POSITION = PROJECTION_MATRIX * v;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p - sun_dir * 0.42, 1.0)).xyz;     // shadows are looked up a step towards the sun, clear of the shadow this figure casts itself
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// nine looks inside the pixel: hard texels near by, a clean mean from afar, no crawling edges while the camera moves
	vec2 dx = dFdx(v_cell) / 3.0, dy = dFdy(v_cell) / 3.0;
	vec4 t = vec4(0.0);
	for (int i = 0; i < 9; i++) {
		vec4 c = at(v_cell + dx * float(i % 3 - 1) + dy * float(i / 3 - 1));
		t += vec4(c.rgb, 1.0) * step(0.5, c.a);
	}
	if (t.a < 4.5) {
		discard;
	}
	t.rgb /= t.a;
	t.rgb *= 1.0 - 0.34 * smoothstep(0.25, 0.85, dot(t.rgb, vec3(0.3, 0.59, 0.11)));     // skin and white cloth keep their shades in full sun
	vec2 c0 = floor(v_cell) + 0.5;
	float s = flip > 0.5 ? -1.0 : 1.0;
	float l1 = solid(c0 - vec2(s, 0.0)), r1 = solid(c0 + vec2(s, 0.0)), u1 = solid(c0 - vec2(0.0, 1.0));
	vec2 slope = vec2(0.0);
	for (int i = 1; i <= 3; i++) {
		float k = float(i * i);
		slope.x += solid(c0 - vec2(k * s, 0.0)) - solid(c0 + vec2(k * s, 0.0));
		slope.y += solid(c0 + vec2(0.0, k)) - solid(c0 - vec2(0.0, k));
	}
	vec3 n = normalize(vec3(-slope.x, slope.y, 1.6));
	NORMAL = n;
	float side = clamp(n.x * 0.8 + 0.5, 0.0, 1.0);
	vec4 p = probe(v_foot.xz, side);
	vec4 b = probe_sides(v_foot.xz);
	float up = clamp((foot - c0.y) / 54.0, 0.0, 1.0);
	float ground = mix(0.52, 1.0, smoothstep(0.0, 0.42, up));                    // the light dies towards the feet, as on every body
	vec3 warm = p.z * fire_light + p.w * pour_light;
	warm /= 1.0 + 0.35 * max(warm.r, warm.g);
	vec3 amb = sky_light * (p.x * (0.74 + 0.28 * n.y) + 0.26) + bounce_light * p.y * 1.4;
	vec3 e = t.rgb * (amb * 0.50 * ground + warm * 0.72 * mix(0.8, 1.0, up));
	float thin = clamp(1.4 - length(dFdx(v_cell)) * 1.1, 0.0, 1.0);
	float lid = (1.0 - u1) * thin;
	e += (0.03 + 0.35 * t.rgb) * lid * sky_light * p.x * 0.45;
	e += (0.06 + 0.5 * t.rgb) * ((1.0 - l1) * (b.x * fire_light + b.z * pour_light) + (1.0 - r1) * (b.y * fire_light + b.w * pour_light)) * thin * 0.40 / (1.0 + 0.5 * max(b.x + b.y, b.z + b.w));
	v_rim = (1.0 - l1) * thin;
	ALBEDO = t.rgb * (1.0 - flash.a);
	EMISSION = mix(e, flash.rgb * 1.6, flash.a);
	ROUGHNESS = 1.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * drift(v_foot) / PI * (0.05 + 0.14 * smoothstep(-0.35, 0.75, nl) + v_rim * 0.09);
}
