shader_type spatial;
// [a2] Town streets and pavements (planet/sites/town_road.gd), after the owner's world target
// (art/concept/world_target.jpg): dark damp asphalt and stone, tar-sealed cracks, patches, gutters
// that hold water, puddles that mirror the sky. One surface language for every street of a town.
// The clean-up shows on it: under junk the surface lies under a dull dusty film with stains and no
// sheen; a cleaned stretch is dark, damp and crisp.
//   UV       site metres (x, z)
//   UV2.x    owner cell (the globe's state texture; -1 = none), UV2.y across the strip -1..1
//   COLOR.a  how solid the strip is here (ends break up into the ground)
render_mode diffuse_burley;

uniform sampler2D state_tex : filter_nearest;
uniform int state_w = 512;
uniform sampler2D surf_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surf_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.22;
uniform vec3 tint : source_color = vec3(0.3, 0.3, 0.31);
uniform float paving = 0.0;      // 1: pavement slabs (joints, kerb stones) instead of asphalt
uniform float wetness = 0.8;
uniform vec3 film : source_color = vec3(0.15, 0.135, 0.118);  // the dust and grime over an uncleaned stretch
uniform vec3 pos_seed = vec3(0.0);  // per town: the same street pattern does not repeat from town to town

// [fx] The clean trail (art/clean_trail.gd; CleanTrail.register): 1 where junk was taken near Lumi.
uniform sampler2D trail_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec3 trail_ax = vec3(1.0, 0.0, 0.0);
uniform vec3 trail_az = vec3(0.0, 0.0, 1.0);
uniform vec3 trail_dir = vec3(0.0, 1.0, 0.0);
uniform float trail_size = 0.0;

varying float v_junk;
varying vec3 v_wpos;

void vertex() {
	int idx = int(UV2.x + 0.5);
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_junk = 0.0;
	if (UV2.x > -0.5) {
		vec4 st = texelFetch(state_tex, ivec2(idx % state_w, idx / state_w), 0);
		float s_id = floor(st.g * 255.0 / 36.0 + 0.5);
		v_junk = (s_id < 0.5 || s_id > 4.5) ? st.r : 0.0;
	}
}

float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Average a thin line over a pixel. The joint fades as it gets smaller than
// a pixel instead of aliasing into a moving grid at shallow camera angles.
float line_cover(float dist, float radius, float footprint) {
	float aa = max(footprint * 0.5, radius * 0.4);
	return clamp((radius + aa - dist) / (2.0 * aa), 0.0, min(radius / aa, 1.0));
}

