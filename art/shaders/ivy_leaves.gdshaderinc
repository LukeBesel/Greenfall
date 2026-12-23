// Shared between the layered brick-front cards and the opaque masonry shader.
// Distance to the nearest folded blade, its colour seed and the light on its midrib.
vec3 ivy_leaf(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 offset = vec2(0.0);
	float best = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float hh = h21(i + o);
			vec2 c = o + vec2(hh, fract(hh * 57.3)) - f;
			float d = dot(c, c);
			if (d < best) {
				best = d;
				offset = c;
				id = fract(hh * 13.7);
			}
		}
	}
	// Leaf shoulders on either side of the stem, tapering to a hanging tip.
	// The offset points *to* the centre, so its y is positive at the tip.
	float tilt = (id - 0.5) * 1.18;
	float rib = abs(offset.x + tilt * offset.y);
	float along = offset.y - tilt * offset.x;
	float width = rib * (1.02 + clamp(along, -0.13, 0.58) * 0.94);
	float notch = max(0.0, -along - 0.15) * (1.0 - smoothstep(0.02, 0.18, rib));
	float shape = length(vec2(width, along * 0.76)) + notch * 0.53;
	return vec3(shape, id, 1.0 - smoothstep(0.008, 0.046, rib));
}

// Keep the body of a vine rooted in the strip at the foot of the wall.
// Compress its low noise vertically without moving the individual leaves.
vec2 ivy_root(vec2 p, float h) {
	return p + vec2(0.0, 0.88 * max(0.0, 0.74 - h));
}

// Both mural and projecting layers have the same subdued olive and chestnut
// palette. Darken the spaces between leaves so each crown has some depth.
vec3 ivy_colour(vec3 lf, float detail, float dry) {
	float tone = mix(0.5, lf.y, detail);
	vec3 leafy = mix(vec3(0.046, 0.082, 0.037), vec3(0.14, 0.188, 0.085), tone);
	vec3 autumn = mix(vec3(0.050, 0.038, 0.024), vec3(0.165, 0.118, 0.066), tone);
	float old = dry + step(0.935, lf.y) * 0.38 * detail;
	vec3 c = mix(leafy, autumn, clamp(old, 0.0, 1.0));
	float shade = smoothstep(0.20, 0.52, lf.x);
	return c * (1.0 + (0.18 * lf.z - 0.58 * shade) * detail);
}

// A climbing leader with alternating sprays of leaves. Three-metre masonry joints
// leave the shop entrances clear. The tips spread out above the lintels.
float ivy_runner(vec2 p, float seed, float spread) {
	if (spread < 0.12 || p.y > 11.0) {
		return 0.0;
	}
	float bay = floor(p.x / 3.0 + 0.5);
	float id = h21(vec2(bay, seed + 3.7));
	float height = (4.4 + 6.6 * id) * smoothstep(0.12, 0.94, spread);
	if (id < 0.36 || p.y >= height) {
		return 0.0;
	}
	float upper = smoothstep(2.6, 4.5, p.y);
	float turn = sin(p.y * 1.65 + id * 13.0) * (0.06 + 0.24 * upper);
	float x = p.x - bay * 3.0 - turn;
	float tip = 1.0 - smoothstep(height - 0.42, height, p.y);
	float y = p.y * (4.0 + id);
	float side = mod(floor(y), 2.0) * 2.0 - 1.0;
	float width = (0.14 + 0.2 * upper) * (0.7 + 0.3 * spread);
	float branch = abs(x - side * width * 0.45) / width + abs(fract(y) - 0.5);
	float stem = 1.0 - smoothstep(0.028, 0.065, abs(x));
	return max(stem, 1.0 - smoothstep(0.36, 0.86, branch)) * tip;
}
