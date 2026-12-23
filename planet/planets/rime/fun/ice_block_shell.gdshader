shader_type spatial;
// [planet-rime] A block of clear ice with something inside (ice_block.gd). Two passes of one mesh: the
// far walls (far_side), drawn before the near ones, are the deep blue behind the scene; the near walls
// are clear, with a pale edge, seams and strings of bubbles that lie inside the ice. Nothing reads the
// screen, so it looks the same on Low. The mesh is a unit cube; the block's shape is made here.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform bool far_side = false;
uniform vec3 half_m = vec3(1.0);       // half its size, metres; it stands on y = 0
uniform float seed = 0.0;
uniform float melt = 0.0;              // 0 a whole block .. 1 gone
uniform vec3 belly = vec3(0.0, 0.5, 1.0);  // where Lumi leans (block metres)
uniform float warmth = 0.0;            // 0..1 while he does
uniform vec3 clear_col : source_color = vec3(0.60, 0.80, 0.90);
uniform vec3 deep_col : source_color = vec3(0.10, 0.34, 0.52);
uniform vec3 frost_col : source_color = vec3(0.90, 0.95, 1.0);

varying vec3 lpos;
varying vec3 lnrm;
varying vec3 whole;   // where this bit of wall was before it melted: seams and frost stay put
varying vec3 eye;
varying vec3 half_now;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 p = VERTEX * half_m;
	float r = min(0.17, min(half_m.x, half_m.z) * 0.3);
	vec3 core = clamp(p, -(half_m - r), half_m - r);
	vec3 n = normalize(p - core + VERTEX * 1e-4);
	p = core + n * r;
	whole = p + vec3(0.0, half_m.y, 0.0);
	// Sawn and wind-worn: no wall is quite flat.
	float worn = vn3(whole * 1.1 + seed) - 0.5;
	p += n * (worn * 0.15 + (vn3(whole * 3.1 + seed) - 0.5) * 0.035);
	p.x += p.y * 0.035 * sin(seed * 3.7);
	p.y += half_m.y;
	// It melts from the outside: first where he leans, then all over, faster in some places.
	float near = exp(-dot(whole - belly, whole - belly) * 2.2);
	float swing = melt * (1.0 - melt) * 4.0;
	float gone = clamp(melt + swing * ((vn3(whole * 0.8 + seed + 9.0) - 0.5) * 0.36 + near * 0.32), 0.0, 1.0);
	p.xz *= mix(1.0, 0.42, gone);
	p.y *= mix(1.0, 0.03, pow(gone, 1.25));
	p.xz += normalize(-belly.xz + vec2(1e-4)) * near * 0.22 * smoothstep(0.0, 0.12, melt) * (1.0 - melt);
	p.y -= 0.16 * (1.0 - smoothstep(0.0, 0.32, whole.y));  // its foot is in the snow
	half_now = half_m * vec3(mix(1.0, 0.42, melt), mix(1.0, 0.03, pow(melt, 1.25)), mix(1.0, 0.42, melt));
	n = normalize(mix(n, normalize(vec3(p.x, p.y * 0.6 - half_now.y * 0.5, p.z) + vec3(0.0, 1e-3, 0.0)), melt * 0.75));
	VERTEX = p;
	NORMAL = n;
	lpos = p;
	lnrm = n;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// Seams of a flaw: thin, broken off, never two alike.
float seam(vec3 p) {
	p += seed * vec3(1.0, 0.37, 0.71);
	float b = vn3(p * 1.4 + 3.0);
	float s = dot(p, vec3(0.62, 0.23, 0.41)) + (b - 0.5) * 0.7 + (vn3(p * 6.0) - 0.5) * 0.05;
	float w = max(0.010, fwidth(s));
	float f = abs(fract(s * 0.8 + 0.35) - 0.5);
	return (1.0 - smoothstep(0.0, w, f)) * (0.010 / w) * smoothstep(0.55, 0.8, vn3(p * 0.9 + 21.0));
}

