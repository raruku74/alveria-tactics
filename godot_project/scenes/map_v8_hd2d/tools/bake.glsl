#[compute]
#version 450
// Light transport for the fortress: four channels per point.  x sky, y sunlight that has bounced, z fires, w molten iron.
layout(local_size_x = 64) in;
layout(set = 0, binding = 0, std430) readonly buffer Box { vec4 box[]; };          // two per node: low, high
layout(set = 0, binding = 1, std430) readonly buffer Tri { vec4 tri[]; };          // three per triangle: corner, edge, edge
layout(set = 0, binding = 2, std430) readonly buffer Idx { ivec4 idx[]; };
layout(set = 0, binding = 3, std430) buffer Rad { vec4 rad[]; };                   // light a corner gives back
layout(set = 0, binding = 4, std430) readonly buffer Pts { vec4 pts[]; };          // two per point: place, normal
layout(set = 0, binding = 5, std430) buffer Out { vec4 res[]; };                   // three per point: gathered light, direct light, direction + share of back faces
layout(set = 0, binding = 6, std430) readonly buffer Lamp { vec4 lamp[]; };        // two per light: place + energy, reach size channel
layout(set = 0, binding = 7, std430) readonly buffer Alb { float alb[]; };
layout(set = 0, binding = 8, std430) readonly buffer Lev { int lev[]; };           // first node of every level, then its count
layout(push_constant, std430) uniform Push { int base; int count; int rays; int seed; int mode; int depth; int lamps; int corners; vec4 sun; } u;

