shader_type spatial;
// [planet-ochre] Spring water running in an open channel or spilling over a step (Spring
// Terraces, restored). UV.x across the channel, UV.y along the flow in metres; COLOR.r = 1 on a
// fall (steeper, whiter). Slow and clear: ripples drift downstream, a pale foam line at a lip.
render_mode cull_disabled, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.05, 0.3, 0.32);
uniform vec3 shallow : source_color = vec3(0.35, 0.72, 0.7);
uniform float flow = 0.6;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	float fall = COLOR.r;
	float sp = flow * mix(1.0, 3.2, fall);
	float r1 = vn(vec2(UV.x * 5.0, UV.y * mix(1.6, 0.7, fall) - TIME * sp));
	float r2 = vn(vec2(UV.x * 11.0 + 7.0, UV.y * mix(3.1, 1.2, fall) - TIME * sp * 1.6));
	float rip = r1 * 0.6 + r2 * 0.4;
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	vec3 c = mix(deep, shallow, 0.35 + 0.5 * rip);
	c = mix(c, vec3(0.92, 0.97, 0.96), fall * (0.25 + 0.5 * smoothstep(0.45, 0.8, rip)) + (1.0 - edge) * 0.25);
	ALBEDO = c;
	ROUGHNESS = mix(0.08, 0.35, fall);
	SPECULAR = 0.6;
	METALLIC = 0.0;
	ALPHA = mix(0.82, 0.7, fall) * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
}
