shader_type canvas_item;
// [tw-lost] The water glass, full screen: the round glass in the bottom of a wooden bucket, the
// bucket's wet staves around it, its rim, and the sea it is held into.
uniform sampler2D view_tex : filter_linear;
uniform float aspect = 1.7778;
uniform float open = 0.0;         // 0 just dipped in (foam under the glass) .. 1 clear
uniform float dark = 1.0;         // 1 = all dark (the way in and out)
uniform vec2 tilt = vec2(0.0);    // the glass moves a little with the swell
uniform float radius = 0.47;      // of the glass, in screen heights
uniform float still = 0.0;        // 1 = reduced motion

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return vnoise(p) * 0.52 + vnoise(p * 2.07 + 13.1) * 0.28 + vnoise(p * 4.3 + 7.7) * 0.2;
}

vec3 under(vec2 p, float r) {
	// Thick old glass: pulls in a little towards its edge and is never quite flat.
	vec2 wob = (vec2(vnoise(p * 5.0 + 1.0), vnoise(p * 5.0 + 9.0)) - 0.5) * 0.006;
	wob += vec2(sin(p.y * 17.0 + TIME * 0.9), cos(p.x * 15.0 + TIME * 0.8)) * 0.0011 * (1.0 - still);
	vec2 q = p * (1.0 - 0.09 * r * r) + wob + tilt * 0.3;
	float split = 0.004 * r * r * r;
	vec2 uv = q * 0.5 + 0.5;
	vec3 c;
	c.r = texture(view_tex, uv + p * split).r;
	c.g = texture(view_tex, uv).g;
	c.b = texture(view_tex, uv - p * split).b;
	// A little more depth and colour than the raw picture, as eyes used to it see it.
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.42);
	return clamp(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.24), 0.0, 1.0);
}

