// [ochre-finish] Shared by the finish film's ground and water, so the pools' edges in the ground and
// the water lying in them are one line.

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * vn(p); p = p * 2.03 + 17.3; a *= 0.5; } return v; }

// A bench's pools: arc = metres along the middle of the bench, across = 0 at its crest .. 1 at the
// wall behind it. Above 0 inside a pool, about in metres from its bank; low earth banks part them.
float pool_in(float arc, float across, float bench) {
	bench = floor(bench + 0.5);  // it comes interpolated: a hair off makes another random number
	float w = (vn(vec2(arc * 0.05, bench * 7.3)) - 0.5) * 2.6 + (vn(vec2(arc * 0.21, bench * 3.1 + 5.0)) - 0.5) * 1.0;
	float m = across * 10.0;
	float side = min(m - 1.1 - w * 0.22, 7.9 + w * 0.55 - m);
	float cell = arc / 31.0 + bench * 0.37;
	float jig = (h21(vec2(floor(cell + 0.5), bench)) - 0.5) * 0.5 + (vn(vec2(across * 4.0, floor(cell + 0.5))) - 0.5) * 0.12;
	float bund = abs(fract(cell + 0.5 + jig) - 0.5) * 31.0 - 0.8;
	return min(side, bund);
}

// How far the water has got here, in metres behind its own ragged front (below 0: still dry).
float pool_fill(float pools, float away, float arc, float across, float bench) {
	return pools - away - bench * 2.5 + (vn(vec2(arc * 0.22, across * 5.0 + bench * 9.0)) - 0.5) * 13.0 - abs(across - 0.45) * 12.0;
}
