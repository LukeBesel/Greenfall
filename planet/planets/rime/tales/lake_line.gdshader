shader_type spatial;
// A ferrymen's line in the ice (lake_props.gd line_mesh(), set_line()). UV = (metres along, metres
// across from the middle). Before: two faint frosted grooves an old sledge left. Carved: the ice has
// split along it, a jagged crack with cold light deep inside, side cracks and lifted plates.
// done: one texel a piece, r = how far it has opened, g = how fresh it is.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform sampler2D done : filter_linear, repeat_disable, hint_default_black;
uniform float len = 10.0;
uniform float width = 0.4;
uniform float seed = 0.0;
uniform vec2 hint = vec2(0.0);  // from, to: metres of the piece that shimmers
uniform float glow = 0.0;
uniform vec3 light : source_color = vec3(0.16, 0.68, 1.0);

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
	POSITION = lifted(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

float middle(float s) {
	return (facet(s * 1.15 + seed) - 0.5) * 0.2 + (facet(s * 4.1 + seed) - 0.5) * 0.07;
}

void fragment() {
	float s = UV.x;
	float y = UV.y;
	float px = max(length(fwidth(lpos.xz)) * 0.7, 0.002);
	vec2 dn = texture(done, vec2(s / len, 0.5)).rg;
	float ends = smoothstep(0.0, 0.25, s) * smoothstep(0.0, 0.25, len - s);
	float edge = 1.0 - smoothstep(width * 0.7, width * 1.0, abs(y));

	// ---- the old line ----
	float y0 = y - (vnoise(vec2(s * 0.4 + seed, 3.0)) - 0.5) * 0.08;
	float worn = 0.3 + 0.7 * smoothstep(0.25, 0.6, vnoise(vec2(s * 1.1 + seed, 8.0)));
	float gd = abs(abs(y0) - 0.055);
	float groove = (1.0 - smoothstep(0.009, 0.009 + px, gd)) * min(1.0, 0.03 / px) * worn;
	float frost = exp(-y0 * y0 / 0.016) * (0.25 + 0.75 * vnoise(vec2(s * 9.0, y * 26.0))) * (0.5 + 0.5 * worn);
	float old_a = clamp(frost * 0.6 + groove * 0.6, 0.0, 0.85) * ends;
	vec3 old_c = mix(vec3(0.62, 0.74, 0.83), vec3(0.85, 0.92, 0.97), groove);
	// The hint: light runs softly under the frost of the next piece.
	float here = smoothstep(hint.x - 0.3, hint.x + 0.3, s) * (1.0 - smoothstep(hint.y - 0.3, hint.y + 0.3, s)) * glow;
	float run = 0.55 + 0.45 * sin(s * 2.6 - TIME * 2.2);
	float shim = 1.35 * here * exp(-y0 * y0 / 0.03) * (0.35 + 0.65 * run) * (0.6 + 0.4 * vnoise(vec2(s * 7.0, y * 18.0)));

	// ---- the crack ----
	float grow = smoothstep(0.0, 1.0, clamp(dn.r * 1.7 - 0.7 * facet(s * 1.7 + 3.0), 0.0, 1.0));
	float d0 = y - middle(s);
	float d = abs(d0);
	float w = (0.008 + 0.045 * pow(facet(s * 2.3 + 9.0 + seed), 1.6)) * grow;
	float core = (1.0 - smoothstep(w, w + px, d)) * step(0.01, grow) * min(1.0, (w + 0.015) / px);
	// Side cracks: they leave the split at a slant, bend, thin out.
	float side = 0.0;
	const float GAP = 0.3;
	float base = floor(s / GAP);
	for (int i = -2; i <= 2; i++) {
		float id = base + float(i);
		float h = h11(id + 13.0 + seed);
		float h2 = h11(id * 1.7 + 5.0 + seed);
		float s0 = (id + h) * GAP;
		float sg = h2 > 0.5 ? 1.0 : -1.0;
		float t = sg * (y - middle(s0));
		float reach = (0.1 + 0.9 * h * h) * width * 0.95 * grow;
		float lean = mix(0.35, 1.5, fract(h2 * 7.0)) * (fract(h * 9.0) > 0.35 ? 1.0 : -1.0);
		float sl = s0 + lean * t + (facet(t * 9.0 + id) - 0.5) * 0.09;
		float db = abs(s - sl) / sqrt(1.0 + lean * lean);
		float thin = 0.011 * (1.0 - clamp(t / max(reach, 0.01), 0.0, 1.0)) + 0.002;
		float a = (1.0 - smoothstep(thin, thin + px, db)) * min(1.0, (thin + 0.009) / px);
		side = max(side, a * step(0.0, t) * (1.0 - smoothstep(reach * 0.75, reach, t)));
	}
	// Plates knocked loose beside it.
	vec4 pl = cells(vec2(s * 3.6, y * 5.4) + (vec2(vnoise(lpos.xz * 5.0), vnoise(lpos.xz * 5.0 + 8.0)) - 0.5) * 1.3 + seed);
	float broken = grow * (1.0 - smoothstep(0.06, 0.3, d + (pl.y - 0.5) * 0.24));
	float seam = (1.0 - smoothstep(0.01, 0.03 + px * 5.0, pl.x)) * broken * smoothstep(0.3, 0.6, vnoise(lpos.xz * 3.0 + 40.0));
	float rime = grow * exp(-max(d - w, 0.0) / 0.035) * (0.3 + 0.7 * vnoise(lpos.xz * 31.0));

	// Light comes up from the split and is caught by the plates and the side cracks.
	float power = grow * (0.62 + 1.25 * dn.g) * (0.8 + 0.2 * sin(s * 0.9 - TIME * 0.7)) * (0.72 + 0.28 * vnoise(vec2(s * 1.3 - TIME * 0.12, 2.0)));
	float halo = exp(-d / 0.05) * 0.5 + exp(-d / 0.17) * 0.24;
	// It shines through crushed ice: in feathers that stand away from the split.
	halo *= 0.35 + 1.1 * vnoise(vec2(s * 17.0 + d * 6.0, d * 5.0 + sign(d0) * 7.0)) * mix(0.8, 1.0, vnoise(vec2(s * 41.0, d * 9.0)));
	halo *= (0.55 + 0.75 * pl.y) * edge;
	// Where it gapes one sees down between two lit edges into the dark.
	float gape = smoothstep(0.018, 0.045, w) * (1.0 - smoothstep(w * 0.25, w * 0.8, d));
	float in_core = core * (1.0 - 0.8 * gape);
	vec3 e = light * (halo * 0.9 + side * 0.75 + seam * 0.35) + mix(light, vec3(0.75, 0.97, 1.0), 0.55) * in_core * 1.5;

	float crack_a = clamp(max(max(core, side * 0.85), max(broken * 0.24 + seam * 0.35, max(rime * 0.75, halo * grow * 0.75))), 0.0, 1.0) * ends;
	vec3 crack_c = mix(vec3(0.05, 0.16, 0.26), vec3(0.32, 0.5, 0.62), broken * pl.y);
	crack_c = mix(crack_c, vec3(0.86, 0.94, 1.0), clamp(rime * 0.9 + seam * 0.4, 0.0, 1.0));
	crack_c = mix(crack_c, vec3(0.02, 0.1, 0.14), core);

	float k = smoothstep(0.0, 0.35, grow);
	float a_old = old_a * (1.0 - k * 0.8);
	float a = clamp(a_old + crack_a * (1.0 - a_old), 0.0, 1.0);
	a = max(a, shim * 0.7);
	ALBEDO = mix(old_c, crack_c, clamp(crack_a / max(a_old + crack_a, 0.001), 0.0, 1.0));
	vec3 n = normalize(vec3((h11(pl.y * 71.0) - 0.5) * 0.22 * broken, 1.0, (h11(pl.y * 37.0) - 0.5) * 0.22 * broken));
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n, 0.0))).xyz);
	ROUGHNESS = mix(0.7, 0.25, broken);
	SPECULAR = 0.15;
	EMISSION = (e * power * ends + light * shim * 0.9) / max(a, 0.12) + vec3(0.008, 0.03, 0.065) * broken;
	ALPHA = a;
}
