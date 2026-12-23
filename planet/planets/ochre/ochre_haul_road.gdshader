shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// [ochre-land] A haul road between Ochre's bases (OchreHinter): a strip of graded, compacted
// ground with two tyre ruts, a crown of loose gravel between them and a windrow at each edge.
// The edge thins out through gravel into the open ground (blended, so no line shows where the road
// ends). Ruined: sand has drifted over it in tongues. Tidy (the ground round it cleaned): swept.
// Per instance (MultiMesh custom data): x = metres along the road at the strip's start,
// y = the strip's length, z = 1 when tidy, w = a seed.
uniform sampler2D bed_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 bed = vec3(0.2, 0.14, 0.115);
uniform vec3 dust = vec3(0.255, 0.185, 0.15);
uniform float half_width = 2.8;

varying vec2 road;   // metres across (0 at the middle), metres along
varying float tidy;
varying float seed;

// All colour here is mixed as it is seen (sRGB). The desktop renderer hands pictures over linear and
// wants linear back; the compatibility one works in sRGB throughout.
vec3 seen(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 out_as(vec3 c, bool srgb) {
	return srgb ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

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
	seed = INSTANCE_CUSTOM.w;
	// The far ground is a coarser mesh than the near one: lift the strip a little with distance
	// so the road is never swallowed by it (seen from the air).
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(wp, CAMERA_POSITION_WORLD);
	VERTEX.y += clamp((d - 50.0) * 0.0025, 0.0, 1.8);
}

void fragment() {
	float e = abs(road.x) / half_width;
	vec2 p = road;
	float grit = vnoise(p * 7.0);
	float fine = vnoise(p * 23.0);
	float close = 1.0 - smoothstep(0.02, 0.1, length(fwidth(road)));
	// How much road there is here: full in the middle, thinning out over the last metre through
	// gravel and dust, so it never ends in a line. Ruined, sand lies over it in long low tongues.
	float rag = vnoise(p * 0.45) * 0.5 + vnoise(p * 1.7) * 0.3 + grit * 0.2;
	float body = smoothstep(1.0, 0.7, e + (rag - 0.5) * mix(0.5, 0.26, tidy));
	float tongue = vnoise(vec2(p.y * 0.055, sign(road.x) * 3.0 + 7.0)) * 0.7 + vnoise(p * 0.24) * 0.3;
	float over = smoothstep(0.45, 0.8, tongue) * smoothstep(0.05, 0.95, e + 0.25) * (1.0 - tidy);
	float thick = body * (1.0 - over * 0.9);
	thick = smoothstep(0.02, 0.75, thick * 1.35 - (grit * 0.3 + fine * 0.2) * (1.0 - thick));

	vec3 tex = seen(texture(bed_tex, p * 0.13).rgb, OUTPUT_IS_SRGB);
	vec3 tex2 = seen(texture(bed_tex, p * 0.47 + 0.3).rgb, OUTPUT_IS_SRGB);
	vec3 col = bed * (0.62 + tex * 0.7 + tex2 * 0.55);
	// Two ruts where the wheels ran, pressed dark and smooth; loose gravel on the crown and between.
	float ax = abs(road.x + (vnoise(vec2(p.y * 0.09, 3.0)) - 0.5) * 0.5);
	float rut = smoothstep(0.75, 1.15, ax) * (1.0 - smoothstep(1.45, 1.85, ax));
	float lip = smoothstep(0.5, 0.82, ax) * (1.0 - smoothstep(0.82, 1.05, ax)) + smoothstep(1.6, 1.85, ax) * (1.0 - smoothstep(1.85, 2.2, ax));
	rut *= 0.7 + 0.3 * vnoise(vec2(road.x * 1.5, p.y * 0.35));
	float tread = 0.5 + 0.5 * sin(p.y * 9.0 + ax * 6.0);
	col *= 1.0 - rut * mix(0.24, 0.32, tidy) * (0.86 + 0.14 * tread * close);
	col *= 1.0 + lip * 0.12;
	// Stones: pale chips, thick where no wheel goes.
	vec2 sp = p * 5.5;
	vec2 id = floor(sp);
	vec2 off = vec2(hash(id), hash(id + 17.0)) * 0.6 + 0.2;
	float size = hash(id + 41.0);
	vec2 to = fract(sp) - off;
	float turn = hash(id + 29.0) * 6.283;
	to = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * to;
	float shape = length(to * vec2(1.0, 1.7)) + (vnoise(p * 31.0) - 0.5) * 0.12;
	float where = smoothstep(0.35, 0.75, vnoise(p * 0.8 + 11.0)) * (1.0 - 0.8 * rut);  // washed together in patches
	float stone = smoothstep(0.26 * size, 0.17 * size, shape) * step(0.92 - 0.5 * where, size) * close;
	col *= 1.0 - 0.35 * smoothstep(0.34 * size, 0.2 * size, shape) * step(0.92 - 0.5 * where, size) * close;  // its own shade
	col = mix(col, vec3(0.3, 0.215, 0.17) * (0.55 + 0.75 * hash(id + 5.0)), stone * 0.8);
	// Dust settles on what is not driven.
	col = mix(col, dust * (0.7 + 0.5 * tex.r), mix(0.42, 0.12, tidy) * (0.3 + 0.7 * vnoise(p * 0.4)) * (1.0 - 0.6 * rut));
	// Swept and with grass beside it the bare red shouts: greyer then, and greener towards the edge.
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.08, 0.98, 0.88), 0.45 * tidy);
	col = mix(col, vec3(0.085, 0.1, 0.05), tidy * 0.6 * smoothstep(0.62, 0.95, e + (rag - 0.5) * 0.5));
	ALBEDO = out_as(col, OUTPUT_IS_SRGB);
	ALPHA = thick * mix(0.94, 1.0, tidy);
	ROUGHNESS = 1.0;
	SPECULAR = 0.06;
}
