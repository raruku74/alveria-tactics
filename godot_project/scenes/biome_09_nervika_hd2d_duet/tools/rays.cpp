// The ray tracer behind bake.py: a small BVH over triangles, four threads, nothing to install but a C++ compiler.
// g++ -O3 -march=native -ffast-math -shared -fPIC -pthread rays.cpp -o rays.so      (bake.py does this by itself)
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <numeric>
#include <thread>
#include <vector>

struct V { float x, y, z; };
static inline V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V operator*(V a, float k) { return {a.x * k, a.y * k, a.z * k}; }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V cross(V a, V b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline V norm(V a) { float l = std::sqrt(std::max(dot(a, a), 1e-20f)); return a * (1.f / l); }

struct Node { float lo[3], hi[3]; int a, n; };                 // n > 0: leaf with triangles a .. a+n; n == 0: children a, a+1
struct Tri { V p, e1, e2; int id; float open; };              // open: the share of light that passes (foliage)
struct Hit { float t, u, v; int id; };

struct Scene {
	std::vector<Tri> tri;
	std::vector<Node> node;
};

static uint32_t mix(uint32_t h) { h ^= h >> 16; h *= 0x7feb352dU; h ^= h >> 15; h *= 0x846ca68bU; h ^= h >> 16; return h; }
struct Rng { uint32_t s; float f() { s = s * 1664525u + 1013904223u; return (mix(s) >> 8) * (1.f / 16777216.f); } };

static void build(Scene &S) {
	int m = (int)S.tri.size();
	std::vector<V> lo(m), hi(m), ce(m);
	for (int i = 0; i < m; i++) {
		V a = S.tri[i].p, b = a + S.tri[i].e1, c = a + S.tri[i].e2;
		lo[i] = {std::min({a.x, b.x, c.x}), std::min({a.y, b.y, c.y}), std::min({a.z, b.z, c.z})};
		hi[i] = {std::max({a.x, b.x, c.x}), std::max({a.y, b.y, c.y}), std::max({a.z, b.z, c.z})};
		ce[i] = (lo[i] + hi[i]) * .5f;
	}
	std::vector<int> ix(m); std::iota(ix.begin(), ix.end(), 0);
	S.node.reserve(m * 2 + 2); S.node.push_back({});
	struct Job { int node, a, b; }; std::vector<Job> st{{0, 0, m}};
	while (!st.empty()) {
		Job j = st.back(); st.pop_back();
		float L[3] = {1e30f, 1e30f, 1e30f}, H[3] = {-1e30f, -1e30f, -1e30f}, cl[3] = {1e30f, 1e30f, 1e30f}, ch[3] = {-1e30f, -1e30f, -1e30f};
		for (int k = j.a; k < j.b; k++) for (int q = 0; q < 3; q++) {
			int i = ix[k]; L[q] = std::min(L[q], (&lo[i].x)[q]); H[q] = std::max(H[q], (&hi[i].x)[q]); cl[q] = std::min(cl[q], (&ce[i].x)[q]); ch[q] = std::max(ch[q], (&ce[i].x)[q]);
		}
		Node &N = S.node[j.node]; std::copy(L, L + 3, N.lo); std::copy(H, H + 3, N.hi);
		int cnt = j.b - j.a, best = -1, cut = 0; float cost = cnt * 1.f;
		auto area = [](const float *l, const float *h) { float a = h[0] - l[0], b = h[1] - l[1], c = h[2] - l[2]; return a * b + b * c + c * a; };
		float whole = std::max(area(L, H), 1e-20f); const int B = 16;
		if (cnt > 3) for (int q = 0; q < 3; q++) {
			float w = ch[q] - cl[q]; if (w < 1e-7f) continue;
			struct Bin { float l[3] = {1e30f, 1e30f, 1e30f}, h[3] = {-1e30f, -1e30f, -1e30f}; int n = 0; } bin[B];
			for (int k = j.a; k < j.b; k++) { int i = ix[k], b = std::min(B - 1, (int)(((&ce[i].x)[q] - cl[q]) / w * B)); bin[b].n++; for (int r = 0; r < 3; r++) { bin[b].l[r] = std::min(bin[b].l[r], (&lo[i].x)[r]); bin[b].h[r] = std::max(bin[b].h[r], (&hi[i].x)[r]); } }
			float ra[B]; int rn[B]; float l[3] = {1e30f, 1e30f, 1e30f}, h[3] = {-1e30f, -1e30f, -1e30f}; int n = 0;
			for (int b = B - 1; b > 0; b--) { n += bin[b].n; for (int r = 0; r < 3; r++) { l[r] = std::min(l[r], bin[b].l[r]); h[r] = std::max(h[r], bin[b].h[r]); } ra[b] = n ? area(l, h) : 0; rn[b] = n; }
			for (int r = 0; r < 3; r++) { l[r] = 1e30f; h[r] = -1e30f; } n = 0;
			for (int b = 0; b < B - 1; b++) { n += bin[b].n; for (int r = 0; r < 3; r++) { l[r] = std::min(l[r], bin[b].l[r]); h[r] = std::max(h[r], bin[b].h[r]); }
				if (!n || !rn[b + 1]) continue; float c = .8f + (area(l, h) * n + ra[b + 1] * rn[b + 1]) / whole; if (c < cost) { cost = c; best = q; cut = b; } }
		}
		int mid;
		if (best < 0) { if (cnt <= 8) { N.a = j.a; N.n = cnt; continue; } mid = (j.a + j.b) / 2; }
		else { float w = ch[best] - cl[best], o = cl[best]; mid = (int)(std::partition(ix.begin() + j.a, ix.begin() + j.b, [&](int i) { return std::min(B - 1, (int)(((&ce[i].x)[best] - o) / w * B)) <= cut; }) - ix.begin()); }
		int c = (int)S.node.size(); N.a = c; N.n = 0; S.node.push_back({}); S.node.push_back({}); st.push_back({c, j.a, mid}); st.push_back({c + 1, mid, j.b});
	}
	std::vector<Tri> t(m); for (int i = 0; i < m; i++) t[i] = S.tri[ix[i]]; S.tri.swap(t);
}

// Nearest hit, or with any = true just whether something stands in the way.
static bool trace(const Scene &S, V o, V d, float far, Hit &h, bool any, uint32_t salt) {
	float inv[3] = {1.f / (std::fabs(d.x) < 1e-9f ? 1e-9f : d.x), 1.f / (std::fabs(d.y) < 1e-9f ? 1e-9f : d.y), 1.f / (std::fabs(d.z) < 1e-9f ? 1e-9f : d.z)};
	const float *O = &o.x; h.t = far; h.id = -1; int st[96], sp = 0, cur = 0;
	auto box = [&](const Node &n) { float t0 = 0, t1 = h.t; for (int q = 0; q < 3; q++) { float a = (n.lo[q] - O[q]) * inv[q], b = (n.hi[q] - O[q]) * inv[q]; t0 = std::max(t0, std::min(a, b)); t1 = std::min(t1, std::max(a, b)); } return t0 <= t1 ? t0 : 1e30f; };
	if (box(S.node[0]) > 1e29f) return false;
	for (;;) {
		const Node &n = S.node[cur];
		if (n.n) {
			for (int k = n.a; k < n.a + n.n; k++) {
				const Tri &t = S.tri[k]; V p = cross(d, t.e2); float det = dot(t.e1, p); if (std::fabs(det) < 1e-12f) continue; float iv = 1.f / det; V s = o - t.p; float u = dot(s, p) * iv; if (u < 0 || u > 1) continue;
				V q = cross(s, t.e1); float v = dot(d, q) * iv; if (v < 0 || u + v > 1) continue; float tt = dot(t.e2, q) * iv; if (tt < 1e-4f || tt >= h.t) continue;
				if (t.open > 0 && (mix(salt ^ (uint32_t)(t.id * 2654435761u)) >> 8) * (1.f / 16777216.f) < t.open) continue;
				h.t = tt; h.u = u; h.v = v; h.id = t.id; if (any) return true;
			}
		} else {
			float a = box(S.node[n.a]), b = box(S.node[n.a + 1]); int x = n.a, y = n.a + 1; if (a > b) { std::swap(a, b); std::swap(x, y); }
			if (a < 1e29f) { if (b < 1e29f) st[sp++] = y; cur = x; continue; }
		}
		if (!sp) break; cur = st[--sp];
	}
	return h.id >= 0;
}

template <class F> static void spread(int n, F f) {
	int k = std::max(1u, std::thread::hardware_concurrency()); std::atomic<int> next{0}; std::vector<std::thread> T; const int step = 512;
	for (int i = 0; i < k; i++) T.emplace_back([&] { for (;;) { int a = next.fetch_add(step); if (a >= n) return; for (int j = a; j < std::min(n, a + step); j++) f(j); } });
	for (auto &t : T) t.join();
}

static float sky(V d) { return d.y > 0 ? .62f + .55f * d.y : .20f + .25f * std::max(0.f, 1 + d.y * 3); }

extern "C" {
void *scene_new(const float *v, const int *f, const float *open, int m) {
	Scene *S = new Scene; S->tri.resize(m); const V *P = (const V *)v;
	for (int i = 0; i < m; i++) { V a = P[f[i * 3]], b = P[f[i * 3 + 1]], c = P[f[i * 3 + 2]]; S->tri[i] = {a, b - a, c - a, i, open ? open[i] : 0.f}; }
	build(*S); return S;
}
void scene_free(void *s) { delete (Scene *)s; }

void first_hit(void *s, const float *o, const float *d, int n, float *t, int *id) { const Scene &S = *(Scene *)s; spread(n, [&](int i) { Hit h; trace(S, ((V *)o)[i], ((V *)d)[i], 1e30f, h, false, i); t[i] = h.t; id[i] = h.id; }); }

// Sun (out 0, share that is lit) and lanterns (out 1). lamps: x y z energy reach size
void direct(void *s, const float *pos, const float *nor, int n, const float *sun, const float *lamps, int nl, int sun_rays, int lamp_rays, float *out) {
	const Scene &S = *(Scene *)s; V su = norm({-sun[0], -sun[1], -sun[2]}); V a = norm(cross(su, {0, 1, 0})), b = cross(su, a);
	spread(n, [&](int i) {
		V p = ((V *)pos)[i], N = ((V *)nor)[i], o = p + N * .02f; Rng r{mix(i * 7 + 13)}; Hit h; float l = std::max(0.f, dot(N, su)), w = 0;
		if (l > .01f) { int ok = 0; for (int k = 0; k < sun_rays; k++) { float q = 6.2832f * r.f(), m = std::sqrt(r.f()) * .012f; ok += !trace(S, o, norm(su + a * (std::cos(q) * m) + b * (std::sin(q) * m)), 1e30f, h, true, r.s); } l *= ok / (float)sun_rays; }
		for (int k = 0; k < nl; k++) {
			const float *L = lamps + k * 6; V c{L[0], L[1], L[2]}, q = c - p; float d = std::sqrt(dot(q, q)); if (d > L[4]) continue; float e = d / L[4]; e = 1 - e * e * e * e;
			float f = std::min(1.f, std::max(0.f, dot(N, q) / std::max(d, .05f) * .92f + .08f)) * e * e * L[3] / (.30f + d * d * .62f); if (f < .003f) continue; int ok = 0;
			for (int j = 0; j < lamp_rays; j++) { V t{c.x + (r.f() * 2 - 1) * L[5], c.y + (r.f() * 2 - 1) * L[5] * 1.4f, c.z + (r.f() * 2 - 1) * L[5]}; V u = t - o; float g = std::sqrt(dot(u, u)); ok += !trace(S, o, u * (1 / g), std::max(g - L[5] * 1.5f - .06f, .02f), h, true, r.s); }
			w += f * ok / lamp_rays;
		}
		out[i * 2] = l; out[i * 2 + 1] = w;
	});
}

// Light that arrives from all sides. rad: four channels per vertex of f; triangles from "water" on are the lake ice. out: sky, noon sun bounced, lamps, evening sun bounced
void gather(void *s, const float *pos, const float *nor, int n, int rays, const int *f, const float *fn, const float *rad, int water, int seed, float *out) {
	const Scene &S = *(Scene *)s; std::vector<V> H(rays);
	for (int i = 0; i < rays; i++) { float u = (i + .5f) / rays, c = std::sqrt(1 - u), t = std::sqrt(std::max(0.f, 1 - c * c)), q = i * 2.399963f; H[i] = {std::cos(q) * t, std::sin(q) * t, c}; }
	spread(n, [&](int i) {
		V p = ((V *)pos)[i], N = ((V *)nor)[i]; Rng r{mix(i * 31 + seed)}; float q = 6.2832f * r.f(), cq = std::cos(q), sq = std::sin(q); V T0 = norm(cross(std::fabs(N.y) < .9f ? V{0, 1, 0} : V{1, 0, 0}, N)), B0 = cross(N, T0), T = T0 * cq + B0 * sq, B = B0 * cq - T0 * sq, o = p + N * .025f; float a[4] = {0, 0, 0, 0};
		for (int k = 0; k < rays; k++) {
			V d = T * H[k].x + B * H[k].y + N * H[k].z; Hit h;
			if (!trace(S, o, d, 1e30f, h, false, r.s + k * 977)) { a[0] += sky(d); continue; }
			if (h.id >= water) { a[0] += d.y > 0 ? sky(d) * .9f : .22f; continue; }
			const float *m = fn + h.id * 3; if (m[0] * d.x + m[1] * d.y + m[2] * d.z > 0) continue;
			const int *g = f + h.id * 3; float w0 = 1 - h.u - h.v; for (int c = 0; c < 4; c++) a[c] += rad[g[0] * 4 + c] * w0 + rad[g[1] * 4 + c] * h.u + rad[g[2] * 4 + c] * h.v;
		}
		for (int c = 0; c < 4; c++) out[i * 4 + c] = a[c] / rays;
	});
}

// Which triangles can the battle camera ever see? tri: corners and middle pulled in a little (7 points each), nor: face normals, dir: ways of looking.
void seen(void *s, const float *pts, const float *nor, int n, const float *dir, int nd, float near_, unsigned char *out) {
	const Scene &S = *(Scene *)s; const V *P = (const V *)pts, *N = (const V *)nor, *D = (const V *)dir;
	spread(n, [&](int i) {
		out[i] = 0; Hit h;
		for (int k = 0; k < nd && !out[i]; k++) { if (dot(N[i], D[k]) > -.015f) continue; V b = D[k] * -1.f; for (int q = 0; q < 7; q++) if (!trace(S, P[i * 7 + q] + b * .004f + N[i] * .003f, b, near_, h, true, 0)) { out[i] = 1; break; } }
	});
}

// Puts triangles into an order that a graphics card's vertex cache likes (Sander, Nehab, Barczak 2007).
void tipsy(int *f, int m, int nv, int cache) {
	std::vector<int> live(nv, 0), off(nv + 1, 0), adj(m * 3), stamp(nv, 0), dead, out, cand; std::vector<char> done(m, 0); out.reserve(m * 3);
	for (int i = 0; i < m * 3; i++) live[f[i]]++; for (int i = 0; i < nv; i++) off[i + 1] = off[i] + live[i]; { std::vector<int> p(off.begin(), off.end() - 1); for (int i = 0; i < m * 3; i++) adj[p[f[i]]++] = i / 3; }
	int time = cache + 1, cur = 0, fan = nv ? 0 : -1;
	while (fan >= 0) {
		cand.clear();
		for (int k = off[fan]; k < off[fan + 1]; k++) { int t = adj[k]; if (done[t]) continue; done[t] = 1; for (int q = 0; q < 3; q++) { int v = f[t * 3 + q]; out.push_back(v); dead.push_back(v); cand.push_back(v); live[v]--; if (time - stamp[v] > cache) stamp[v] = time++; } }
		int best = -1, bp = -1; for (int v : cand) if (live[v] > 0) { int p = 0; if (time - stamp[v] + 2 * live[v] <= cache) p = time - stamp[v]; if (p > bp) { bp = p; best = v; } }
		if (best < 0) { while (!dead.empty()) { int d = dead.back(); dead.pop_back(); if (live[d] > 0) { best = d; break; } } while (best < 0 && cur < nv) { if (live[cur] > 0) best = cur; cur++; } }
		fan = best;
	}
	std::copy(out.begin(), out.end(), f);
}
}