vec3 sea(vec2 p) {
	// The surface around the bucket, seen from above: dark, with the sky in its ripples.
	float t = TIME * 0.35 * (1.0 - still * 0.7);
	vec2 q = p * vec2(6.0, 15.0);
	q += (vec2(fbm(q * 0.6 + t * 0.4), fbm(q * 0.6 + 5.0 - t * 0.3)) - 0.5) * 1.1;
	float h = fbm(q + vec2(t, t * 0.6));
	float g = fbm(q * 2.3 - vec2(t * 0.8, 0.0));
	vec3 c = mix(vec3(0.018, 0.085, 0.12), vec3(0.05, 0.2, 0.24), h);
	c += vec3(0.24, 0.36, 0.38) * smoothstep(0.46, 0.8, h * 0.5 + g * 0.5) * 0.42;
	return c;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0) - tilt * 0.035;
	float r = length(p);
	float px = fwidth(r);
	float a = atan(p.y, p.x);
	float lip0 = radius * 1.2;
	float lip1 = radius * 1.29;
	vec3 col;
	// --- the sea outside, darker under the bucket's edge
	vec3 outer = sea(p) * mix(0.35, 1.0, smoothstep(lip1, lip1 + 0.16, r));
	outer *= 1.0 - 0.6 * smoothstep(0.62, 1.05, length(p * vec2(0.85, 1.0)));
	// --- the bucket's inner wall: staves run down to the glass
	float n_st = 22.0;
	float s = a / 6.2831853 * n_st + 0.31;
	float id = mod(floor(s), n_st);
	float in_s = fract(s);
	float down = clamp((lip0 - r) / (lip0 - radius), 0.0, 1.0);  // 0 at the rim, 1 at the glass
	float grain = fbm(vec2(in_s * 9.0 + id * 7.0, down * 1.6 + id));
	float grain2 = vnoise(vec2(in_s * 46.0 + id * 31.0, down * 3.0));
	vec3 wood = mix(vec3(0.16, 0.085, 0.04), vec3(0.42, 0.25, 0.125), grain * 0.7 + h21(vec2(id, 2.0)) * 0.3);
	wood *= mix(0.78, 1.08, grain2);
	float wet_line = 0.45 + 0.05 * sin(a * 5.0 + TIME * 0.4 * (1.0 - still)) + 0.05 * vnoise(vec2(a * 6.0, 1.0));
	float wet = smoothstep(wet_line - 0.03, wet_line + 0.03, down);
	wood *= mix(1.0, 0.64, wet);
	float seam = min(in_s, 1.0 - in_s) * 6.2831853 * r / n_st;
	wood *= mix(0.25, 1.0, smoothstep(0.0, 0.0035 + px, seam));
	// Each stave is slightly hollow: a soft sheen in its middle, strongest where it is wet, turned to the sky top left.
	float sky = 0.5 + 0.5 * dot(normalize(p + 1e-5), normalize(vec2(0.55, 0.83)));
	float sheen = exp(-pow((in_s - 0.45) * 4.2, 2.0));
	wood += vec3(0.5, 0.62, 0.62) * sheen * sky * mix(0.03, 0.17, wet) * mix(0.6, 1.2, grain);
	// Sea light through the glass plays on the lowest part of the wall.
	float play = vnoise(vec2(a * 9.0 + TIME * 0.3, down * 3.0 - TIME * 0.25)) * vnoise(vec2(a * 15.0 - TIME * 0.2, down * 4.0));
	wood += vec3(0.1, 0.42, 0.42) * pow(down, 3.0) * (0.12 + play * 0.9);
	wood *= mix(1.0, 0.42, smoothstep(0.7, 1.0, down) * 0.5);
	wood *= mix(0.55, 1.05, sky) * mix(0.7, 1.0, smoothstep(0.0, 0.12, down));
	// Drops that ran down and stayed.
	vec2 dc = vec2(a * 34.0, down * 6.0);
	vec2 di = floor(dc);
	vec2 df = fract(dc) - 0.5 - (vec2(h21(di), h21(di + 3.0)) - 0.5) * 0.5;
	float bead = length(df * vec2(1.0, 0.8));
	float has = step(0.9, h21(di + 8.0)) * (1.0 - wet);
	wood = mix(wood, wood * 0.75, has * smoothstep(0.34, 0.2, bead));
	wood += vec3(0.75, 0.85, 0.85) * has * smoothstep(0.11, 0.03, length(df - vec2(-0.05, -0.07))) * 0.35 * sky;
	// --- the rim: sawn end grain, worn round, with an iron hoop outside
	float over = (r - lip0) / (lip1 - lip0);
	float round_ = max(sin(clamp(over, 0.0, 1.0) * PI), 0.0);
	vec3 lip = mix(vec3(0.3, 0.18, 0.09), vec3(0.6, 0.41, 0.23), fbm(vec2(a * 60.0, r * 90.0)) * 0.6 + h21(vec2(id, 5.0)) * 0.35);
	lip *= mix(0.4, 1.0, smoothstep(0.0, 0.003 + px, seam)) * mix(0.35, 1.0, round_);
	lip *= mix(0.62, 1.12, sky);
	lip += vec3(0.6, 0.7, 0.7) * pow(round_, 8.0) * 0.12 * (1.0 - sky * 0.4);
	float hoop = smoothstep(0.8, 0.83, over);
	vec3 iron = mix(vec3(0.05, 0.055, 0.06), vec3(0.17, 0.12, 0.09), fbm(vec2(a * 20.0, r * 60.0)));
	iron += vec3(0.4, 0.5, 0.52) * exp(-pow((over - 0.9) * 22.0, 2.0)) * 0.35 * mix(0.4, 1.0, 1.0 - sky);
	lip = mix(lip, iron, hoop);
	// --- the glass
	float in_r = r / radius;
	vec3 g = under(p / radius, in_r);
	float foam_t = open * 1.5;
	float bub = 0.0;
	for (int k = 0; k < 3; k++) {
		float sc = 9.0 + float(k) * 8.0;
		vec2 bq = p * sc / 0.5 + vec2(float(k) * 3.7, -open * 5.0 * (1.0 + float(k) * 0.4));
		vec2 bi = floor(bq);
		vec2 bf = fract(bq) - 0.5 - (vec2(h21(bi), h21(bi + 4.0)) - 0.5) * 0.55;
		float br = 0.12 + 0.2 * h21(bi + 9.0);
		float bd = length(bf);
		float on = step(foam_t - 0.25 + 0.4 * (1.0 - in_r), h21(bi + 6.0));
		bub = max(bub, on * (smoothstep(br, br - 0.05, bd) * 0.28 + smoothstep(0.05, 0.0, abs(bd - br)) * 0.75));
	}
	g = mix(g, vec3(0.62, 0.85, 0.86), clamp(bub + (1.0 - smoothstep(0.0, 0.55, open)) * 0.55, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, open)));
	g *= mix(1.0, 0.42, pow(in_r, 5.0));                                  // the wall's shade on the glass
	g += vec3(0.65, 0.8, 0.82) * pow(max(0.0, 1.0 - length(p - vec2(-0.2, -0.27)) / 0.3), 3.0) * 0.07;  // sky in it
	float men = exp(-pow((radius - r - 0.007) / 0.0035, 2.0));            // water standing along its edge
	g += vec3(0.5, 0.78, 0.78) * men * mix(0.12, 0.5, 1.0 - sky);
	g *= smoothstep(radius, radius - 0.004 - px, r) * 0.75 + 0.25;
	// --- together
	col = mix(g, wood, smoothstep(radius - px, radius + px, r));
	col = mix(col, lip, smoothstep(lip0 - px, lip0 + px, r));
	col = mix(col, outer, smoothstep(lip1 - px, lip1 + px, r));
	COLOR = vec4(col * (1.0 - dark), 1.0);
}