// Air that froze on its way up: small bubbles in rising strings.
float bubbles(vec3 p) {
	vec3 q = p * vec3(5.0, 11.0, 5.0);
	vec3 c = floor(q);
	float has = step(0.86, h31(vec3(c.x, 4.0, c.z) + seed));
	vec3 o = vec3(h31(c + 1.0), h31(c + 2.0), h31(c + 3.0)) * 0.5 + 0.25;
	vec3 d = (fract(q) - o) / vec3(5.0, 11.0, 5.0);
	float s = 0.008 + 0.016 * h31(c + 5.0);
	return has * (1.0 - smoothstep(s * 0.55, s, length(d)));
}

void fragment() {
	vec3 v = normalize(lpos - eye);
	vec3 n = normalize(lnrm);
	// The wall's own ripples.
	vec3 q = whole * 4.2 + seed;
	float e0 = vn3(q);
	vec3 g = vec3(vn3(q + vec3(0.35, 0, 0)), vn3(q + vec3(0, 0.35, 0)), vn3(q + vec3(0, 0, 0.35))) - e0;
	n = normalize(n - (g - n * dot(g, n)) * 0.42);
	if (far_side) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// How much ice lies behind this wall, straight through.
	vec3 mid = vec3(0.0, half_now.y, 0.0);
	vec3 inv = 1.0 / (abs(v) + 1e-4);
	vec3 far3 = (half_now - (lpos - mid) * sign(v)) * inv;
	float thick = clamp(min(far3.x, min(far3.y, far3.z)), 0.0, 6.0);
	float thin = 1.0 - smoothstep(0.80, 1.0, melt);
	vec3 an = abs(normalize(lnrm));
	float rim = 1.0 - smoothstep(0.72, 0.96, max(an.x, max(an.y, an.z)));
	float cloud = vn3(whole * 2.3 + seed + 40.0);
	float foot = 1.0 - smoothstep(0.0, 0.34, whole.y + (cloud - 0.5) * 0.3);
	float dry = 1.0 - smoothstep(0.0, 0.3, melt);  // frost and snow go first
	float a;
	vec3 col;
	if (far_side) {
		float s = seam(lpos + 5.0) + bubbles(lpos);
		col = mix(deep_col, clear_col, 0.26 + 0.42 * smoothstep(0.0, half_now.y * 2.0, lpos.y) + (cloud - 0.5) * 0.2);
		col = mix(col, frost_col, clamp(s * 0.55 + rim * 0.5 + foot * 0.35 * dry, 0.0, 1.0));
		a = 0.60 + 0.25 * max(rim, foot * dry) + s * 0.15;
		EMISSION = mix(deep_col, clear_col, 0.55) * 0.055 * thin;
		SPECULAR = 0.2;
		ROUGHNESS = 0.35;
	} else {
		// What lies in the ice: seams and bubbles at three depths.
		float s = seam(lpos) * 0.75;
		for (int i = 0; i < 3; i++) {
			float d = 0.07 + 0.13 * float(i);
			s += bubbles(lpos + v * d) * step(d, thick) * (0.62 - 0.14 * float(i));
		}
		float tint = 1.0 - exp(-thick * 0.085);
		float snow = smoothstep(0.62, 0.86, n.y + (cloud - 0.62) * 1.1) * dry;
		float frost = max(rim * (0.34 + 0.4 * cloud) * (0.35 + 0.65 * dry), foot * 0.62 * dry);
		float white = clamp(max(max(frost, snow * 0.92), s * 0.6) + fres * 0.30, 0.0, 1.0);
		col = mix(clear_col, frost_col, white);
		a = clamp(tint + white * (1.0 - tint), 0.0, 0.95);
		// (A mix fades the shine with the wall, so the shine brings some wall of its own.)
		a = max(a, 0.10 + 0.55 * fres);
		SPECULAR = mix(0.55, 0.2, snow) * thin;
		ROUGHNESS = mix(0.07, 0.75, max(snow, frost * 0.6));
		float near = exp(-dot(whole - belly, whole - belly) * 3.2);
		EMISSION = (clear_col * 0.012 * white + vec3(1.0, 0.46, 0.14) * near * warmth * 0.20) * thin;
	}
	ALBEDO = col;
	ALPHA = a * thin;
}
