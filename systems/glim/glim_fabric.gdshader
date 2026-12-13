shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Fine yarn is only visible in the Locker. Filter the weave out once it
// would shimmer in the play view. Object space keeps the fabric on the hat.
uniform bool plush = false;
uniform bool satin = false;
varying vec3 seam;

void vertex() {
	seam = VERTEX;
}

void fragment() {
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	vec2 uv = vec2(seam.x + seam.z * 0.68, seam.y - seam.z * 0.59);
	vec2 weave = (uv + vec2(uv.y,-uv.x)) * 168.0;
	float detail = 1.0 - smoothstep(1.6, 3.2, max(fwidth(weave).x, fwidth(weave).y));
	float fibre = sin(weave.x) * sin(weave.y);
	float cuff = smoothstep(-0.26,0.20,seam.y);
	float shade = mix(0.69,0.86,cuff) + fibre * detail * (satin ? 0.058 : 0.078);
	ALBEDO = base * shade;
	// Dense twill has a soft grazing sheen. Keep the raised dark thread
	// legible as the player rotates the cap past the inspection light.
	float thread = 1.0 - smoothstep(0.24, 0.42, max(COLOR.r, max(COLOR.g, COLOR.b)));
	ROUGHNESS = satin ? mix(0.63, 0.88, thread) : 0.86;
	SPECULAR = satin ? mix(0.28, 0.06, thread) : 0.13;
	RIM = plush ? 0.49 : 0.19;
	RIM_TINT = 0.82;
	EMISSION = base * 0.057;
}
