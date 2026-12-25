// Stone, brick, timber, iron, slate, cloth, earth. 1024 texels = 4 m, everything at its real size.
//   COLOR    tint / 2, mask (stone: wetness, cloth: how free it hangs, glow: power)
//   CUSTOM0  baked light, square root of (sky, sun bounce, fires, molten iron) / light_scale
//   CUSTOM1  direction the firelight comes from, layer      CUSTOM2  second layer, its share
#include "air.gdshaderinc"
uniform sampler2DArray skin_a : filter_linear_mipmap_anisotropic, repeat_enable;     // colour, sheen
uniform sampler2DArray skin_b : filter_linear_mipmap_anisotropic, repeat_enable;     // normal xy, cavity, roughness
uniform float relief = 0.86;
uniform float cut_y = 100.0;
varying vec3 v_pos;
varying vec4 v_bake;
varying vec3 v_way;
varying flat vec2 v_layer;
varying float v_mix;
varying float v_rough;
varying float v_sheen;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef WAVE
	float free = COLOR.a * COLOR.a;
	float t = TIME * 1.15 + p.x * 0.55 + p.z * 0.4;
	float gust = 0.55 + 0.9 * soft(p.xz * 0.02 + vec2(TIME * 0.035, 0.0));
	VERTEX += vec3(0.10 * sin(t * 1.3 + p.y * 1.7), 0.0, 0.16 * sin(t * 1.9 + p.y * 2.4) + 0.05 * sin(t * 4.1 + p.y * 5.0 + p.x * 3.0)) * free * gust;
#endif
	v_pos = p;
	v_bake = CUSTOM0 * CUSTOM0 * light_scale;
	v_way = CUSTOM1.xyz * 2.0 - 1.0;
	v_layer = floor(vec2(CUSTOM1.w, CUSTOM2.x) * 255.0 + 0.5);
	v_mix = CUSTOM2.y;
}

