shader_type spatial;
// The old lanes between Verdance's towns (planet/sites/hinterland.gd): a strip of cracked asphalt whose
// edges crumble into the dirt, patched, dusty in the ruts, with a centre line worn to scraps. The strip
// is a unit long, so everything is laid out in the metres of UV (x across from the middle; over 50: the
// bank of dirt under its edge) and the world.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D tex_asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_asphalt : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_w = 2.2;

varying vec3 wp;
varying vec3 wn;
varying float along;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	along = INSTANCE_CUSTOM.x + VERTEX.z * INSTANCE_CUSTOM.y;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float edge = half_w - abs(UV.x);
	float big = noise3(wp * 0.45);
	float mid = noise3(wp * 1.9 + 7.0);
	float fine = noise3(wp * 7.0 + 3.0);
	bool bank = UV.x > 50.0;
	if (!bank && edge < 0.42 * (0.55 * big + 0.45 * mid) + 0.14 * fine) {
		discard;
	}
	vec3 bl = abs(wn);
	bl = pow(bl, vec3(6.0));
	bl /= bl.x + bl.y + bl.z;
	vec3 a = texture(tex_asphalt, wp.zy * 0.24).rgb * bl.x + texture(tex_asphalt, wp.xz * 0.24).rgb * bl.y + texture(tex_asphalt, wp.xy * 0.24).rgb * bl.z;
	vec3 alb = a * vec3(0.33, 0.325, 0.32);
	alb *= 0.78 + 0.44 * big;
	// Short cracks in the worst stretches, a tarred patch here and there.
	float bad = smoothstep(0.52, 0.66, noise3(wp * 0.6 + 60.0));
	float crack = 1.0 - smoothstep(0.0, 0.03, abs(noise3(wp * 2.3 + vec3(fine, mid, fine) * 0.5) - 0.5));
	alb *= 1.0 - 0.5 * crack * bad;
	alb *= mix(1.0, 0.68, smoothstep(0.66, 0.69, noise3(wp * 0.33 + 40.0)));
	// The line down the middle, mostly gone.
	float dash = (1.0 - smoothstep(0.055, 0.07, abs(UV.x))) * step(fract(along / 6.0), 0.42) * smoothstep(0.42, 0.6, 0.6 * fine + 0.4 * mid + 0.08);
	alb = mix(alb, vec3(0.36, 0.32, 0.22) * (0.7 + 0.5 * fine), dash * 0.8);
	// Dirt creeping in from the verges and lying between the ruts.
	float dirt = 1.0 - smoothstep(0.1, 0.95, edge + 0.7 * (mid - 0.5));
	dirt = max(dirt, 0.5 * smoothstep(0.5, 0.8, mid) * (1.0 - smoothstep(0.1, 0.5, abs(UV.x))));
	dirt = bank ? 1.0 : dirt * 0.8;
	alb = mix(alb, vec3(0.085, 0.06, 0.042) * (0.7 + 0.6 * fine), dirt);
	ALBEDO = alb;
	ROUGHNESS = 0.96;
	SPECULAR = 0.25;
	NORMAL_MAP = texture(nrm_asphalt, vec2(UV.x, along) * 0.24).rgb;
	NORMAL_MAP_DEPTH = 0.7 * (1.0 - dirt);
}
