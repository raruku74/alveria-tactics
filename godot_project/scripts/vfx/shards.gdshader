shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, shadows_disabled, fog_disabled;

// Faceted, rapidly cooling particles. Steel chips fan out along a slash, prisms jump with
// the shock front in a discharge. Project the launch velocity to stretch each hot fragment.
uniform float age;
uniform bool fire;
uniform vec3 caster;
varying float fade;
varying float speed;
varying float flint;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float t = max(0.0, age - 0.04 * s.z);
	float a = s.x * TAU;
	float travel = 1.0 - exp(-3.4 * t);
	float height = 0.12 + 0.88 * abs(sin(a));
	vec3 axis = vec3(cos(a), sin(a) * 0.78 + 0.26, 0.0);
	if (fire) { axis.x -= sign(dot(caster, INV_VIEW_MATRIX[0].xyz)) * 0.39; }
	float depth = (s.z - 0.48) * 2.0;
	vec3 dx = INV_VIEW_MATRIX[0].xyz;
	vec3 dy = INV_VIEW_MATRIX[1].xyz;
	vec3 dz = INV_VIEW_MATRIX[2].xyz;
	vec3 center = vec3(0.0, 0.36, 0.0) + dz * 0.22;
	float r = (0.45 + 0.72 * s.y) + (0.65 + 1.13 * s.w) * travel;
	center += (dx * axis.x + dy * axis.y + dz * depth * 0.48) * r;
	center.y = max(0.052, center.y + t * 1.53 * height - 4.9 * t * t);
	float angle = atan(axis.y, axis.x) + (s.w - 0.5) * t * 12.0;
	vec3 along = dx * cos(angle) + dy * sin(angle);
	vec3 across = -dx * sin(angle) + dy * cos(angle);
	fade = 1.0 - smoothstep(0.05, 0.41 + 0.36 * s.z, age);
	speed = 1.0 - smoothstep(0.0, 0.18, age);
	flint = s.w;
	float size = (0.029 + s.w * 0.056) * sqrt(fade);
	float stretch = 1.55 + 5.6 * speed * step(s.w, 0.77);
	VERTEX = center + (along * VERTEX.x * stretch + across * VERTEX.y) * size;
	vec3 separation = VERTEX - (caster + vec3(0.0, 0.65, 0.0));
	fade *= smoothstep(0.12, 0.35, length(vec2(dot(dx, separation), dot(dy, separation))));
}

void fragment() {
	vec2 v = UV * 2.0 - 1.0;
	float d = abs(v.x) + abs(v.y) * (1.0 + 0.42 * v.x);
	if (d > 1.0 || fade <= 0.01) { discard; }
	vec3 cold = fire ? vec3(1.0, 0.095, 0.016) : vec3(0.28, 0.065, 1.0);
	vec3 mid = fire ? vec3(1.0, 0.59, 0.036) : vec3(0.07, 0.67, 1.0);
	float facet = 0.77 - d * 0.52 + v.y * 0.50 + speed * 0.27 - 0.18 * flint;
	vec3 c = mix(cold, mid, step(0.49, facet));
	ALBEDO = mix(c, vec3(0.99, 1.0, 0.96), step(0.76, facet));
	ALPHA = fade;
}