void fragment() {
#ifdef CUT
	if (v_pos.y > cut_y && !IN_SHADOW_PASS) {
		discard;
	}
#endif
	vec3 tint = COLOR.rgb * 2.0;
	float mask = COLOR.a;
	if (v_layer.x > 15.5) {                                      // glass with fire behind it, embers, molten iron
		float f = 0.92 + 0.08 * sin(TIME * 5.0 + v_pos.x * 3.0 + v_pos.z * 5.0);
		ALBEDO = vec3(0.02);
		vec3 e = COLOR.rgb * 2.0;
		e *= e * mask * mix(1.15, 1.45, hour) * f;
		if (COLOR.b > COLOR.r * 0.22) {                          // leaded panes: every one a little different, the lamps stand low behind them
			vec2 q = vec2(UV.x + UV.y * 0.62, UV.x - UV.y * 0.62) * 5.5;
			vec2 id = floor(q);
			float rn = fract(sin(dot(id, vec2(12.99, 78.23))) * 43758.5);
			vec2 l = abs(fract(q) - 0.5);
			vec2 fw = fwidth(q);
			float lead = smoothstep(0.5 - fw.x - 0.05, 0.5 - 0.02, l.x) + smoothstep(0.5 - fw.y - 0.05, 0.5 - 0.02, l.y);
			float far = smoothstep(0.35, 1.1, max(fw.x, fw.y));
			float deep = soft(v_pos.xy * vec2(0.13, 0.09) + v_pos.z * 0.11);
			e *= mix(0.42 + 0.95 * rn, 0.88, far) * mix(1.0 - 0.75 * clamp(lead, 0.0, 1.0), 0.72, far) * (0.45 + 1.25 * deep) * mix(0.62, 1.0, clamp(hour * 1.6, 0.0, 1.0));
			e += sky_light * 0.035 * rn * (1.0 - far * 0.5);
		}
		EMISSION = haze(e, v_pos);
		v_rough = 0.9;
		v_sheen = 0.0;
	} else {
		vec2 uv = UV * 0.25;
		vec2 dx = dFdx(uv), dy = dFdy(uv);
		vec4 a = texture(skin_a, vec3(uv, v_layer.x));           // the layer is flat, so all four pixels of a quad take this way together
		vec4 b = texture(skin_b, vec3(uv, v_layer.x));
		if (v_mix > 0.004) {                                     // the second ground creeps in from the hollows of the first
			vec4 a2 = textureGrad(skin_a, vec3(uv, v_layer.y), dx, dy);
			vec4 b2 = textureGrad(skin_b, vec3(uv, v_layer.y), dx, dy);
			float k = clamp((v_mix * 1.5 - 0.25 + (0.62 - b.z) * 0.9 - 0.10) * 3.0, 0.0, 1.0);
			k = v_mix > 0.985 ? 1.0 : k * smoothstep(0.0, 0.08, v_mix);
			a = mix(a, a2, k);
			b = mix(b, b2, k);
		}
		if (v_layer.x < 9.5) {                                   // calm stone: joints and pits a little darker than the face, never black
			vec3 mean = textureLod(skin_a, vec3(uv, v_layer.x), 8.0).rgb;
			vec3 off = a.rgb - mean;
			a.rgb = mean + off * mix(vec3(0.46), vec3(0.66), step(vec3(0.0), off));
		}
		float gray = dot(a.rgb, vec3(0.3, 0.55, 0.15));
		a.rgb = mix(a.rgb, vec3(gray), v_layer.x < 3.5 ? 0.55 : (v_layer.x < 7.5 || v_layer.x == 12.0 ? 0.74 : 0.22));             // one quarry: the stones differ in tone, hardly in hue
		vec3 alb = a.rgb * a.rgb * (0.30 * a.rgb + 0.70) * tint * tint * 1.30 + 0.004;
#ifdef WAVE
		float wet = 0.0;
#else
		float wet = mask;
#endif
		alb *= mix(1.0, 1.0 / max(b.z, 0.35), 0.25) * (v_layer.x > 13.5 ? 0.72 : 1.0);      // joints are shaded by their depth, not painted black
		alb *= 1.0 - 0.36 * wet;
		vec2 nxy = (b.xy * 2.0 - 1.0) * relief * (v_layer.x > 5.5 && v_layer.x < 7.5 ? 0.62 : 1.0) * (1.0 - 0.35 * wet);
		vec3 geo = normalize(NORMAL);
		vec3 nv = normalize(TANGENT * nxy.x + BINORMAL * nxy.y + geo * sqrt(max(1.0 - dot(nxy, nxy), 0.05)));
		NORMAL = nv;
		vec3 n = mat3(INV_VIEW_MATRIX) * nv;
		vec3 g = mat3(INV_VIEW_MATRIX) * geo;
		float cav = mix(1.0, b.z, 0.70);
		v_rough = clamp(mix(b.w, 0.34, wet * 0.8), 0.08, 1.0);
		v_sheen = max(a.a * (v_layer.x < 9.5 ? 0.45 : 0.8), wet * 0.14);
		vec3 eye = normalize(CAMERA_POSITION_WORLD - v_pos);
		vec3 amb = v_bake.x * sky_light * (1.0 + 0.55 * (n.y - g.y)) + v_bake.y * bounce_light;
		float dl = length(v_way);
		vec3 dir = v_way / max(dl, 0.001);
		float turn = mix(1.0, clamp((dot(n, dir) * 0.92 + 0.08) / max(dot(g, dir) * 0.92 + 0.08, 0.22), 0.0, 2.2), clamp(dl * 1.3, 0.0, 1.0));
		vec3 warm = v_bake.z * turn * fire_light + v_bake.w * (0.75 + 0.25 * turn) * pour_light;
		warm /= 1.0 + 0.16 * max(warm.r, warm.g);
		vec3 lit = alb * (amb * cav + warm * mix(1.0, cav, 0.6));
		// gloss of iron and wet stone: a patch of sky, and the fires
		vec3 rf = reflect(-eye, n);
		float gl = (1.0 - v_rough);
		float fre = 0.04 + 0.96 * pow(1.0 - max(dot(n, eye), 0.0), 5.0);
		vec3 spec = sky_light * v_bake.x * (0.35 + 0.65 * smoothstep(-0.2, 0.8, rf.y)) * mix(fre * 0.30, 0.42, smoothstep(0.35, 0.75, a.a)) * gl * gl;
		spec += (v_bake.z * fire_light + v_bake.w * pour_light) * pow(max(dot(rf, dir), 0.0), mix(3.0, 26.0, gl)) * gl * gl * v_sheen * 1.6;
		lit += spec * cav * mix(vec3(1.0), sqrt(max(alb, vec3(0.0))) * 1.8, a.a);
		vec2 h = air(v_pos);
		float clear = (1.0 - h.x) * (1.0 - h.y);
		EMISSION = through(lit, v_pos, h);
		ALBEDO = alb * clear * mix(1.0, cav, 0.45);
		v_sheen *= clear;
	}
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	vec3 c = LIGHT_COLOR * ATTENUATION * drift(v_pos) / PI;
	DIFFUSE_LIGHT += c * nl;
	vec3 hv = normalize(LIGHT + VIEW);
	float r = v_rough * v_rough;
	float d = max(dot(NORMAL, hv), 0.0);
	float q = d * d * (r * r - 1.0) + 1.0;
	SPECULAR_LIGHT += c * nl * min(r * r / (q * q * 4.0 + 0.0001), 6.0) * v_sheen * 0.9;
}
