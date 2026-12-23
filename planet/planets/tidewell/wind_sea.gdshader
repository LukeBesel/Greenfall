shader_type spatial;
// The storm on the sea near Lumi (wind_sky.gd): laid over the calm water of planet/sites/
// sphere_water.gd and over a base's own sea (ocean.gdshader) as their material's next pass while the wind is up, and taken off again after.
// A long slow swell runs with the wind, never lower than the calm water and flat along the shore,
// so nothing that floats or stands there is flooded; the crests are glassy green and break white.
// The shore: COLOR.b, the distance to land / 32 m (SphereWater._shore_col), or a base's map of its bed.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float strength = 0.0;
uniform float lift_m = 0.5;        // how high a crest stands over the calm water at strength 1
uniform bool base_sea = false;
uniform sampler2D near_tex : filter_linear;  // the bed's height, m (sites.gd _bake_local)
uniform float near_size = 200.0;
uniform float sea_y = 0.14;
uniform vec3 anchor = vec3(0.0);   // the waves are counted from here: the numbers stay small
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec3 side = vec3(0.0, 0.0, 1.0);
uniform vec3 trough_col : source_color = vec3(0.03, 0.08, 0.1);
uniform vec3 crest_col : source_color = vec3(0.12, 0.27, 0.28);
uniform vec3 foam_col : source_color = vec3(0.7, 0.78, 0.78);

varying vec2 at;       // metres down the wind, across it
varying float swell;   // 0 trough .. 1 crest
varying float offshore;  // how freely the water stands up: from about 4 to 27 m off the land
varying float broken;    // how freely it breaks: from the first few metres on

float hash2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Three trains of 46, 31 and 19 m, each a little across the others: no straight ranks.
float waves(vec2 p, float t) {
	float a = sin(p.x * 0.1366 + p.y * 0.031 - t * 0.72);
	float b = sin(p.x * 0.1886 - p.y * 0.078 - t * 0.94 + 1.7);
	float c = sin(p.x * 0.3003 + p.y * 0.139 - t * 1.31 + 4.2);
	return 0.5 + 0.5 * (a * 0.5 + b * 0.32 + c * 0.18);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 r = w - anchor;
	at = vec2(dot(r, wind), dot(r, side));
	if (base_sea) {
		float depth = sea_y - textureLod(near_tex, VERTEX.xz / near_size + 0.5, 0.0).r;
		offshore = smoothstep(0.4, 2.6, depth);
		broken = smoothstep(0.05, 1.0, depth);
	} else {
		offshore = smoothstep(0.12, 0.85, COLOR.b);
		broken = smoothstep(0.05, 0.4, COLOR.b);
	}
	swell = waves(at, TIME);
	VERTEX += NORMAL * (0.02 + lift_m * strength * offshore * swell * swell);
}

void fragment() {
	float px = max(length(dFdx(at)), length(dFdy(at)));
	float fine = 1.0 - smoothstep(0.25, 1.1, px);
	float s = waves(at, TIME);
	float front = clamp((s - waves(at - vec2(2.2, 0.0), TIME)) * 2.6 + 0.5, 0.0, 1.0);
	float chop = vnoise(at * vec2(0.55, 0.3) - vec2(TIME * 0.55, 0.0));
	float small = mix(0.5, vnoise(at * vec2(2.3, 1.3) - vec2(TIME * 1.1, TIME * 0.1)), fine);
	vec3 col = mix(trough_col, crest_col, smoothstep(0.35, 0.95, s + (chop - 0.5) * 0.3) * mix(0.55, 1.0, front));
	col *= mix(0.86, 1.14, small);
	// White tops: where a crest is high and the chop agrees, torn into lace close by.
	float bits = mix(0.5, vnoise(at * vec2(5.2, 3.7) - vec2(TIME * 1.3, 0.0) + chop * 2.0) * 0.6 + vnoise(at * vec2(11.0, 8.3)) * 0.4, 1.0 - smoothstep(0.06, 0.3, px));
	float crown = smoothstep(0.58, 0.9, s * 0.72 + chop * 0.4);
	float cap = crown * smoothstep(0.78 - crown * 0.42, 1.0 - crown * 0.3, small * 0.5 + bits * 0.62) * 0.8;
	// Foam drawn out into long lines down the wind.
	float line = smoothstep(0.66, 0.86, vnoise(at * vec2(0.05, 0.62) - vec2(TIME * 0.06, chop * 0.6))) * mix(0.35, small, fine);
	float white = clamp(cap * smoothstep(0.1, 0.8, strength) + line * 0.3 * smoothstep(0.35, 1.0, strength), 0.0, 1.0) * mix(0.2, 1.0, broken);
	ALBEDO = mix(col, foam_col, white);
	ALPHA = max(smoothstep(0.0, 0.9, strength) * mix(0.6, 0.9, broken), white * 0.9);
}
