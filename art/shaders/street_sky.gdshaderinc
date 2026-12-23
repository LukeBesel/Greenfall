// Wet asphalt and the concrete quay mirror the same sky as the river.
// SphereWater supplies its daylight mix, low sun and direction. The wide
// horizon band follows the view. The shadowed GGX light supplies the glint.
uniform vec4 pavement_horizon : source_color = vec4(0.0);
uniform vec4 pavement_zenith : source_color = vec4(0.0);
uniform vec4 pavement_sun = vec4(0.0);

vec3 street_reflection(vec3 eye, vec3 normal, mat4 inv_view, float coverage) {
	if (coverage <= 0.001) {
		return vec3(0.0);
	}
	float incidence = clamp(dot(eye, normal), 0.0, 1.0);
	vec3 ray = mat3(inv_view) * reflect(-eye, normal);
	float low = pavement_horizon.a;
	float day = pavement_zenith.a;
	float sky_mix = mix(0.19, 0.06, low) + mix(0.7, 0.85, low) * smoothstep(0.0, 0.72, incidence);
	vec3 sky = mix(pavement_horizon.rgb, pavement_zenith.rgb, sky_mix);
#ifdef WET_ASPHALT
	// Thin water over dark ground shows the sky nearly grey. Its bare blue read
	// as spilled paint, so only a trace of it stays. The low sun keeps its amber.
	sky = mix(sky, vec3(dot(sky, vec3(0.3, 0.5, 0.2))) * vec3(0.98, 1.0, 1.03), 0.82);
#endif
	// A warm reflection broadly aligned with the opening in the clouds.
	// No added sun disc, so a building's shadow still interrupts the glint.
	float towards = smoothstep(0.42, 0.99, dot(ray, pavement_sun.xyz));
	vec3 amber = mix(pavement_horizon.rgb, vec3(1.0, 0.65, 0.34), 0.59);
	sky = mix(sky, amber, low * pavement_sun.w * towards * 0.79);
	float grazing = 1.0 - incidence;
	float fresnel = 0.121 + 0.59 * grazing * grazing * grazing;
	return sky * (coverage * fresnel * mix(0.72, 1.0, day));
}