const float FAR = 1e9;
uint pcg(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
float rnd(inout uint s) { return float(pcg(s) >> 8u) / 16777216.0; }

float slab(int n, vec3 o, vec3 i, float far) {
	vec3 a = (box[n * 2].xyz - o) * i, b = (box[n * 2 + 1].xyz - o) * i, l = min(a, b), h = max(a, b);
	float t0 = max(max(l.x, l.y), max(l.z, 0.0)), t1 = min(min(h.x, h.y), min(h.z, far));
	return t0 <= t1 ? t0 : FAR;
}

// nearest hit; with any = true the first one will do
int trace(vec3 o, vec3 d, inout float far, bool any, out vec2 uv) {
	vec3 i = 1.0 / (d + vec3(equal(d, vec3(0.0))) * 1e-9);
	uint stack[64]; float near[64]; int sp = 0; int hit = -1; uv = vec2(0.0);
	near[0] = 0.0; stack[sp++] = 0u;
	while (sp > 0) {
		uint e = stack[--sp]; if (near[sp] > far) continue; int l = int(e >> 26u), n = int(e & 0x3ffffffu);
		if (l == u.depth) {
			for (int k = n * 4; k < n * 4 + 4; k++) {
				vec3 e1 = tri[k * 3 + 1].xyz, e2 = tri[k * 3 + 2].xyz, p = cross(d, e2); float det = dot(e1, p);
				if (abs(det) < 1e-12) continue;
				float q = 1.0 / det; vec3 s = o - tri[k * 3].xyz; float a = dot(s, p) * q; if (a < 0.0 || a > 1.0) continue;
				vec3 r = cross(s, e1); float b = dot(d, r) * q; if (b < 0.0 || a + b > 1.0) continue;
				float t = dot(e2, r) * q; if (t > 1e-4 && t < far) { far = t; hit = k; uv = vec2(a, b); if (any) return hit; }
			}
			continue;
		}
		int first = lev[(l + 1) * 2], cnt = lev[(l + 1) * 2 + 1]; float t[4]; int id[4]; int m = 0;
		for (int c = n * 4; c < min(n * 4 + 4, cnt); c++) { float x = slab(first + c, o, i, far); if (x < FAR) { int j = m++; while (j > 0 && t[j - 1] < x) { t[j] = t[j - 1]; id[j] = id[j - 1]; j--; } t[j] = x; id[j] = c; } }
		for (int c = 0; c < m && sp < 62; c++) { near[sp] = t[c]; stack[sp++] = (uint(l + 1) << 26u) | uint(id[c]); }
	}
	return hit;
}

void frame(vec3 n, out vec3 t, out vec3 b) { t = normalize(abs(n.y) < 0.9 ? cross(vec3(0, 1, 0), n) : cross(vec3(1, 0, 0), n)); b = cross(n, t); }

void main() {
	int g = int(gl_GlobalInvocationID.x); if (g >= u.count) return; g += u.base;
	if (u.mode == 2) { rad[g] = alb[g] * (res[g * 3] + vec4(0.0, res[g * 3 + 1].yzw)); return; }
	vec3 p = pts[g * 2].xyz, n = pts[g * 2 + 1].xyz; if (!(dot(n, n) > 0.2)) { res[g * 3] = vec4(0.0); res[g * 3 + 1] = vec4(0.0); res[g * 3 + 2] = vec4(0.0, 0.0, 0.0, 1.0); return; }
	uint s = uint(g) * 1973u + uint(u.seed) * 9277u + 26699u; pcg(s); vec3 o = p + n * 0.018; vec2 uv; vec3 t, b;
	if (u.mode == 0) {
		vec4 sum = vec4(0.0); vec3 way = vec3(0.0); float c = dot(n, -u.sun.xyz);
		if (c > 0.01) { frame(-u.sun.xyz, t, b); for (int k = 0; k < 6; k++) { float a = rnd(s) * 6.2832, r = sqrt(rnd(s)) * 0.02; float f = FAR; if (trace(o, normalize(-u.sun.xyz + (t * cos(a) + b * sin(a)) * r), f, true, uv) < 0) sum.y += c / 6.0; } }
		for (int l = 0; l < u.lamps; l++) {
			vec4 a = lamp[l * 2], q = lamp[l * 2 + 1]; vec3 v = a.xyz - p; float d = length(v); if (d > q.x) continue;
			float w = clamp(dot(n, v / max(d, 0.05)) * 0.92 + 0.08, 0.0, 1.0), k = d / q.x; k = 1.0 - k * k * k * k; w *= k * k * a.w / (0.22 + d * d * 0.62); if (w < 0.003) continue;
			float vis = 0.0; int ns = q.y > 0.1 ? 8 : 3;
			for (int j = 0; j < ns; j++) { vec3 x = a.xyz + (vec3(rnd(s), rnd(s), rnd(s)) * 2.0 - 1.0) * q.y - o; float f = length(x); vec3 dd = x / f; f -= 0.10 + q.y * 0.3; if (f < 0.02 || trace(o, dd, f, true, uv) < 0) vis += 1.0; }
			w *= vis / float(ns); if (q.z < 2.5) { sum.z += w; way += v / d * w; } else sum.w += w;
		}
		res[g * 3 + 1] = sum; res[g * 3 + 2].xyz = way; return;
	}
	frame(n, t, b); vec4 sum = vec4(0.0); float back = 0.0; float turn = rnd(s), lift = rnd(s);
	for (int k = 0; k < u.rays; k++) {
		int h = k + (u.seed - 1) * u.rays; float r = sqrt(fract(lift + float(h) * 0.7548776662)), a = 6.2831853 * fract(turn + float(h) * 0.5698402910); vec3 d = t * (cos(a) * r) + b * (sin(a) * r) + n * sqrt(max(0.0, 1.0 - r * r)); float f = FAR; int q = trace(o, d, f, false, uv);
		if (q < 0) { sum.x += d.y > 0.0 ? 0.60 + 0.55 * d.y : 0.24 + 0.36 * clamp(1.0 + d.y * 3.0, 0.0, 1.0); continue; }
		if (dot(cross(tri[q * 3 + 1].xyz, tri[q * 3 + 2].xyz), d) < 0.0) { back += f < 1.5 ? 1.0 : 0.0; continue; }     // clockwise is outside
		ivec4 c = idx[q]; sum += rad[c.x] * (1.0 - uv.x - uv.y) + rad[c.y] * uv.x + rad[c.z] * uv.y;
	}
	if (u.lamps > 0) { res[g * 3] = vec4(0.0); res[g * 3 + 2].w = 0.0; }                                     // first helping
	res[g * 3] += sum / float(u.rays) * u.sun.w; res[g * 3 + 2].w += back / float(u.rays) * u.sun.w;
}
