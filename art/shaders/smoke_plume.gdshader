shader_type spatial;
// [v2feel] Owner item 38: the crashed pod's smoke as a very tall plume, the landmark for home seen
// from far across the globe. One open cylinder (no particles), leaning with the wind higher up.
// [v7look] Lit (was unshaded): it takes the scene's light, so it is no glowing curtain at night.
// [launch] Owner, 8 Dec: "the smoke on crash pod doesn't look good". It read as a smooth tube with
// a pink cast. Now it is smoke: the wall bulges in and out in rolling billows (vertex noise, so the
// outline is lumpy, not a clean edge), the billows are shaded and cut with gaps of sky, dark grey
// where it leaves the pod and paler as it rises, thinning away by a little past a third of its
// height. The noise wraps round the cylinder without a seam.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, specular_disabled;

uniform float height = 320.0;
uniform vec4 base_color : source_color = vec4(0.44, 0.43, 0.41, 1.0);
uniform vec4 top_color : source_color = vec4(0.74, 0.74, 0.73, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.3, 1.0);
uniform float opacity = 0.62;
uniform float lean = 38.0;          // metres of drift at the top
uniform float near_fade = 13.0;     // local particles carry the smoke on the pad, the column marks home at range
uniform float bulge = 0.55;         // how far the billows push the wall out (share of the radius)

varying float h;
varying float edge;
varying float puff;

const float AROUND = 6.0;  // billows round the cylinder (whole, so the seam matches)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Value noise repeating every `per` cells in x (round the cylinder).
float noise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, per);
	float x1 = mod(i.x + 1.0, per);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

// Height in billows: a billow is about as tall as the column is wide there, so they are small and
// quick near the pod and grow as the column spreads (the wall's radius goes 1 m -> 22 m; this is
// the integral of height / (1.6 * radius)). Without it the narrow foot showed only long streaks.
float rows(float hh) {
	return 9.5 * log(1.0 + 21.0 * hh);
}

// Billows rolling up the column: big shapes, then smaller ones on them.
float billows(float u, float hh, float t) {
	float y = rows(hh);
	vec2 p = vec2(u * AROUND, y - t * 0.9);
	p.x += (noise(vec2(u * AROUND, y * 0.3 - t * 0.3), AROUND) - 0.5) * 2.0;
	return noise(p, AROUND) * 0.65 + noise(p * 2.0 + vec2(0.0, 5.3), AROUND * 2.0) * 0.35;
}

void vertex() {
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
	puff = billows(UV.x, h, TIME);
	// The wall bulges out where a billow is, more higher up where the smoke has spread.
	vec2 r = VERTEX.xz;
	VERTEX.xz = r * (1.0 + bulge * (puff - 0.45) * 2.0 * smoothstep(0.0, 0.05, h));
	float w = sin(TIME * 0.11 + h * 3.0) * 0.15;
	VERTEX.x += (h * h) * lean * (1.0 + w);
	VERTEX.z += (h * h) * lean * 0.35 + sin(TIME * 0.07 + h * 5.0) * h * 4.0;
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 vpos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	edge = abs(dot(n, normalize(-vpos)));
}

void fragment() {
	float n = billows(UV.x, h, TIME);
	float fine = noise(vec2(UV.x * AROUND * 4.0, rows(h) * 4.0 - TIME * 3.6), AROUND * 4.0);
	float d = n * 0.88 + fine * 0.12;
	// Thin, ragged rims: towards the outline only the thickest billows are left, so the column never
	// shows the straight side of the tube it is drawn on.
	float rim = smoothstep(0.24, 0.88, edge);
	float body = smoothstep(0.34 + 0.26 * (1.0 - rim), 0.66 + 0.24 * (1.0 - rim), d) * rim;
	float rise = smoothstep(0.0, 0.012, h) * (1.0 - smoothstep(0.08, 0.42, h));
	float dist = length(VERTEX);
	float a = body * rise * opacity * smoothstep(near_fade, near_fade * 3.0, dist);
	// Each billow lit on its top and shadowed under it: brighter where the noise climbs.
	float shade = 0.7 + 0.5 * smoothstep(0.35, 0.8, d);
	vec3 col = mix(base_color.rgb, top_color.rgb, smoothstep(0.0, 0.22, h)) * shade;
	ALBEDO = col;
	NORMAL = normalize(NORMAL + VIEW);  // soft, cloud-like: no hard lit and dark sides
	ROUGHNESS = 1.0;
	EMISSION = glow_color.rgb * 0.25 * (1.0 - smoothstep(0.0, 0.015, h)) + col * 0.03;
	ALPHA = clamp(a, 0.0, 1.0);
}
