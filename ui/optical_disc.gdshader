shader_type canvas_item;
render_mode unshaded;

uniform vec4 label_ink : source_color = vec4(0.09, 0.73, 0.88, 1.0);
uniform float phase = 0.0;
uniform bool damaged = false;

float ring(float r, float start, float end, float aa) {
	return smoothstep(start - aa, start + aa, r) * (1.0 - smoothstep(end - aa, end + aa, r));
}

float score(vec2 p, vec2 a, vec2 b, float w) {
	vec2 e = b - a;
	float d = length(p - a - e * clamp(dot(p - a, e) / dot(e,e), 0.0, 1.0));
	return 1.0 - smoothstep(w * 0.25, w * 1.25, d);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float aa = max(0.001, fwidth(r) * 0.64);
	float t = a + 1.07 + 0.19 * sin(phase);
	float fan = pow(abs(cos(t)), 12.0);
	vec3 prism = 0.54 + 0.38 * cos(vec3(0.0, 4.08, 2.09) + 7.0 * t + 3.1 * r);
	vec3 chrome = vec3(0.27, 0.39, 0.53) + 0.145 * cos(4.0 * t + 0.8);
	chrome += vec3(0.46,0.48,0.49) * pow(abs(sin(t-0.25)), 9.0);
	chrome += prism * (0.80 * fan + 0.24 * pow(abs(sin(t + 0.61)), 27.0));
	chrome += 0.13 * prism * (0.5 + 0.5 * sin(t * 2.0));
	chrome += 0.036 * sin(r * 160.0) * (1.0 - smoothstep(0.005,0.014,aa));
	vec3 ink = label_ink.rgb;
	float rot = phase * 0.72;
	vec2 q = mat2(vec2(cos(rot), sin(rot)),vec2(-sin(rot),cos(rot))) * p;
	vec3 label = mix(ink * 0.44, ink, smoothstep(-0.3,0.5,q.x-q.y));
	float band = q.x - q.y * 0.55;
	label += 0.14 * ring(band,0.19,0.26,aa);
	label += 0.55 * ring(band,0.28,0.31,aa);
	label += 0.5 * ring(band,0.335,0.35,aa);
	vec3 c = mix(chrome, label, 1.0 - smoothstep(0.48-aa,0.48+aa,r));
	c = mix(c, vec3(0.033,0.065,0.095), ring(r,0.11,0.215,aa) + ring(r,0.465,0.478,aa) + ring(r,0.939,0.957,aa));
	c = mix(c, chrome * 1.18, ring(r,0.138,0.191,aa) + ring(r,0.86,0.875,aa));
	c += 0.35 * (ring(r,0.207,0.215,aa) + ring(r,0.484,0.495,aa) + ring(r,0.969,0.98,aa));
	if (damaged) {
		float sw = max(aa * 1.22, 0.008);
		float cut = score(q,vec2(-1.0,-0.34),vec2(-0.48,-0.21),sw);
		cut += score(q,vec2(-0.48,-0.21),vec2(-0.56,-0.10),sw);
		cut += score(q,vec2(-0.56,-0.10),vec2(-0.18,-0.04),sw);
		cut += score(q,vec2(-0.56,-0.10),vec2(-0.86,0.25),sw);
		cut += score(q,vec2(0.88,0.6),vec2(0.37,-0.15),sw);
		cut += score(q,vec2(0.75,0.64),vec2(0.47,0.1),sw * 0.65);
		c = mix(c,vec3(0.095,0.038,0.012),min(cut,1.0));
	}
	COLOR = vec4(c,ring(r,0.116,0.991,aa));
}
