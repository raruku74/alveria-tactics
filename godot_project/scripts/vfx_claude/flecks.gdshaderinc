// Unpacks the parameter block written by Kit.fleck() and integrates the flight in closed form, so any moment can be
// drawn directly (rewind, slow motion and hit-stop are free). Use with skip_vertex_transform.

uniform float clock = -1.0;

struct Fleck {
	vec3 pos;
	vec3 vel;
	float size;
	float age;   // seconds, negative = not born
	float k;     // 0..1 over its life
	float rnd;
};

Fleck unpack_fleck(mat4 m, float now, float floor_y) {
	Fleck f;
	vec3 v0 = m[0].xyz;
	f.size = m[1].x;
	f.age = now - m[1].y;
	f.k = clamp(f.age / max(m[1].z, 0.001), 0.0, 1.0);
	f.rnd = m[2].x;
	float drag = max(m[2].y, 0.001);
	float g = m[2].z;
	float t = max(f.age, 0.0);
	float e = exp(-drag * t);
	f.pos = m[3].xyz + v0 * (1.0 - e) / drag;
	f.vel = v0 * e;
	f.pos.y -= g * (t / drag - (1.0 - e) / (drag * drag));
	f.vel.y -= g * (1.0 - e) / drag;
	if (f.pos.y < floor_y) {          // comes to rest instead of sinking
		f.pos.y = floor_y;
		f.vel = vec3(f.vel.x * 0.15, 0.0, f.vel.z * 0.15);
	}
	return f;
}

/// 0 outside the life span: multiply the quad size with it so dead flecks cost nothing.
float fleck_alive(Fleck f) {
	return step(0.0, f.age) * step(f.k, 0.999);
}
