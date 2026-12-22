shader_type spatial;
// Worn canvas for the escape pod's seat, pads and harness: a fine weave, soft creases, rubbed and
// stained where it has been used. Object-space projection, so it needs no UVs. No textures.

uniform vec4 cloth_color : source_color = vec4(0.3, 0.29, 0.26, 1.0);
uniform float soil : hint_range(0.0, 1.0) = 0.6;

varying vec3 opos;
varying vec3 onrm;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float grain(vec2 p) {
	vec2 k = floor(p);
	vec2 v = fract(p);
	v = v * v * (3.0 - 2.0 * v);
	return mix(mix(hash(k), hash(k + vec2(1, 0)), v.x), mix(hash(k + vec2(0, 1)), hash(k + vec2(1, 1)), v.x), v.y);
}

float crease(vec2 p) {
	float w = grain(p * vec2(7.0, 11.0));
	return abs(grain(p * vec2(5.0, 16.0) + w * 1.6) - 0.5) * 2.0;
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 a = abs(normalize(onrm));
	vec2 p = a.y > 0.7 ? opos.xz : (a.x > a.z ? opos.zy : opos.xy);
	float px = max(length(fwidth(p)), 0.0001);
	float near = 1.0 - smoothstep(0.0012, 0.004, px);
	vec2 w = sin(p * 1100.0);
	float weave = w.x * w.y * near;
	float cr = crease(p);
	float big = grain(p * 6.0) * 0.6 + grain(p * 17.0) * 0.4;
	vec3 col = cloth_color.rgb * (0.78 + 0.4 * big) * (1.0 + 0.16 * weave);
	col *= mix(0.72, 1.0, smoothstep(0.0, 0.22, cr));
	col = mix(col, vec3(0.1, 0.078, 0.058), soil * smoothstep(0.52, 0.8, grain(p * 4.3 + 9.0) * 0.7 + 0.3 * big));
	float e = max(px, 0.002);
	vec2 g = vec2(crease(p + vec2(e, 0.0)) - cr, crease(p + vec2(0.0, e)) - cr) / e * 0.004;
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	vec2 ux = dFdx(p);
	vec2 uy = dFdy(p);
	vec3 r1 = cross(vy, NORMAL);
	vec3 r2 = cross(NORMAL, vx);
	vec3 T = r1 * ux.x + r2 * uy.x;
	vec3 B = r1 * ux.y + r2 * uy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	NORMAL = normalize(NORMAL - (T * g.x + B * g.y) * inv);
	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
