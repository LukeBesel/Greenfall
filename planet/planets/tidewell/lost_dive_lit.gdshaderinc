// [tw-lost] Sun under water: the shadowed light carries the moving web. `gloss` and `wrap` come
// from the shader that includes this.
varying float gloss;
varying float wrap;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = mix(max(ndl, 0.0), clamp(ndl * 0.5 + 0.5, 0.0, 1.0), wrap);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI * (0.5 + web * 2.5);
	vec3 h = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 26.0) * gloss * ATTENUATION * LIGHT_COLOR * (0.3 + web);
}
