shader_type spatial;
render_mode cull_back;
// [ochre-land] Corrugated sheet on the camps' sheds (OchreHinterProps, key "tin:<colour>"): the
// paint is in CUSTOM0, the waves come from the corrugated iron set's normals. Weather shows as thin
// runs of rust from the sheet's top edge and freckles, never as blots.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float worn : hint_range(0.0, 1.0) = 0.8;
varying vec3 op;
varying vec3 on;
varying vec3 paint;
varying float part;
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
	paint = CUSTOM0.rgb;
	part = COLOR.b;
	cav = COLOR.g;
}

void fragment() {
	vec3 n = normalize(on);
	vec3 a = abs(n);
	// Walls: waves run up. Roofs: down the slope (Z), or across it for a gable (X).
	vec2 uv;
	vec3 ax;
	bool roof = a.y > 0.6;
	if (roof) {
		bool gable = a.x > a.z;
		uv = gable ? op.zx : op.xz;
		ax = gable ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	} else {
		bool side = a.x > a.z;
		uv = side ? op.zy : op.xy;
		ax = side ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	}
	float far = smoothstep(0.012, 0.05, length(fwidth(uv)));
	float wave = (texture(nrm, uv * vec2(0.62, 0.5)).x * 2.0 - 1.0) * (1.0 - far * 0.7);
	float lum = dot(seen(texture(tex, uv * 0.6).rgb, OUTPUT_IS_SRGB), vec3(0.33));
	float s = part * 17.0;
	float runs = vnoise(vec2(uv.x * 14.0 + s, uv.y * 0.7 + s));
	float run = smoothstep(0.62 - worn * 0.12, 0.9, runs * 0.7 + vnoise(vec2(uv.x * 41.0, uv.y * 1.6 + s)) * 0.35);
	float freck = smoothstep(0.8, 0.95, vnoise(uv * 38.0 + s)) * smoothstep(0.45, 0.8, vnoise(uv * 2.2 + s));
	float rust = clamp(run + freck * 0.8, 0.0, 1.0) * worn;
	vec3 col = paint * (0.72 + 0.34 * lum) * (0.88 + 0.24 * part);
	col = mix(col, col * vec3(0.93, 0.86, 0.8), worn * 0.7);
	vec3 rc = mix(vec3(0.34, 0.215, 0.155), vec3(0.46, 0.31, 0.21), vnoise(uv * vec2(20.0, 5.0)));
	col = mix(col, rc, rust * 0.85);
	col *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.7, op.y + (runs - 0.5) * 0.3)) * (roof ? 0.0 : 1.0);  // splashed red at the foot
	col *= mix(0.62, 1.0, cav) * (0.93 + 0.07 * abs(wave));
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(normalize(n + ax * wave * 0.55), 0.0))).xyz);
	ALBEDO = out_as(col, OUTPUT_IS_SRGB);
	ROUGHNESS = mix(0.62, 0.95, rust);
	METALLIC = 0.0;
	SPECULAR = 0.3 * (1.0 - rust);
}
