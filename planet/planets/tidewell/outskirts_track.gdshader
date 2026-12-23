shader_type spatial;
// [tw-sea] The boardwalk between Tidewell's bases (outskirts_meshes.gd _track): weathered boards
// laid across a strip that is one unit long and stretched per instance. COLOR.a 1 = the deck
// (boards, some gone in the ruin), 0 = kerbs and skirts (plain timber).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.62, 0.55, 0.46);
uniform float board_m = 0.24;
uniform float missing = 0.0;  // share of boards gone

varying float along;
varying float across;
varying flat float strip;  // flat: interpolated, it shifts by a hair per pixel and the hashes below turn to speckle

float h11(float n) { return fract(sin(n * 91.345) * 47453.5453); }

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	along = VERTEX.z * length(MODEL_MATRIX[2].xyz);
	across = VERTEX.x;
	strip = mod(floor(dot(MODEL_MATRIX[3].xyz, vec3(3.1, 5.7, 7.3))), 97.0);
}

void fragment() {
	float b = along / board_m;
	float id = floor(b) + strip * 13.0;
	float r = h11(id);
	float r2 = h11(id + 0.37);
	// Grain runs along each board, damp blotches run over several.
	bool deck = COLOR.a > 0.5;
	vec2 g = deck ? vec2(across * 1.6 + r * 31.0, fract(b) * 5.0 + r2 * 60.0) : vec2(along * 1.2, across * 30.0);
	float grain = vnoise(g) * 0.6 + vnoise(g * vec2(2.3, 2.9)) * 0.4;
	float damp = smoothstep(0.35, 0.75, vnoise(vec2(across * 1.1, along * 0.45) + strip));
	vec3 c = tint * mix(0.72, 1.14, grain) * mix(1.0, 0.66, damp);
	if (COLOR.a > 0.5) {
		// Boards end unevenly, lie in their own tone and leave a dark gap between them.
		if (r2 < missing || abs(across) > 1.16 - 0.1 * r) { discard; }
		c *= mix(0.72, 1.12, r);
		float px = fwidth(b);
		float gap = smoothstep(0.02, 0.07 + px, min(fract(b), 1.0 - fract(b)));
		c *= mix(mix(0.25, 1.0, gap), 0.88, smoothstep(0.35, 1.0, px));  // far off the gaps melt into the tone
	} else {
		c *= 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
