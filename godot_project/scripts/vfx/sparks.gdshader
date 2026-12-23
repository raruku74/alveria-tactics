shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;

uniform bool fire;
uniform vec3 caster;
uniform bool gather;
uniform float age;

varying float heat;
varying float kind;
varying float alpha;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float angle = seed.x * TAU;
	float t = age + 0.116 - seed.z * seed.z * (fire ? 0.36 : 0.32);
	float life = (fire ? 0.52 : 0.26) + seed.y * 0.48;
	vec3 p;
	vec3 v;
	float width = 0.013 + pow(seed.w, 4.0) * 0.022;
	if (gather) {
		t = age - seed.z * 0.48;
		life = 0.38 + 0.28 * seed.y;
		float k = clamp(t / life, 0.0, 1.0);
		float r = (0.40 + seed.w * 0.8) * (1.0 - k);
		float a = angle + 2.4 * k;
		p = vec3(cos(a) * r, 0.06 + k * (fire ? 0.68 : 0.99), sin(a) * r);
		v = vec3(-sin(a) - cos(a), 1.5, cos(a) - sin(a));
		width *= 0.75;
	} else {
		float vel = 1.6 + 8.6 * seed.y;
		float up = (fire ? 1.45 : 0.75) + 5.8 * fract(seed.x * 37.3);
		v = vec3(cos(angle), 0.0, sin(angle)) * vel * (fire ? 0.74 : 1.0);
		float drag = 2.45;
		p = v * (1.0 - exp(-t * drag)) / drag;
		v *= exp(-t * drag);
		float g = fire ? 5.5 : 14.7;
		p.y = 0.19 + t * (up - 0.5 * t * g);
		v.y = up - g * t;
		if (fire) {
			p.x += 0.18 * sin(t * 9.0 + angle) * smoothstep(0.1, 0.5, t);
			p.y += 0.22 * seed.z;
		} else if (p.y < 0.0) {
			p.y = max(0.016, -p.y * 0.04);
			v.y = 0.0;
		}
	}
	heat = clamp(1.08 - t / life - 0.29 * seed.w, 0.0, 1.0);
	alpha = step(0.0, t) * (1.0 - smoothstep(life * 0.50, life, t));
	kind = seed.w;
	if (gather) {
		alpha *= smoothstep(0.0, 0.15, t);
		heat = 1.0 - heat;
	}
	// Project velocity onto the view plane. The tips elongate on launch, then break into dots.
	vec3 camera_x = INV_VIEW_MATRIX[0].xyz;
	vec3 camera_y = INV_VIEW_MATRIX[1].xyz;
	vec3 axis = normalize(camera_y * (dot(v, camera_y) + 0.0001) + camera_x * dot(v, camera_x));
	vec3 side = cross(axis, INV_VIEW_MATRIX[2].xyz);
	float stretch = 1.0 + (1.0 - smoothstep(0.0, 0.35, t)) * (kind < 0.56 ? 11.0 : 1.6);
	if (kind > 0.89) {
		width *= 1.31;
		stretch = 1.15;
		axis = camera_y;
		side = camera_x;
	}
	VERTEX = p + (side * VERTEX.x + axis * VERTEX.y * stretch) * width * 2.0;
	if (!gather) {
		vec3 separation = VERTEX - (caster + vec3(0.0, 0.65, 0.0));
		alpha *= smoothstep(0.16, 0.32, length(vec2(dot(camera_x, separation), dot(camera_y, separation))));
	}
}

void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float d = kind > 0.89 ? min(q.x, q.y) * 1.7 + max(q.x, q.y) : q.x + 0.56 * q.y;
	if (d > 1.0 || alpha < 0.02) { discard; }
	vec3 edge = fire ? vec3(1.0, 0.12, 0.018) : vec3(0.34, 0.19, 1.0);
	vec3 body = fire ? vec3(1.0, 0.66, 0.08) : vec3(0.22, 0.76, 1.0);
	float hot = heat - d * 0.30;
	ALBEDO = mix(mix(edge, body, step(0.25, hot)), vec3(1.0, 0.97, 0.87), step(0.65, hot));
	ALPHA = alpha;
}
