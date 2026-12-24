shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, ambient_light_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

// People on the board. The drawing keeps its own colours; the stage paints on top of it: probe light, coloured sun
// from behind as a hard one-texel rim, fire from the side, spells. OPAQUE CUTOUT: discard only, ALPHA is never written.

#include "common.gdshaderinc"
#include "billboard.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D probe_tex : filter_linear, repeat_disable;
uniform vec4 probe_rect = vec4(-3.0, -3.0, 24.0, 24.0);
uniform float self_fill = 0.70;
uniform float spent = 0.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 edge : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // coloured outline of the selected or targeted unit
uniform float dissolve = 0.0;
uniform float ghost = 0.0;           // afterimage: flat colour, thinned out by dithering
uniform vec4 ghost_color : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float thin = 0.0;            // a bystander between the camera and the fighters: every other pixel stays out
uniform float dusk_share = 0.30;     // how far a figure follows the stage into the dark

varying float v_rim;
varying vec3 v_col;

float solid(vec2 uv, vec2 lo, vec2 hi) {
	return step(0.5, texture(albedo_tex, clamp(uv, lo, hi)).a);
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && v_row < 0.0) {
		discard;
	}
	vec2 uv = leaned(UV);
	vec4 alb = uv.x < -0.5 ? vec4(0.0) : texture(albedo_tex, uv);
	vec2 tx = 1.0 / (sheet_cells * cell_px);
	vec2 lo = vec2(float(frame) / sheet_cells.x, 0.0) + tx * 0.5;
	vec2 hi = vec2(float(frame + 1) / sheet_cells.x, 1.0) - tx * 0.5;
	float l = solid(uv - vec2(tx.x, 0.0), lo, hi);
	float r = solid(uv + vec2(tx.x, 0.0), lo, hi);
	float u = solid(uv - vec2(0.0, tx.y), lo, hi);
	float d = solid(uv + vec2(0.0, tx.y), lo, hi);
	bool outline = alb.a < 0.5 && edge.a > 0.0 && (l + r + u + d) > 0.0;
	if (alb.a < 0.5 && !outline) {
		discard;
	}
	vec2 g = floor(fract(uv * sheet_cells) * cell_px);
	if (thin > bayer4(g)) {
		discard;
	}
	if (dissolve > 0.0) {
		float h = fract(sin(dot(floor(g * 0.5), vec2(12.99, 78.23))) * 43758.55);
		if (h * 0.55 + (1.0 - g.y / cell_px.y) * -0.45 + 0.45 < dissolve) {
			discard;
		}
	}
	if (ghost > 0.0) {
		if (outline || ghost > bayer4(g)) {
			discard;
		}
		float lum = dot(alb.rgb, vec3(0.30, 0.59, 0.11));
		ALBEDO = vec3(0.0);
		EMISSION = ghost_color.rgb * (0.35 + 1.3 * lum);
		v_rim = 0.0;
		v_col = vec3(0.0);
	} else {
		// rounded form from the silhouette: enough for fire and spell light to wrap around the figure
		float side = flip_h ? -1.0 : 1.0;
		vec2 slope = vec2(0.0);
		for (int i = 1; i <= 3; i++) {
			float s = float(i * i);
			slope.x += solid(uv - vec2(tx.x * s, 0.0), lo, hi) - solid(uv + vec2(tx.x * s, 0.0), lo, hi);
			slope.y += solid(uv + vec2(0.0, tx.y * s), lo, hi) - solid(uv - vec2(0.0, tx.y * s), lo, hi);
		}
		vec3 n = normalize(vec3(slope.x * side, slope.y, 1.6));
		NORMAL = n;
		vec3 sun_v = (VIEW_MATRIX * vec4(-sun_dir, 0.0)).xyz;
		vec2 to = normalize(sun_v.xy + vec2(0.0, 0.25)) * vec2(side, -1.0) * tx;
		float one = solid(uv + to * 1.05, lo, hi);
		float two = solid(uv + to * 2.1, lo, hi);
		v_rim = outline ? 0.0 : max(1.0 - one, 0.42 * (1.0 - two)) * step(1.0, v_row + 4.0);
		float lum = dot(alb.rgb, vec3(0.30, 0.59, 0.11));
		float inside = l * r * u * d;
		vec3 grey = pow(lum, 0.86) * vec3(0.52, 0.62, 0.80) * mix(0.35, 1.0, inside);
		vec3 col = mix(alb.rgb, grey, spent * 0.82);
		if (outline) {
			col = vec3(0.0);
		}
		v_col = col;
		vec3 gi = texture(probe_tex, (v_pos.xz - probe_rect.xy) / probe_rect.zw).rgb * vec3(1.02, 1.12, 1.30) * evening;
		float wet = v_row < 0.0 ? 0.55 : 1.0;
		float star = (1.0 - dot(dusk, vec3(0.333))) * max(0.0, 1.0 - dusk_share * 2.5);   // the fighters step into the light
		vec3 room = self_fill + star * 0.84 + min(gi, vec3(1.4)) * 0.55 * (0.8 + 0.2 * n.y);
		vec3 dim = mix(vec3(1.0), dusk, dusk_share);
		ALBEDO = col * (1.0 - flash.a) * dim;
		vec3 lit = col * room * dim * wet + col * spell(v_pos, normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz)) * 1.2;
		lit += spell(v_pos, vec3(0.0, 1.0, 0.0)) * (1.0 - inside) * 0.22 * (outline ? 0.0 : 1.0);
		lit += (0.10 + 0.55 * col) * v_rim * vec3(0.42, 0.66, 0.86) * (1.0 + star * 0.9) * (1.0 - spent * 0.6);   // cool sky rim, also in the shade
		EMISSION = mix(lit, flash.rgb * 1.5, flash.a) + (outline ? edge.rgb * edge.a * 1.5 : vec3(0.0));
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = LIGHT_COLOR * through_wall(v_pos) * ATTENUATION / PI;
		DIFFUSE_LIGHT += sun * (0.10 + 0.16 * smoothstep(-0.7, 0.4, nl)) * (1.0 - spent * 0.5);
		SPECULAR_LIGHT += sun * v_rim * (0.16 + 0.85 * v_col) * (1.0 - spent * 0.6);
	} else {
		float a = ATTENUATION / (1.0 + ATTENUATION * 0.6);
		DIFFUSE_LIGHT += clamp(nl * 0.75 + 0.25, 0.0, 1.0) * a * LIGHT_COLOR * 0.62 / PI;
	}
}
