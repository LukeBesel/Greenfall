shader_type spatial;
// Shared by the town, the fields and the driveways. Repairs restore the
// colour and shine of the enamel without changing the finish on the tyres.
varying vec4 tint;
varying vec3 finish;
varying float height;

void vertex() {
	height = VERTEX.y;
	bool paint = CUSTOM0.r > 0.99;
	bool glass = CUSTOM0.b > 0.99 && !paint;
	bool steel = distance(CUSTOM0.rgb, vec3(0.616, 0.647, 0.643)) < 0.01;
	finish = vec3(float(paint), float(glass), float(steel));
	tint = vec4(paint ? INSTANCE_CUSTOM.rgb : CUSTOM0.rgb, INSTANCE_CUSTOM.a);
}

void fragment() {
	float restored = tint.a;
	float grazing = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 base = tint.rgb;
	float rough = 0.65;
	float metal = 0.0;
	if (finish.y > 0.5) {
		float sky = smoothstep(0.85, 1.82, height);
		base = mix(vec3(0.065, 0.125, 0.17), vec3(0.43, 0.57, 0.65),
			clamp(sky * 0.76 + grazing * grazing, 0.0, 0.94));
		rough = mix(0.24, 0.13, restored);
		metal = 0.35;
	} else if (finish.x > 0.5) {
		float lightness = dot(base, vec3(0.21, 0.72, 0.07));
		vec3 faded = mix(base, vec3(lightness), 0.19) * 0.91;
		base = mix(faded, base, restored);
		// Soft falloff towards the rocker panel. No texture projected
		// over the paint, windows or rubber at any viewing distance.
		base *= mix(0.81, 1.0, smoothstep(0.25, 0.99, height));
		rough = mix(0.44, 0.23, restored);
		metal = 0.26;
	} else if (finish.z > 0.5) {
		rough = 0.34;
		metal = 0.65;
	}
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	ROUGHNESS = rough;
	METALLIC = metal;
}
