shader_type spatial;
render_mode cull_disabled;
// [ochre-land] A haul road between Ochre's bases (OchreHinter): a strip of graded, compacted
// ground with two tyre ruts, a crown of loose gravel between them and a windrow at each edge.
// The edge is ragged (noise against the strip's width). Ruined: sand has drifted over it in
// tongues and bleached it. Tidy (the ground round it cleaned): swept, dark and crisp.
// Per instance (MultiMesh custom data): x = metres along the road at the strip's start,
// y = the strip's length, z = 1 when tidy (w, a seed, is not read).
uniform sampler2D bed_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 bed : source_color = vec3(0.235, 0.145, 0.105);
uniform vec3 dust : source_color = vec3(0.36, 0.235, 0.17);
uniform float half_width = 2.8;

varying vec2 road;   // metres across (0 at the middle), metres along
varying float tidy;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	road = vec2(UV.x * half_width, INSTANCE_CUSTOM.x + UV.y * INSTANCE_CUSTOM.y);
	tidy = INSTANCE_CUSTOM.z;
	// The far ground is a coarser mesh than the near one: lift the strip a little with distance
	// so the road is never swallowed by it (seen from the air).
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(wp, CAMERA_POSITION_WORLD);
	VERTEX.y += clamp((d - 50.0) * 0.0025, 0.0, 1.8);
}

void fragment() {
	float e = abs(road.x) / half_width;
	// `road` runs on from one strip to the next, so the pattern does too. (Each strip's own seed
	// moved it, and the edge stepped sideways every four metres.)
	vec2 p = road;
	float rag = vnoise(p * 0.3) * 0.6 + vnoise(p * 1.1 + 9.0) * 0.4;
	float edge = mix(0.8, 0.93, tidy) + (rag - 0.5) * mix(0.26, 0.12, tidy);
	// Sand tongues over a ruined road: wide, low-frequency, reaching in from the edges.
	float tongue = vnoise(vec2(p.y * 0.06, sign(road.x) * 3.0)) * 0.75 + vnoise(p * 0.21) * 0.25;
	float reach = mix(smoothstep(0.52, 0.86, tongue) * 0.42, 0.0, tidy);
	edge -= reach;
	// The bed breaks up into loose gravel over the last half metre. From afar the grains are smaller
	// than a pixel and would sparkle, so there the edge is one soft-coloured line.
	float px = max(length(dFdx(road)), length(dFdy(road)));
	float loose = mix(0.2, 0.09, tidy);
	float grain = vnoise(p * 9.0) * 0.6 + vnoise(p * 23.0) * 0.4;
	grain = mix(grain, 0.5, smoothstep(0.03, 0.12, px));
	float inside = (edge - e) / loose + 0.5;  // 0 .. 1 across the loose band
	if (inside < grain) {
		discard;
	}
	vec3 tex = texture(bed_tex, p * 0.13).rgb;
	float grit = vnoise(p * 6.0);
	vec3 col = bed * (0.72 + tex * 0.9);
	// Two ruts where the wheels ran, pressed dark; loose gravel on the crown and the edges.
	float ax = abs(road.x);
	float rut = smoothstep(0.85, 1.1, ax) * (1.0 - smoothstep(1.5, 1.75, ax));
	float lip = smoothstep(0.6, 0.85, ax) * (1.0 - smoothstep(0.85, 1.0, ax)) + smoothstep(1.6, 1.8, ax) * (1.0 - smoothstep(1.8, 2.05, ax));
	rut *= 0.75 + 0.25 * vnoise(vec2(road.x * 1.5, p.y * 0.35));
	float tread = 0.5 + 0.5 * sin(p.y * 7.0 + ax * 5.0);
	col *= 1.0 - rut * mix(0.36, 0.46, tidy) * (0.8 + 0.2 * tread);
	col *= 1.0 + lip * 0.16;
	float crown = 1.0 - smoothstep(0.1, 0.62, ax);
	col *= 1.0 + crown * 0.1 * grit + smoothstep(edge - 0.2, edge, e) * mix(0.1, 0.22, tidy);
	col = mix(col, dust * (0.82 + 0.3 * tex.r), mix(0.34, 0.05, tidy) * (0.35 + 0.65 * vnoise(p * 0.4)) * (1.0 - 0.5 * rut));
	// Toward its edge the bed wears the desert's own dust, so it lies in the ground, not on it.
	col = mix(col, dust * (0.8 + 0.4 * tex.r), (1.0 - smoothstep(0.4, 2.2, inside)) * mix(0.75, 0.4, tidy));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
