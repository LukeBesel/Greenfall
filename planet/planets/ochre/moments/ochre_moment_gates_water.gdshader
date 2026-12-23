shader_type spatial;
// The dry gardens: water in the flumes, ditches and basins. As ochre_flow.gdshader, but it runs only
// as far as `front` (metres along UV.y) and thins out by `level` once its gate is shut.
// COLOR.r = 1 on a fall, COLOR.g = 1 on a basin's still water (UV.x then runs middle to rim).
render_mode cull_disabled, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.05, 0.3, 0.32);
uniform vec3 shallow : source_color = vec3(0.35, 0.72, 0.7);
uniform float flow = 0.9;
uniform float front = 1000.0;
uniform float level = 1.0;
varying vec3 at;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	at = VERTEX;
	VERTEX.y -= (1.0 - level) * 0.09 * (1.0 - COLOR.g);
}

void fragment() {
	float fall = COLOR.r;
	float still = COLOR.g;
	float sp = flow * mix(1.0, 3.2, fall);
	float r1 = vn(vec2(UV.x * 5.0, UV.y * mix(1.6, 0.7, fall) - TIME * sp));
	float r2 = vn(vec2(UV.x * 11.0 + 7.0, UV.y * mix(3.1, 1.2, fall) - TIME * sp * 1.6));
	float p1 = vn(at.xz * 1.7 + vec2(TIME * 0.22, TIME * 0.15));
	float p2 = vn(at.xz * 3.9 - vec2(TIME * 0.3, -TIME * 0.18));
	float rip = mix(r1 * 0.6 + r2 * 0.4, p1 * 0.6 + p2 * 0.4, still);
	float side = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float edge = mix(side, 1.0 - 0.5 * smoothstep(0.86, 1.0, UV.x), still);
	vec3 c = mix(deep, shallow, mix(0.1 + 0.9 * smoothstep(0.25, 0.8, rip), 0.05 + 0.4 * rip + 0.4 * UV.x * UV.x, still));
	c = mix(c, vec3(0.92, 0.97, 0.96), fall * (0.25 + 0.5 * smoothstep(0.45, 0.8, rip)) + (1.0 - edge) * 0.25);
	// The tongue's own end: ragged, shallow and brown with the sand it carries.
	float gone = front - UV.y + (vn(vec2(UV.x * 4.0, UV.y * 1.3)) - 0.5) * 1.1;
	float tongue = mix(smoothstep(0.0, 0.5, gone), 1.0, still);
	c = mix(vec3(0.36, 0.25, 0.15), c, mix(smoothstep(0.2, 2.4, gone), 1.0, still));
	c += vec3(0.55, 0.6, 0.58) * smoothstep(0.66, 0.8, rip) * (1.0 - still) * (1.0 - fall) * 0.6;  // glints that drift with it
	ALBEDO = c;
	ROUGHNESS = mix(0.08, 0.35, fall);
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(r1 - 0.5, 0.0, r2 - 0.5, 0.0)).xyz * 0.25 * (1.0 - fall));
	ALPHA = mix(0.86, 0.7, fall) * mix(smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x), 1.0, still) * tongue * smoothstep(0.0, 0.35, level);
}
