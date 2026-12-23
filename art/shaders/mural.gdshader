shader_type spatial;
// A ghost sign: an old advert painted straight on a brick end wall, faded and worn down to the brick
// (docs/ART_DIRECTION.md 9.1: plain painted signs with real words, saturation under 0.3). The
// lettering is one channel of art/signs/ghost_signs.png (tools/make_ghost_signs.py).
render_mode cull_back;

uniform vec2 size = vec2(10.0, 8.0);  // of the wall, metres
uniform float seed = 0.0;
uniform vec4 pick = vec4(1.0, 0.0, 0.0, 0.0);  // which sign
uniform vec3 ground : source_color = vec3(0.2, 0.3, 0.27);
uniform vec3 letters : source_color = vec3(0.78, 0.73, 0.62);
uniform sampler2D signs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wall_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 wall_tint : source_color = vec3(0.86, 0.77, 0.7);

const float BRICKS = 0.38;  // texture tiles a metre
const float SHAPE = 1.3333;  // of a sign: width to height

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = vec2(UV.x * size.x, (1.0 - UV.y) * size.y);
	vec3 brick = texture(wall_tex, p * BRICKS).rgb;
	float bright = dot(brick, vec3(0.33));
	vec3 wall = mix(brick, vec3(bright), 0.3) * wall_tint;

	// The board: as large as fits, a little above the middle of the wall.
	float w = min(size.x * 0.9, (size.y - 1.6) * SHAPE);
	vec2 board = vec2(w, w / SHAPE);
	vec2 at = (p - vec2(size.x * 0.5, size.y * 0.54)) / board + 0.5;
	vec2 edge = min(at, 1.0 - at) * board;
	float inside = smoothstep(0.0, 0.05, min(edge.x, edge.y));
	float ink = dot(texture(signs, vec2(at.x, 1.0 - at.y)), pick) * inside;

	// Lead white outlives the ground colour, so the letters are the last to go. Rain takes the paint
	// in long runs, the mortar joints lose it first, and it thins towards the bottom.
	float runs = noise(vec2(p.x * 5.0 + seed, p.y * 0.35)) * 0.6 + noise(vec2(p.x * 17.0, p.y * 0.8 + seed)) * 0.4;
	float worn = noise(p * 0.45 + seed) * 0.5 + noise(p * 1.7 + seed) * 0.3 + noise(p * 7.0) * 0.2;
	float keep = mix(0.5, 0.86, ink) * smoothstep(0.95, 0.35, runs * 0.5 + worn * 0.62);
	keep *= mix(0.72, 1.0, smoothstep(0.08, 0.3, bright)) * mix(0.65, 1.0, smoothstep(0.0, 0.45, at.y));
	vec3 paint = mix(ground, letters, ink) * mix(0.75, 1.2, bright * 2.0);
	vec3 col = mix(wall, paint, keep * inside);

	// Damp from the ground, soot under the coping.
	col *= 1.0 - 0.45 * smoothstep(1.5, 0.0, p.y) * (0.5 + noise(p * 2.0));
	col *= 1.0 - 0.35 * smoothstep(1.2, 0.0, size.y - p.y) * noise(vec2(p.x * 6.0, p.y * 0.3));
	// A course of worn stone caps the bricked-up wall where it meets the building's own front.
	float top = size.y - p.y;
	float stone = 1.0 - step(0.24, top);
	float joint = smoothstep(0.012, 0.0, abs(fract(p.x / 1.15) - 0.5) * 1.15) + smoothstep(0.03, 0.0, abs(top - 0.24));
	vec3 cap = vec3(0.46, 0.42, 0.36) * (0.75 + 0.4 * noise(p * vec2(3.0, 9.0) + seed));
	col = mix(col, cap, stone) * (1.0 - 0.6 * clamp(joint, 0.0, 1.0) * (1.0 - step(0.27, top)));
	ALBEDO = col;
	ROUGHNESS = 0.92;
	NORMAL_MAP = texture(wall_nrm, p * BRICKS).rgb;
	NORMAL_MAP_DEPTH = 0.8 * (1.0 - stone);
}
