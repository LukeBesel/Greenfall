shader_type spatial;
// [ochre-land] Bedded desert rock between Ochre's bases (OchreHinterRocks): beds of sandstone from
// dark red to cream by height, each with its own thickness and a thin seam, broken up by the quarry
// picture; dark varnish runs down the steep faces, sand lies on the ledges and climbs the foot.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 bands[24];      // colours, bottom to top, repeating
uniform float band_m = 0.8;
uniform vec3 sand = vec3(0.27, 0.165, 0.12);

varying vec3 op;
varying vec3 on;
varying float cav;

// All colour here is mixed as it is seen (sRGB). The desktop renderer hands pictures over linear and
// wants linear back; the compatibility one works in sRGB throughout.
vec3 seen(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 out_as(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
	cav = COLOR.g;
}

void fragment() {
	vec3 n = normalize(on);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = op * 0.24;
	vec3 big = texture(tex, p.zy).rgb * w.x + texture(tex, p.xz).rgb * w.y + texture(tex, p.xy).rgb * w.z;
	vec3 q = op * 0.83 + 0.37;
	vec3 small = texture(tex, q.zy).rgb * w.x + texture(tex, q.xz).rgb * w.y + texture(tex, q.xy).rgb * w.z;
	big = seen(big, OUTPUT_IS_SRGB);
	small = seen(small, OUTPUT_IS_SRGB);
	float lum = dot(big, vec3(0.35, 0.45, 0.2)) * 0.6 + dot(small, vec3(0.35, 0.45, 0.2)) * 0.4;
	float side = op.x * 0.8 + op.z * 0.6;
	float warp = (vnoise(op.xz * 0.22) - 0.5) * 1.3 + (vnoise(vec2(side * 1.1, op.y * 2.3)) - 0.5) * 0.22;
	float y = max((op.y + 4.0 + warp) / band_m, 0.0);
	int k = int(y);
	float f = fract(y);
	vec3 col = mix(bands[k % 24], bands[(k + 1) % 24], smoothstep(0.86, 1.0, f));
	col *= 1.0 - 0.3 * smoothstep(0.1, 0.0, f) * (0.4 + 0.6 * vnoise(vec2(side * 0.8, float(k))));
	// Fine lamination inside a bed.
	col *= 0.93 + 0.14 * vnoise(vec2(side * 0.35, op.y * 7.0));
	col *= 0.1 + lum * 2.45;
	float steep = 1.0 - smoothstep(0.35, 0.7, abs(n.y));
	float run = smoothstep(0.56, 0.82, vnoise(vec2(side * 1.5, op.y * 0.11 + 4.0)) * 0.75 + vnoise(vec2(side * 5.0, op.y * 0.2)) * 0.25);
	col = mix(col, col * vec3(0.52, 0.46, 0.44), run * steep * 0.7);
	float grain = vnoise(op.xz * 2.7 + op.y);
	float ledge = smoothstep(0.45, 0.85, n.y + (grain - 0.5) * 0.3);
	float foot = 1.0 - smoothstep(0.0, 1.7, op.y + (grain - 0.5) * 1.1);
	col = mix(col, sand * (0.5 + lum * 1.7), clamp(ledge * 0.6 + foot * 0.75, 0.0, 0.9));
	col *= mix(0.4, 1.0, cav);
	vec3 tx = texture(nrm, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(nrm, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(nrm, p.xy).xyz * 2.0 - 1.0;
	tx = vec3(tx.xy * 1.5 + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy * 1.5 + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy * 1.5 + n.xy, abs(tz.z) * n.z);
	vec3 o = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(o, 0.0))).xyz);
	ALBEDO = out_as(col, OUTPUT_IS_SRGB);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
