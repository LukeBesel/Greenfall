shader_type spatial;
// [late] The Winter Wheel's steel: paint colour per vertex (CUSTOM0, from KitMesh.Builder), rust where the edges
// wear, hoarfrost in patches and on whatever looks up. `turning` parts carry frost all round instead of on top.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rusty : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool turning = false;
uniform bool instanced = false;     // cabins: INSTANCE_CUSTOM is the colour of parts painted pure magenta
uniform float frost = 0.6;
uniform float rust = 0.35;
uniform float night = 0.0;

varying vec3 opos;
varying vec3 onrm;
varying vec4 vcol;
varying vec4 vpaint;

float h31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	vcol = COLOR;
	vpaint = CUSTOM0;
	if (instanced && CUSTOM0.r > 0.9 && CUSTOM0.g < 0.1 && CUSTOM0.b > 0.9) {
		vpaint = vec4(INSTANCE_CUSTOM.rgb, 0.0);
	}
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = opos * 0.6 + vec3(vcol.b * 7.3);
	vec3 pl = texture(plate, p.zy).rgb * w.x + texture(plate, p.xz).rgb * w.y + texture(plate, p.xy).rgb * w.z;
	vec3 ar = texture(arm, p.zy).rgb * w.x + texture(arm, p.xz).rgb * w.y + texture(arm, p.xy).rgb * w.z;
	vec3 ru = texture(rusty, p.zy).rgb * w.x + texture(rusty, p.xz).rgb * w.y + texture(rusty, p.xy).rgb * w.z;
	float big = n3(opos * 0.4 + vcol.b * 2.0) * 0.65 + n3(opos * 1.7 + 4.0) * 0.35;
	float fine = n3(opos * 11.0);
	vec3 c = vpaint.rgb;
	if (vpaint.a > 0.5) {
		float s = fract((opos.x + opos.y + opos.z * 0.7) * 1.6);
		c = mix(c, vec3(0.05), smoothstep(0.47, 0.53, s) * (1.0 - smoothstep(0.97, 1.0, s)));
	}
	c *= (0.88 + 0.2 * vcol.b) * mix(0.8, 1.15, dot(pl, vec3(0.4)) + 0.25);
	float worn = smoothstep(0.62, 0.8, big * 0.75 + fine * 0.2 + vcol.r * 0.22) * rust;
	c = mix(c, ru * vec3(0.9, 0.72, 0.62), worn);
	float up = turning ? 0.0 : smoothstep(0.35, 0.9, n.y + (fine - 0.5) * 0.3);
	float rime = smoothstep(0.52, 0.86, big + (fine - 0.5) * 0.08 - (turning ? 0.0 : 0.08)) * 0.5 + up;
	bool wood = vpaint.a > 0.15 && vpaint.a < 0.45;
	if (wood) {
		c = mix(c, vpaint.rgb * (0.7 + 0.5 * fine), 0.6);
		rime *= 0.2;
	}
	rime = clamp(rime * frost, 0.0, 0.95);
	c = mix(c, vec3(0.8, 0.88, 0.96), rime);
	c *= mix(0.72, 1.0, vcol.g);
	ALBEDO = c;
	ROUGHNESS = clamp(mix(0.42 + ar.g * 0.25, 0.86, max(rime, worn)), 0.35, 1.0);
	METALLIC = 0.25 * (1.0 - max(rime, worn));
	SPECULAR = 0.5;
	EMISSION = c * vec3(0.3, 0.42, 0.7) * night * 0.055;   // the ice giant's shine
}
