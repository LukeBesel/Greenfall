shader_type spatial;
// [late works] The Warm House's timber, and the few painted and iron parts on it. CUSTOM0: colour, and 0 for wood,
// 1 for paint and iron. UV in metres, x along the grain; UV2.y the width of a board (0: one whole beam), UV2.x its length.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
varying vec4 paint;
varying vec3 op;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() { paint = CUSTOM0; op = VERTEX; }

void fragment() {
	vec3 base = pow(paint.rgb, vec3(2.2));
	vec2 p = UV;
	float seed = h21(floor(base.rg * 400.0));
	float joint = 0.0;
	vec2 px = fwidth(UV) + 1e-5;
	if (UV2.y > 0.0) {
		float row = floor(p.y / UV2.y);
		seed = h21(vec2(row, 3.0));
		float d = (0.5 - abs(fract(p.y / UV2.y) - 0.5)) * UV2.y;
		joint = (1.0 - smoothstep(0.004, 0.011 + px.y, d)) * min(1.0, 0.012 / max(px.y, 0.012));
		if (UV2.x > 0.0) {
			float along = p.x / UV2.x + h21(vec2(row, 8.0)) * 3.0;
			seed = h21(vec2(row, floor(along)));
			float e = (0.5 - abs(fract(along) - 0.5)) * UV2.x;
			joint = max(joint, (1.0 - smoothstep(0.003, 0.009 + px.x, e)) * min(1.0, 0.012 / max(px.x, 0.012)));
		}
		p.x += seed * 17.0;
	}
	float far = smoothstep(0.004, 0.03, px.y);
	float grain = vn(vec2(p.x * 1.3, p.y * 46.0 + 2.5 * vn(p * vec2(0.9, 5.0)))) * 0.55 + vn(vec2(p.x * 6.0, p.y * 120.0)) * 0.45;
	grain = mix(grain, 0.5, far);
	float broad = vn(p * vec2(0.5, 3.1) + seed * 9.0);
	vec3 wood = base * (0.72 + 0.5 * grain) * (0.86 + 0.28 * seed) * (0.86 + 0.28 * broad);
	wood = mix(wood, wood * vec3(1.35, 1.3, 1.22) + 0.012, COLOR.r * 0.5);
	wood *= 1.0 - joint * 0.72;
	float wear = smoothstep(0.62, 0.8, vn(op.xy * 7.0 + op.z * 5.0) * 0.55 + COLOR.r * 0.35);
	vec3 metal = mix(base * (0.88 + 0.2 * vn(op.xz * 2.0 + op.y)), vec3(0.09, 0.045, 0.025), wear * 0.75);
	vec3 c = mix(wood, metal, step(0.5, paint.a));
	c *= mix(0.7, 1.0, COLOR.g);
	ALBEDO = c;
	ROUGHNESS = mix(0.66 + 0.2 * grain, 0.42 + wear * 0.4, step(0.5, paint.a));
	SPECULAR = 0.35;
	AO = COLOR.g;
	// Light thrown about under the roofs: what is kept dry inside is the paler wood.
	float dry = smoothstep(0.12, 0.3, base.r) * step(paint.a, 0.5);
	EMISSION = c * mix(vec3(0.05 + 0.3 * dry) * vec3(1.0, 0.9, 0.76), vec3(1.0, 0.84, 0.6) * (0.1 + 0.28 * dry), night);
}
