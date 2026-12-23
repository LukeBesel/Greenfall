// Shared by the lake_*.gdshader files (lake_props.gd): value noise, broken-line noise, cells.
float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Straight between its points: facets, so an edge reads as broken, not as a wave.
float facet(float x) {
	float i = floor(x);
	return mix(h11(i + 71.0), h11(i + 72.0), fract(x));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.7) * 0.29 + vnoise(p * 4.4 + 3.1) * 0.16;
}

// Cells: x = how far to the nearest border (about metres / 2), y = the cell's own number,
// zw = from the cell's middle to here.
vec4 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	vec2 to = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.12 + 0.76 * vec2(h21(i + g), h21(i + g + 7.3));
			vec2 v = f - g - o;
			float d = length(v);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = h21(i + g + 3.1);
				to = v;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec4(d2 - d1, id, to);
}

// The same spot on the screen, a little nearer: nothing laid on the ice flickers with it far away.
vec4 lifted(mat4 projection, vec3 view_pos) {
	return projection * vec4(view_pos * 0.9975, 1.0);
}
