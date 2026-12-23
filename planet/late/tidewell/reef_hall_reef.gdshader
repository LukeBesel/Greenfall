shader_type spatial;
// [late works] Reef rock, corals and sea plants. UV.x sway, UV.y what it is: 0 rock, 1 stony coral, 2 sea fan (its net is
// cut here, UV2 across and up), 3 soft plant. Farther off the water takes the colour; by night corals keep a glow.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float night = 0.0;
varying vec3 wp;
varying vec3 op;
varying flat float made;
varying float under;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
// Slow nets of light, as at the bottom of a pool.
float ripple(vec2 p, float t) {
	mat3 m = mat3(vec3(-2, -1, 2), vec3(3, -2, 1), vec3(1, 2, 2));
	vec3 a = m * vec3(p, t) * 0.5;
	vec3 b = m * a * 0.4;
	vec3 c = m * b * 0.3;
	float d = min(min(length(0.5 - fract(a)), length(0.5 - fract(b))), length(0.5 - fract(c)));
	return min(pow(d, 6.0) * 22.0, 1.6);
}

void vertex() {
	made = UV.y;
	op = VERTEX;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 0.8 + o.z * 0.6;
	float w = UV.x;
	float s = sin(TIME * 0.7 + ph + VERTEX.y * 1.3);
	VERTEX.x += (s * 0.16 + 0.05 * sin(TIME * 1.1 + ph * 2.0)) * w;
	VERTEX.z += sin(TIME * 0.55 + ph * 1.4 + VERTEX.y) * 0.13 * w;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	under = 1.0;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.0));
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(4.0, 14.0, dist);
	if (made > 1.5 && made < 2.5) {
		vec2 q = UV2;
		float r = length(vec2(q.x, (q.y - 0.42) * 1.72));
		float edge = 1.0 + 0.08 * sin(atan(q.x, q.y) * 13.0);
		// Branches run out from the foot; a fine net between them.
		float ang = atan(q.x, q.y + 0.12);
		float rad = length(vec2(q.x, q.y + 0.12));
		float br = abs(fract(ang * 5.0 + 0.25 * vn(q * 7.0)) - 0.5) * 2.0;
		float net = max(1.0 - smoothstep(0.1, 0.42, br), max(step(abs(fract(rad * 13.0 + ang * 3.0) - 0.5), 0.17), step(abs(fract(ang * 15.0 - rad * 4.0) - 0.5), 0.17)));
		if (r > edge && q.y > 0.2 || q.y <= 0.2 && abs(q.x) > 0.07 + q.y * 3.4 || net < 0.5 && dist < 16.0) { discard; }
		c *= mix(0.72, 1.12, br);
	} else if (made > 0.5 && made < 1.5) {
		float mottle = vn(op.xy * 9.0 + op.z * 6.0);
		vec2 q = vec2(op.x * 16.0 + op.y * 9.0, op.z * 16.0 - op.y * 7.0);
		float maze = smoothstep(0.3, 0.5, abs(sin(q.x * 0.9 + 2.6 * vn(q * 0.28)) * cos(q.y * 0.8 + 2.4 * vn(q * 0.24 + 5.0))));
		c *= 0.82 + 0.3 * mottle;
		c = mix(c, c * 1.35 + 0.05, maze * 0.55 * close);
	} else if (made < 0.5) {
		float g = vn(wp.xz * 5.0 + wp.y * 3.0) * 0.6 + vn(wp.xz * 15.0 + wp.y * 11.0) * 0.4;
		c *= 0.7 + 0.7 * g;
		float pits = smoothstep(0.35, 0.2, vn(wp.xz * 8.0 + wp.y * 6.0));
		c *= 1.0 - 0.45 * pits;
		c = mix(c, vec3(0.42, 0.13, 0.24), smoothstep(0.58, 0.8, vn(wp.xz * 1.6 + wp.y * 1.9)) * 0.5);  // pink crust
	}
	vec3 wnn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float top = smoothstep(0.0, 0.8, wnn.y);
	float r = ripple(wp.xz * 0.55 + wp.y * 0.2, TIME * 0.12);
	float fog = clamp(1.0 - exp(-max(dist - 3.0, 0.0) * 0.022), 0.0, 0.42);
	vec3 water = vec3(0.03, 0.26, 0.31);
	ALBEDO = mix(c, water, fog) * 0.85;
	ROUGHNESS = made > 2.5 ? 0.5 : 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = made > 1.5 ? c * 0.5 : vec3(0.0);
	float live = made < 0.5 ? 0.8 : 1.0;
	EMISSION = c * mix(0.2, 0.55, night) * live + c * r * top * mix(0.4, 0.55, night) * vec3(0.8, 1.0, 0.95) + water * fog * mix(0.4, 0.5, night);
}
