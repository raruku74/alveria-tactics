// Shared by the three cut-ins: a picture placed by its eyes. Positions are canvas pixels.

uniform vec2 canvas = vec2(1920.0, 1080.0);
uniform sampler2D face_tex : filter_linear, repeat_disable;
uniform vec4 face_region = vec4(0.0, 0.0, 683.0, 1024.0); // texels: x, y, w, h
uniform vec2 face_eyes = vec2(300.0, 185.0);               // midpoint between the pupils, inside the region
uniform vec2 face_at = vec2(960.0, 480.0);                 // where that midpoint sits on the canvas
uniform float face_scale = 1.6;
uniform float face_turn = 0.0;
uniform bool face_flip = false;
uniform bool face_pixels = false;                          // enlarged sprite: keep hard texels
uniform vec3 theme : source_color = vec3(0.1, 0.3, 0.2);
uniform vec3 glow : source_color = vec3(0.4, 0.9, 0.6);

vec4 face(vec2 p) {
	vec2 q = p - face_at;
	float c = cos(face_turn);
	float s = sin(face_turn);
	q = vec2(c * q.x + s * q.y, -s * q.x + c * q.y) / face_scale;
	if (face_flip) {
		q.x = -q.x;
	}
	vec2 px = face_eyes + q;
	if (px.x < 0.5 || px.y < 0.5 || px.x > face_region.z - 0.5 || px.y > face_region.w - 0.5) {
		return vec4(0.0);
	}
	if (face_pixels) {
		px = floor(px) + 0.5;
	}
	return textureLod(face_tex, (face_region.xy + px) / vec2(textureSize(face_tex, 0)), 0.0);
}

// Smallest / largest coverage around a point: inner edge of the figure, and a sticker outline outside it.
vec2 face_edge(vec2 p, float r) {
	float lo = 1.0;
	float hi = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		float v = face(p + vec2(cos(a), sin(a)) * r).a;
		lo = min(lo, v);
		hi = max(hi, v);
	}
	return vec2(lo, hi);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
