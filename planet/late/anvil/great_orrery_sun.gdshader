shader_type spatial;
// [late] The sun in the middle: thick dark glass in iron leading. Unlit it is black glass with the sky in
// it. Lit, molten light turns over slowly inside, seen through the depth of the panes.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform float lit = 0.0;

varying vec3 op;
varying vec3 cam;

vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h33(i).x, h33(i + vec3(1, 0, 0)).x, f.x), mix(h33(i + vec3(0, 1, 0)).x, h33(i + vec3(1, 1, 0)).x, f.x), f.y),
			mix(mix(h33(i + vec3(0, 0, 1)).x, h33(i + vec3(1, 0, 1)).x, f.x), mix(h33(i + vec3(0, 1, 1)).x, h33(i + vec3(1, 1, 1)).x, f.x), f.y), f.z);
}

void vertex() {
	op = normalize(VERTEX);
	cam = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX);
}

void fragment() {
	vec3 rd = -normalize(cam);
	// Panes: 12 round between long meridian leads, 5 rows, their cross leads slanted to and fro; every pane tipped a hair so the sky breaks from one to the next.
		float u = atan(op.x, op.z) / 6.28318 * 12.0;
	float zig = abs(fract(u * 0.5) - 0.5) * 2.0;
	float v = (asin(clamp(op.y, -1.0, 1.0)) / 3.14159 + 0.5) * 5.0 + (zig - 0.5) * 0.7;
	float row = floor(v);
	vec3 r = h33(vec3(floor(u + 24.0), row, 3.0));
	float du = (0.5 - abs(fract(u) - 0.5)) * length(op.xz) * 2.5;
	float dv = (0.5 - abs(fract(v) - 0.5)) * 2.7;
	float e = min(du, dv);
	float px = min(length(fwidth(op)) * 4.8, 0.4);
	float lead = (1.0 - smoothstep(0.075, 0.09 + px, e)) * (1.0 - 0.5 * smoothstep(0.1, 0.4, px));
	vec3 n = normalize(op + (r - 0.5) * 0.07 * (1.0 - lead));
	vec3 bent = refract(rd, n, 0.75);
	vec3 q = op + bent * 0.32;
	float flow = n3(q * 2.6 + vec3(0.0, -TIME * 0.02, TIME * 0.012));
	flow = flow * 0.62 + n3(q * 5.6 + flow * 1.6 + vec3(TIME * 0.02, 0.0, 0.0)) * 0.38;
	float heat = smoothstep(0.3, 0.76, flow);
	vec3 melt = mix(vec3(0.34, 0.03, 0.006), vec3(1.0, 0.26, 0.035), smoothstep(0.0, 0.45, heat));
	melt = mix(melt, vec3(1.0, 0.68, 0.26), smoothstep(0.45, 0.95, heat));
	float f = 1.0 - clamp(dot(n, -rd), 0.0, 1.0);
	ALBEDO = mix(vec3(0.02, 0.012, 0.012), vec3(0.05, 0.043, 0.04), lead);
	METALLIC = lead * 0.6;
	ROUGHNESS = mix(0.07, 0.45, lead);
	SPECULAR = 0.9;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 cold = vec3(0.2, 0.02, 0.008) * (0.12 + heat) * mix(0.25, 1.1, night) + vec3(0.95, 0.66, 0.46) * pow(f, 3.0) * 0.28 * (1.0 - night * 0.85);
	EMISSION = mix(cold * (1.0 - lead), melt * mix(1.1, 0.95, night) * (1.12 - 0.5 * f) * (1.0 - lead * 0.93), lit);
}
