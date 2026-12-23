// One shared description of "where is it frozen", evaluated in world space by every surface that can
// freeze (stone overlay, water). CastDirector writes these uniforms; nothing else has to know the spell.

uniform vec3 frost_from = vec3(0.0);
uniform vec3 frost_to = vec3(1.0, 0.0, 0.0);
uniform float frost_front = -9.0;   // metres the freezing edge has travelled from frost_from
uniform float frost_width = 0.0;    // half width of the frozen lane
uniform float frost_burst = 0.0;    // radius around frost_to
uniform float frost_amount = 0.0;   // 1 = frozen, 0 = thawed
uniform float frost_fresh = 0.0;    // glow of the travelling edge
uniform float frost_spread = 1.0;   // per surface: water freezes further than stone
uniform sampler2D frost_noise : filter_linear, repeat_enable;

/// Metres inside the frozen area (negative = not frozen).
float frost_depth(vec2 p) {
	if (frost_amount <= 0.001) {
		return -9.0;
	}
	vec2 axis = frost_to.xz - frost_from.xz;
	axis /= max(length(axis), 0.001);
	vec2 q = p - frost_from.xz;
	float along = dot(q, axis);
	float side = abs(q.x * axis.y - q.y * axis.x);
	float jag = (texture(frost_noise, p * 0.21).r - 0.5) * 1.7 + (texture(frost_noise, p * 0.83 + 0.37).r - 0.5) * 0.7;
	float head = frost_front - along;
	float lane = frost_width * frost_spread * (1.0 - exp(-max(head, 0.0) * 1.15)) - side + jag * 0.75;
	lane = min(lane, min(head + jag * 0.85, along + 0.55 + jag * 0.45));
	float ring = frost_burst > 0.0 ? frost_burst - distance(p, frost_to.xz) + jag * 0.60 : -9.0;
	float thaw = 1.0 - frost_amount;
	return max(lane, ring) - thaw * (0.5 + 3.4 * thaw) * (0.55 + texture(frost_noise, p * 0.47 + 0.11).r);
}
