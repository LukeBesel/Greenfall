shader_type spatial;
// One draw per body style. CUSTOM0 is KitMesh trim. INSTANCE_CUSTOM is the
// owner's paint colour and the block's repair flag, including on a return visit.
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform sampler2D corrosion : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local_pos;
varying vec3 local_normal;
varying vec4 tint;
varying vec3 wear_mask;
// Glazing, exposed metal and the offset of the wear pattern on this car.
varying vec4 finish;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	wear_mask = COLOR.rgb;
	bool paint = CUSTOM0.r > 0.99;
	bool steel = distance(CUSTOM0.rgb, vec3(0.616, 0.647, 0.643)) < 0.01;
	// Leave tyres, trim, number plates and lamps free of flaking paint.
	finish.x = float(CUSTOM0.b > 0.99 && !paint);
	finish.y = paint ? 1.0 : (steel ? 0.28 : 0.0);
	finish.zw = INSTANCE_CUSTOM.rg * vec2(3.71, 5.33) + INSTANCE_CUSTOM.b;
	tint = vec4(paint ? INSTANCE_CUSTOM.rgb : CUSTOM0.rgb, INSTANCE_CUSTOM.a);
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 uv = n.y > max(n.x, n.z) ? local_pos.xz : (n.x > n.z ? local_pos.zy : local_pos.xy);
	uv = uv * 0.46 + finish.zw;
	vec3 arm = texture(patina, uv).rgb;
	vec3 rust = texture(corrosion, uv).rgb;
	float dirty = 1.0 - tint.a;
	float grime = smoothstep(0.4, 0.84, arm.g);
	vec3 base = tint.rgb;
	float rough = 0.29;
	float metal = 0.21;
	float wear = 0.0;
	if (finish.x > 0.5) {
		float sky = smoothstep(0.92, 1.88, local_pos.y);
		float grazing = pow(1.0 - max(dot(normalize(NORMAL), VIEW), 0.0), 2.0);
		base = mix(vec3(0.055,0.11,0.15), vec3(0.41,0.56,0.63), min(0.92, sky + grazing));
		base += dirty * grime * vec3(0.15,0.12,0.09);
		rough = 0.13 + dirty * 0.24 * grime;
		metal = 0.38;
	} else {
		float sill = 1.0 - smoothstep(0.3, 0.75, local_pos.y);
		float chipped = 1.0 - (OUTPUT_IS_SRGB ? rust.b : pow(rust.b, 0.45));
		float edge = chipped + wear_mask.r * 0.13 + sill * 0.10;
		// Let wear fall away at distance instead of breaking into bright pixels.
		float blur = min(0.18, fwidth(edge));
		wear = dirty * finish.y * smoothstep(0.76 - blur, 1.04 + blur, edge);
		base *= (0.91 + wear_mask.b * 0.06) * (1.0 - dirty * (grime * 0.22 + sill * 0.15));
		rough += dirty * 0.38;
	}
	vec3 c = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	vec3 oxide = rust * (OUTPUT_IS_SRGB ? vec3(0.72,0.49,0.43) : vec3(0.49,0.21,0.16));
	ALBEDO = mix(c, oxide, wear) * mix(0.87, 1.0, wear_mask.g);
	ROUGHNESS = mix(rough, 0.84, wear);
	METALLIC = metal * (1.0 - wear);
}
