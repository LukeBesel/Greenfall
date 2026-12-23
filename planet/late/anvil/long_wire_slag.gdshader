shader_type spatial;
// [late] The slag in the channel under The Long Wire: a slow melt with dark plates of crust drifting on it.
// UV.x = metres along the flow, UV.y = across (0..1). `embers`: small lights that come and go in the crust.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float night = 0.0;
uniform float embers = 0.0;

vec2 h22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h22(i).x, h22(i + vec2(1, 0)).x, f.x), mix(h22(i + vec2(0, 1)).x, h22(i + vec2(1, 1)).x, f.x), f.y);
}

// x: distance to the nearest crack between plates, y: this plate's own number.
vec2 plates(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = h22(i + g);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; id = o.y; } else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}

void fragment() {
	vec2 p = vec2(UV.x - TIME * 0.22, UV.y * 2.4);
	float mid = 1.0 - abs(UV.y - 0.5) * 2.0;
	vec2 c = plates(p * 1.15 + vec2(vn(p * 0.6) * 1.2, vn(p * 0.6 + 4.0) * 0.8));
	float bare = smoothstep(0.62, 0.3, c.y + (1.0 - mid) * 0.35);          // some plates are missing
	float crack = 1.0 - smoothstep(0.02, 0.2 + 0.12 * mid, c.x);
	float melt = clamp(max(bare, crack), 0.0, 1.0);
	float heat = melt * (0.55 + 0.45 * mid) * (0.8 + 0.3 * vn(p * 2.3));
	vec3 crust = vec3(0.05, 0.036, 0.032) * (0.6 + 0.9 * vn(p * 7.0));
	vec2 e = p * 3.1;
	vec2 cell = h22(floor(e) + 5.0);
	float spot = 1.0 - smoothstep(0.03, 0.2, length(fract(e) - 0.25 - cell * 0.5));
	spot *= embers * step(0.45, cell.x) * smoothstep(-0.2, 1.0, sin(TIME * 0.6 + cell.y * 40.0)) * (1.0 - melt);
	ALBEDO = mix(crust, vec3(0.1, 0.02, 0.005), melt);
	ROUGHNESS = mix(0.75, 0.4, melt);
	vec3 hot = mix(vec3(0.75, 0.06, 0.004), vec3(1.0, 0.27, 0.025), smoothstep(0.35, 0.95, heat));
	EMISSION = hot * heat * mix(1.7, 1.5, night) + vec3(1.0, 0.45, 0.12) * spot * 2.0;
}
