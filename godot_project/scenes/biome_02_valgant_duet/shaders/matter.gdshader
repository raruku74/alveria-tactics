shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;

// Everything solid. One material for the whole fortress: the kind of stuff rides in UV.x (64 per kind), so a chunk is one draw.
// COLOR = tint + mask, CUSTOM0 = baked light (sky, sun bounce, fire, molten iron), CUSTOM1 = the same for the raised bridge.

#include "air.gdshaderinc"
#include "peek.gdshaderinc"

uniform sampler2D paint_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D floorlight_tex : filter_linear, repeat_disable;
uniform vec4 floor_rect = vec4(-1.0, 0.0, 22.0, 27.0);
uniform float raised = 0.0;                  // 0..1, the drawbridge
uniform vec4 flat_light = vec4(-1.0);        // for moving things without baked light
uniform vec3 mouth = vec3(15.0, 1.4, 13.5);
uniform float heat = 0.0;                    // the furnace while it is being tapped
uniform float low = 0.0;

varying vec3 v_pos;
varying vec3 v_nor;
varying vec4 v_light;
varying flat int v_kind;

void vertex() {
	v_kind = int(floor(UV.x / 64.0));
	UV.x -= float(v_kind) * 64.0;
	if (v_kind == 8 && COLOR.a > 0.004) {
		float t = COLOR.a;
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float ph = TIME * 1.9 + w.x * 2.7 + w.z * 2.1 - t * 4.6;
		VERTEX += NORMAL * sign(NORMAL.x + NORMAL.z * 2.0 + 0.001) * (0.055 * sin(ph) + 0.022 * sin(ph * 2.3 + 1.0) + 0.03) * t;
		VERTEX.x += 0.035 * sin(ph * 0.6) * t * t;
	}
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_light = flat_light.x >= 0.0 ? flat_light : mix(CUSTOM0, CUSTOM1, raised);
}

