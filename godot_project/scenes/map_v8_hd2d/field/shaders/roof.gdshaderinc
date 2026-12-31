// Houses that stand in front of somebody: above the cut, roof and walls dissolve dot by dot (OPAQUE CUTOUT, discard only). world/roofs.gd
// fills in which house is open and how far.
uniform vec4 roof_at[8];                     // x0, x1, z0, z1
uniform float roof_gone[8];                  // 0 whole .. 1 open
uniform float roof_cut = 0.55;               // what stays of the walls, metres
uniform bool roof_any = false;

float roof_share(vec3 p) {
	float out_ = 0.0;
	if (roof_any && p.y > roof_cut) {
		for (int i = 0; i < 8; i++) {
			if (roof_gone[i] > 0.0 && p.x > roof_at[i].x && p.x < roof_at[i].y && p.z > roof_at[i].z && p.z < roof_at[i].w) {
				out_ = max(out_, roof_gone[i]);
			}
		}
	}
	return out_;
}

// The bright line along the top of what stays of a wall.
float roof_brink(vec3 p) {
	return roof_any && p.y > roof_cut - 0.035 ? roof_share(vec3(p.x, roof_cut + 0.01, p.z)) : 0.0;
}
