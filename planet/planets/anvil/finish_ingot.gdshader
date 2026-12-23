shader_type spatial;
// [anvil-finish] The last ingot (finish_scene.gd): a cast bronze ring with a seed struck into its
// flat top. The seed is a real hollow to the light (its walls are worked out here from the seed's
// outline, in the ring's own metres), with a raised line down its middle, so it reads in a low
// sun. `heat` 1 = just poured (glowing), 0 = cold metal.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 metal : source_color = vec3(0.82, 0.63, 0.44);
uniform float heat = 0.0;
uniform vec2 stamp_at = vec2(0.0, 0.37);   // the seed's middle on the ring's top (x, z)
uniform float stamp_len = 0.34;
uniform float stamp_wid = 0.17;
uniform float stamp_turn = 0.0;            // radians
uniform float top_y = 0.13;

varying vec3 lp;
varying vec3 ln;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

vec3 ramp(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.5, 0.025, 0.0), smoothstep(0.06, 0.38, t));
	c = mix(c, vec3(1.0, 0.2, 0.02), smoothstep(0.3, 0.62, t));
	c = mix(c, vec3(1.0, 0.52, 0.09), smoothstep(0.58, 0.84, t));
	return mix(c, vec3(1.0, 0.86, 0.5), smoothstep(0.84, 1.12, t));
}

// Depth of the stamp at a point on the top (0 = the flat top, 1 = the hollow's floor), with the
// raised line down the middle taken off it.
float stamp(vec2 p) {
	vec2 q = p - stamp_at;
	float cs = cos(stamp_turn);
	float sn = sin(stamp_turn);
	q = vec2(q.x * cs + q.y * sn, -q.x * sn + q.y * cs);
	float u = q.x / stamp_len + 0.5;
	if (u <= 0.0 || u >= 1.0) {
		return 0.0;
	}
	// Round at the back, drawn to a point at the front: a seed.
	float half_w = sin(PI * pow(u, 0.72)) * stamp_wid * 0.5;
	float inside = half_w - abs(q.y);
	float bowl = smoothstep(0.0, 0.014, inside);
	float rib = (1.0 - smoothstep(0.0, 0.009, abs(q.y))) * smoothstep(0.06, 0.2, u) * (1.0 - smoothstep(0.8, 0.95, u));
	return bowl * (1.0 - 0.7 * rib);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 n_obj = normalize(ln);
	float top = smoothstep(0.85, 0.98, n_obj.y);
	float cast_n = vn(lp.xz * 85.0) * 0.5 + vn(lp.xz * 210.0 + 7.0) * 0.5;
	float d = stamp(lp.xz) * top;
	float e = 0.003;
	float dx = stamp(lp.xz + vec2(e, 0.0)) * top - d;
	float dz = stamp(lp.xz + vec2(0.0, e)) * top - d;
	const float SUNK = 0.014;
	vec3 bump = normalize(vec3(dx * SUNK / e, 1.0, dz * SUNK / e));
	// A light as-cast grain everywhere.
	vec3 grain = vec3(vn(lp.xz * 90.0) - 0.5, 0.0, vn(lp.xz * 90.0 + 40.0) - 0.5) * 0.07;
	vec3 n2 = normalize(mix(n_obj, bump, top) + grain);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n2, 0.0)).xyz);
	vec3 alb = metal * vec3(0.98, 0.84, 0.66) * (0.9 + 0.16 * cast_n);
	// The hollow holds the dark of the casting; its line and the ring's edges are rubbed bright.
	alb = mix(alb, metal * vec3(0.2, 0.15, 0.12), d * 0.9);
	// Its rim, where the punch pushed the metal up, is bright.
	float rim = smoothstep(0.0, 0.25, d) * (1.0 - smoothstep(0.25, 0.7, d));
	alb = mix(alb, metal * 1.15, rim * 0.6);
	float edge = 1.0 - smoothstep(0.2, 0.9, abs(n_obj.y)) * (1.0 - smoothstep(0.0, 1.0, abs(n_obj.y)));
	ALBEDO = alb;
	METALLIC = mix(0.78, 0.3, d);
	ROUGHNESS = clamp(mix(0.36, 0.5, cast_n) + d * 0.35 - rim * 0.12 - (1.0 - top) * 0.06 * edge, 0.15, 1.0);
	SPECULAR = 0.5;
	float temp = heat * (0.62 + 0.3 * cast_n - 0.25 * d);
	EMISSION = ramp(temp) * 1.5;
}
