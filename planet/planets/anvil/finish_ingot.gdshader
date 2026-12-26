shader_type spatial;
// [anvil-finish] The last ingot (finish_scene.gd): a cast bronze ring with a seed struck into its
// flat top. The seed is a real hollow to the light (its walls are worked out here from the seed's
// outline, in the ring's own metres), with a raised line down its middle, so it reads in a low
// sun. `heat` 1 = just poured (glowing), 0 = cold metal.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 metal : source_color = vec3(0.82, 0.63, 0.44);
uniform float heat = 0.0;
uniform vec2 stamp_at = vec2(0.0, 0.37);   // the seed's middle on the ring's top (x, z)
uniform float stamp_len = 0.3;
uniform float stamp_wid = 0.16;
uniform float stamp_turn = 0.0;            // radians
uniform float fan_turn = 0.9;               // radians: where the light stands on the turned top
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
	vec3 grain = vec3(vn(lp.xz * 90.0) - 0.5, 0.0, vn(lp.xz * 90.0 + 40.0) - 0.5) * 0.035;
	vec3 n2 = normalize(mix(n_obj, bump, top) + grain);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n2, 0.0)).xyz);
	// Rubbed bronze: warm gold where it is polished, a redder brown where the casting's skin is left.
	vec3 gold = metal * vec3(1.2, 1.0, 0.5);
	vec3 skin = metal * vec3(0.74, 0.5, 0.34);
	float shoulder = (1.0 - smoothstep(0.9, 0.995, n_obj.y)) * smoothstep(0.02, 0.35, n_obj.y);
	float worn = clamp(0.62 + 0.55 * (cast_n - 0.5) + shoulder * 0.5, 0.0, 1.0);
	worn = mix(worn, 0.86 + 0.12 * (cast_n - 0.5), top);  // turned smooth
	vec3 alb = mix(skin, gold, worn);
	// A fine line struck round the band inside each shoulder, as on a coin.
	float r = length(lp.xz);
	float line = (1.0 - smoothstep(0.002, 0.005, abs(r - 0.262))) + (1.0 - smoothstep(0.002, 0.005, abs(r - 0.482)));
	line = clamp(line, 0.0, 1.0) * top;
	alb = mix(alb, skin * 0.35, line * 0.8);
	// The hollow holds the dark of the casting; its rim, where the punch pushed the metal up, is bright.
	alb = mix(alb, metal * vec3(0.3, 0.2, 0.12), d * 0.85);
	float rim = smoothstep(0.0, 0.25, d) * (1.0 - smoothstep(0.25, 0.7, d));
	alb = mix(alb, gold * 1.1, rim * 0.7);
	ALBEDO = alb;
	METALLIC = mix(mix(0.92, 0.82, top), 0.45, max(d, line * 0.5));
	ROUGHNESS = clamp(mix(0.44, 0.24, worn) + d * 0.3 - rim * 0.1, 0.12, 1.0);
	SPECULAR = 0.5;
	float temp = heat * (0.62 + 0.3 * cast_n - 0.25 * d);
	// The top was turned smooth: the light stands on it in two soft fans, as on any lathed metal, and
	// each fine groove takes it a little differently.
	float th = atan(lp.z, lp.x);
	float fan = pow(abs(cos(th - fan_turn)), 12.0) + 0.45 * pow(abs(cos(th - fan_turn - 1.15)), 16.0);
	float groove = 0.8 + 0.4 * vn(vec2(r * 420.0, 3.0));
	vec3 sheen = vec3(1.0, 0.7, 0.3) * fan * groove * top * (1.0 - d) * (1.0 - line) * (1.0 - smoothstep(0.0, 0.5, heat));
	EMISSION = ramp(temp) * 1.5 + sheen * 0.62 + gold * rim * 0.25 * (1.0 - heat);
}
