shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloth : source_color, filter_linear_mipmap;
varying vec3 local;
void vertex() {
	local = VERTEX;
	float free_edge = smoothstep(0.02,0.07,abs(VERTEX.x))*(1.0-smoothstep(0.65,0.92,VERTEX.y));
	VERTEX.z += free_edge * 0.03 * sin(3.8*TIME + VERTEX.y*12.0 + VERTEX.x*7.0);
}
void fragment() {
	vec3 c = texture(cloth, UV).rgb;
	float x = abs(local.x);
	float y = local.y;
	if (c.b>0.42 && y<0.92) {
		float d = x*1.7 + abs(y-0.66);
		bool braid = abs(x-0.125)<0.005 || abs(y-0.365)<0.007;
		bool crest = (d<0.116 && d>0.088) || d<0.045 || (x<0.007 && abs(y-0.64)<0.177);
		c *= braid || crest ? vec3(1.0,0.81,0.36) : vec3(0.74,0.10,0.15);
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
