shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

uniform float age;
uniform float life;
uniform vec4 hue : source_color;
uniform vec3 direction;
uniform float force;
varying float alpha;
varying float heat;
varying float grain;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 x = INV_VIEW_MATRIX[0].xyz;
	vec3 y = INV_VIEW_MATRIX[1].xyz;
	vec3 z = INV_VIEW_MATRIX[2].xyz;
	float a = seed.x * TAU;
	float t = age + 0.062 - 0.12 * seed.z * seed.z;
	float k = clamp(t / (life * (0.62 + 0.38 * seed.y)), 0.0, 1.0);
	float reach = (0.34 + 0.86 * seed.y) * force;
	vec3 heading = x * cos(a) + y * sin(a) + direction * (0.44 + seed.z * 0.37);
	vec3 p = heading * reach * (1.0 - pow(1.0 - k, 2.55));
	p.y += (0.21 - 0.52 * k) * k;
	p += z * (0.15 + seed.w * 0.11);
	// No undirected velocity is normalised on a degenerate camera axis.
	vec3 along = heading - z * dot(heading, z);
	along = length(along) < 0.0001 ? y : normalize(along);
	vec3 across = cross(z, along);
	float w = 0.014 + 0.024 * seed.w;
	float h = (1.0 - k) * (1.0 - k) * (0.08 + 0.25 * seed.y) + 0.016;
	grain = seed.w;
	if (grain > 0.76) { h = w * 1.33; }
	VERTEX = p + across * VERTEX.x * w + along * VERTEX.y * h;
	alpha = step(0.0, t) * (1.0 - smoothstep(0.5, 1.0, k));
	heat = 1.24 - k - 0.46 * seed.z;
}

void fragment() {
	vec2 q = abs(2.0 * UV - 1.0);
	if (q.x + q.y > 1.0 || alpha < 0.03) { discard; }
	vec3 metal = mix(hue.rgb, vec3(1.0, 0.52, 0.10), step(0.61, grain));
	ALBEDO = mix(metal, vec3(1.0, 0.98, 0.83), step(0.82, heat - 0.14 * q.x));
	ALPHA = alpha;
}
