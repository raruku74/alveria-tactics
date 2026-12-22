// Sharp-bilinear: texel interiors stay flat, only the 1-screen-pixel border is anti-aliased.
// textureGrad keeps mip selection stable even though the snapped UV is discontinuous.
vec3 sample_sharp(sampler2D tex, vec2 uv, float grad_scale) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 tc = uv * size - 0.5;
	vec2 i = floor(tc);
	vec2 w = clamp((tc - i - 0.5) / max(fwidth(tc), vec2(0.001)) + 0.5, 0.0, 1.0);
	return textureGrad(tex, (i + w + 0.5) / size, dFdx(uv) * grad_scale, dFdy(uv) * grad_scale).rgb;
}