void fragment() {
	float dither = bayer4(FRAGCOORD.xy);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	if (!IN_SHADOW_PASS && thinned(v_pos, to_eye, dither)) {
		discard;
	}
	vec3 n = normalize(v_nor);
	vec3 an = abs(n);
	float layer = float(v_kind);
	vec4 g = texture(grain_tex, vec3((v_kind == 5 ? v_pos.xz : UV) * 0.15625, layer));   // 40 texels per metre, 256 wide
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float mask = COLOR.a;
	float lum = g.r / 0.80;
	vec3 alb = tint * pow(lum, 1.55);
	vec2 slope = (g.gb - 0.5) * 2.0;
	vec4 lit = open_light(v_light);
	vec3 add = vec3(0.0);
	float gloss = 0.0;
	bool tread = n.y > 0.6;
	float broad = soft(v_pos.xz * 0.055 + v_pos.y * 0.021);
	if (v_kind == 1 || v_kind == 5) {                                        // floors
		vec2 fuv = (v_pos.xz + vec2(0.0, tread ? 0.0 : 0.02) - floor_rect.xy) / floor_rect.zw;
		if (fuv.x > 0.0 && fuv.x < 1.0 && fuv.y > 0.0 && fuv.y < 1.0 && (tread || n.z > 0.6)) {
			vec4 paint = texture(paint_tex, fuv);
			float k = paint.a * (tread ? 1.0 : step(0.985, paint.a));
			alb = mix(alb, paint.rgb * (0.50 + 0.50 * pow(lum, 1.4)), k);
			slope *= 1.0 - 0.5 * k;
			if (tread) {
				lit = open_light(texture(floorlight_tex, fuv));
			}
			gloss = v_kind == 1 && tread ? smoothstep(0.50, 0.66, broad * 0.75 + g.a * 0.35 - 0.10 * k) : 0.0;
		}
		alb *= mix(vec3(1.07, 1.0, 0.91), vec3(0.89, 0.97, 1.05), smoothstep(0.36, 0.66, broad));
	} else if (v_kind == 0 || v_kind == 11) {                                // masonry and rock: rain streaks, soot, moss
		float run = texture(soft_tex, vec3((v_pos.x + v_pos.z) * 0.19, v_pos.y * 0.012, 0.0)).a;
		float streak = smoothstep(0.50, 0.68, run) * (tread ? 0.0 : 1.0);
		alb *= 1.0 - 0.42 * streak * (0.6 + 0.4 * dither);
		alb *= mix(vec3(1.10, 1.0, 0.89), vec3(0.90, 0.98, 1.07), smoothstep(0.38, 0.64, broad));
		float grow = mask * 1.15 + (g.a - 0.5) * 0.9 + (broad - 0.5) * 0.9 - 0.42 + (tread ? 0.12 : 0.0);
		float mk = floor(clamp(grow * 3.0, 0.0, 1.0) * 3.0 + dither * 0.7) / 3.0;
		alb = mix(alb, mix(vec3(0.030, 0.042, 0.022), vec3(0.120, 0.135, 0.052), clamp(lum * 1.3 - 0.6, 0.0, 1.0)), clamp(mk, 0.0, 1.0) * 0.85);
		gloss = smoothstep(-0.25, -0.72, v_pos.y) * 0.6;
	} else if (v_kind == 3) {                                                 // iron: rust, a cold sky line and the glow of the fires
		float rust = smoothstep(0.44, 0.66, g.a * 0.75 + mask * 0.40 + (broad - 0.5) * 0.4);
		alb = mix(alb, vec3(0.175, 0.078, 0.042) * pow(lum, 1.3), rust * 0.66);
		gloss = (1.0 - rust) * 0.9;
	} else if (v_kind == 9) {
		gloss = 1.6;
	} else if (v_kind == 4) {                                                 // firebrick, sooty towards the top
		alb *= mix(1.0, 0.42, mask) * (0.75 + 0.5 * broad);
	}
	vec3 wn = n;
	if (an.y > max(an.x, an.z)) {
		wn = normalize(n + vec3(slope.x, 0.0, slope.y) * 0.62);
	} else if (an.x > an.z) {
		wn = normalize(n + vec3(0.0, -slope.y, slope.x) * 0.62);
	} else {
		wn = normalize(n + vec3(slope.x, -slope.y, 0.0) * 0.62);
	}
	// carve the grain with the light that is really there: sky from above, fire from the furnace side
	vec3 to_mouth = mouth - v_pos;
	float far = length(to_mouth);
	float side = dot(wn - n, to_mouth / max(far, 0.2));
	lit.r *= 1.0 + 0.9 * dot(wn - n, vec3(-0.35, 0.75, 0.30));
	lit.ba *= clamp(1.0 + 1.5 * side, 0.35, 1.9);
	vec3 amb = indoor(max(lit, vec4(0.0)));
	amb = sqrt(amb * amb + shade_floor * shade_floor * (0.55 + 0.45 * n.y) * (0.5 + 0.5 * lum));
	if (v_kind == 10) {                                                       // coals, panes, seams of the furnace
		float beat = 0.88 + 0.12 * sin(TIME * 3.1 + v_pos.x * 5.0 + v_pos.z * 3.0) * sin(TIME * 1.7 + v_pos.y * 4.0);
		float flow = soft(UV * 0.35 + vec2(0.0, -TIME * 0.05));
		float near = exp(-far * 1.6);
		add = tint * mask * (1.0 + heat * 0.9 * near) * mix(0.55, 1.35, flow) * beat * 1.45;
		add = mix(add, vec3(1.0, 0.60, 0.25) * mask * 1.25, smoothstep(0.50, 0.66, flow) * step(0.9, mask));
		alb *= 0.35;
	}
	if (gloss > 0.0) {                                                        // damp stone and metal pick up sky and fire
		vec3 r = reflect(-to_eye, wn);
		float up = smoothstep(0.15, 0.95, r.y);
		add += (v_kind == 9 ? tint * 1.6 : vec3(0.30)) * gloss * (sky_light * up * 0.42 * lit.r + (lit.b * fire_light + lit.a * pour_light) * 0.16 * (0.4 + 0.6 * max(dot(r, normalize(to_mouth + vec3(0.0, 0.4, 0.0))), 0.0)));
	}
	vec3 e = alb * amb + add;
	ALBEDO = alb;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 1.0;
	vec3 h = haze(vec3(0.0), v_pos, CAMERA_POSITION_WORLD);                  // the part of the air that lies in front of it
	float clear = haze(vec3(1.0), v_pos, CAMERA_POSITION_WORLD).r - h.r;
	EMISSION = e * clear + h;
	ALBEDO *= clear;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = dot(NORMAL, LIGHT);
		DIFFUSE_LIGHT += smoothstep(-0.02, 0.80, nl) * ATTENUATION * LIGHT_COLOR * drift(v_pos) / PI;
	} else {
		DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT) * 0.8 + 0.2, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
