shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Alveria Tactics — Octopath / Triangle Strategy Grade Sharp-Bilinear 3D Prop Shader
// Keeps every low-res pixel-art texel razor-sharp inside the texel block while
// anti-aliasing ONLY the 1-screen-pixel boundary -> zero shimmering on camera pan/zoom!

uniform sampler2D albedo_tex : source_color, filter_linear, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.55;
uniform float matte_roughness : hint_range(0.0, 1.0) = 0.86;
uniform float matte_specular : hint_range(0.0, 1.0) = 0.18;
uniform bool use_sharp_bilinear = true;
uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

vec3 sample_sharp_bilinear(sampler2D tex, vec2 uv) {
	vec2 tex_size = vec2(textureSize(tex, 0));
	vec2 tc = uv * tex_size - 0.5;
	vec2 i = floor(tc);
	vec2 f = tc - i;
	vec2 fw = max(fwidth(tc), vec2(0.001));
	vec2 w = clamp((f - 0.5) / fw + 0.5, 0.0, 1.0);
	vec2 sharp_uv = (i + w + 0.5) / tex_size;
	return texture(tex, sharp_uv).rgb;
}

void fragment() {
	vec3 col;
	if (use_sharp_bilinear) {
		col = sample_sharp_bilinear(albedo_tex, UV);
	} else {
		col = texture(albedo_tex, UV).rgb;
	}
	ALBEDO = col * albedo_tint.rgb;
	METALLIC = 0.0;
	ROUGHNESS = matte_roughness;
	SPECULAR = matte_specular;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