void fragment() {
	vec2 p = UV + pos_seed.xz;
	vec2 footprint = fwidth(p);
	float far_view = smoothstep(0.05, 0.26, max(footprint.x, footprint.y));
	float across = abs(UV2.y);
	float brk = vnoise(p * 0.9) * 0.6 + vnoise(p * 3.1) * 0.4;
	vec3 tex = texture(surf_alb, p * tex_scale).rgb;
	float tl = dot(tex, vec3(0.333));
	vec3 c = mix(vec3(tl), tex, 0.5) * tint * 2.2;
	float big = vnoise(p * 0.07) * 0.6 + vnoise(p * 0.23 + 4.0) * 0.4;
	c *= mix(0.8, 1.15, big);
	float seam = 0.0;
	float lane = 0.0;
	if (paving > 0.5) {
		// slabs 1.3 m: each its own tone, dark joints, a few cracked or sunk
		vec2 g = p / 1.3;
		vec2 id = floor(g);
		vec2 f = fract(g);
		float hs = h21(id);
		c *= mix(0.86, 1.1, hs);
		vec2 j = min(f, 1.0 - f) * 1.3;
		seam = max(line_cover(j.x, 0.012, footprint.x), line_cover(j.y, 0.012, footprint.y));
	} else {
		// A saw-cut repair with worn tar around its perimeter.
		vec2 g = p / 7.0;
		vec2 id = floor(g);
		vec2 f = fract(g);
		float hp = h21(id + 7.7);
		if (hp > 0.62) {
			vec2 c0 = vec2(0.25 + 0.5 * h21(id + 1.3), 0.25 + 0.5 * h21(id + 2.9));
			vec2 hw = vec2(0.1 + 0.16 * h21(id + 4.1), 0.08 + 0.14 * h21(id + 5.3));
			vec2 d = (abs(f - c0) - hw) * 7.0;
			float rim = max(d.x, d.y) + (brk - 0.5) * 0.09;
			float aa = max(0.015, 0.5 * max(footprint.x, footprint.y));
			float inside = 1.0 - smoothstep(-aa, aa, rim);
			c = mix(c, c * mix(0.8, 1.14, h21(id + 9.1)), inside);
			seam = line_cover(abs(rim), 0.026, 2.0 * aa) * (0.45 + brk * 0.45);
		}
		// wheel-polished lanes: a touch smoother and darker
		lane = smoothstep(0.25, 0.4, across) * (1.0 - smoothstep(0.55, 0.7, across));
		c *= mix(1.0, 0.9, lane * 0.6);
	}
	// tar-sealed cracks wander across both
	float cr = vnoise(p * 0.33 + 11.0) * 0.65 + vnoise(p * 1.1 + 3.0) * 0.35 - 0.5;
	float crack = line_cover(abs(cr), 0.008, fwidth(cr)) * smoothstep(0.35, 0.6, vnoise(p * 0.12 + 20.0));
	seam = max(seam, crack);
	c = mix(c, vec3(0.012, 0.012, 0.013), seam * 0.85);
	// gutter: grime and leaf mould gather at the strip's edges
	float gut = smoothstep(0.82, 0.98, across) * (1.0 - paving);
	c = mix(c, c * vec3(0.62, 0.58, 0.5), gut * 0.8);
	// water: damp patches, and standing water in the dips and gutters
	float pn = vnoise(p * 0.19 + 31.0) * 0.6 + vnoise(p * 0.71 + 5.0) * 0.4 + gut * 0.16 - seam * 0.03;
	// the film over an uncleaned stretch: dust, dried mud, stains; it drinks the water's sheen
	float fn = vnoise(p * 0.5 + 50.0) * 0.5 + vnoise(p * 2.3) * 0.3 + tl * 0.6;
	// patchy: dried mud lies in sheets with the surface showing between them, thicker in the gutters
	float sheet = smoothstep(0.38, 0.62, vnoise(p * 0.21 + 90.0) * 0.6 + vnoise(p * 0.9 + 13.0) * 0.4 + gut * 0.25);
	float lies = smoothstep(0.08, 0.5, v_junk);
	if (trail_size > 0.0) {
		// near Lumi the film lies where junk still lies: a sweep leaves a dark clean path
		vec2 tuv = vec2(dot(v_wpos, trail_ax), dot(v_wpos, trail_az)) / trail_size + 0.5;
		vec2 te = min(tuv, 1.0 - tuv);
		float cover = smoothstep(0.0, 0.1, min(te.x, te.y)) * step(0.0, dot(v_wpos, trail_dir));
		float swept = smoothstep(0.35, 0.6, texture(trail_tex, tuv).r + (fn - 0.7) * 0.3);
		lies = mix(lies, step(0.004, v_junk) * (1.0 - swept), cover);
	}
	float dirty = lies * mix(0.35, 1.0, sheet) * smoothstep(0.3, 0.95, fn + v_junk * 0.3);
	float stain = smoothstep(0.55, 0.75, vnoise(p * 0.37 + 70.0)) * lies;
	float exposed = 1.0 - dirty * 0.85;
	// Shallow ruts retain rain. Dirt interrupts the reflection until the sweep clears it.
	pn += lane * 0.06;
	float damp = smoothstep(0.3, 0.75, pn) * wetness;
	float puddle = smoothstep(0.68, 0.77, pn) * wetness * exposed;
	c *= mix(1.0, 0.78, damp);
	c = mix(c, film * (0.6 + 0.6 * fn), dirty * 0.7);
	c = mix(c, c * vec3(0.5, 0.42, 0.34), stain * 0.6);
	c = mix(c, c * 0.7, puddle);
	ALBEDO = c;
	float rough = mix(0.9, 0.43 - lane * 0.08, damp * exposed);
	rough = mix(rough, 0.4, seam * 0.5 * exposed);
	ROUGHNESS = mix(rough, mix(0.16, 0.29, far_view), puddle);
	SPECULAR = mix(0.4, 0.5, puddle);
	NORMAL_MAP = texture(surf_nrm, p * tex_scale).rgb;
	NORMAL_MAP_DEPTH = (1.0 - puddle) * mix(0.85, 0.4, damp) * mix(1.0, 0.5, dirty) * (1.0 - far_view * 0.6);
	// Break up the strip ends after calculating derivatives for the seams and mipmaps.
	if (COLOR.a < 0.999 && COLOR.a < brk * 0.9 + 0.05) {
		discard;
	}
}
