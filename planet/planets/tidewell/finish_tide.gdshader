shader_type spatial;
// [tw-finish] Tidewell at 100%: one thin sheet a few centimetres over a base's sea patch
// (finish_film.gd lays it on the SiteSea mesh itself, so it rides the same swell). It draws, in
// the sea's own metres:
//   - the last grey film on the water, ahead of the tide line;
//   - the tide line: a lace of foam with a band of fresh, bright water behind it;
//   - the reef lighting up behind the line, in a wave that spreads from `origin`: soft colonies
//     of colour on the reefs and shallows (the sea's own bed map), breathing slowly;
//   - fish: small schools as dark backs under the surface.
// Everything is 0 at rest: with film, line, reef and fish_k at 0 the sheet draws nothing.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform vec2 origin = vec2(0.0);        // where the watcher stands (sea-local x, z)
uniform vec2 dir = vec2(0.0, -1.0);     // out to sea from there (unit)
uniform float front = 60.0;             // the tide line, metres out along dir (it comes in: falls)
uniform float film = 0.0;               // 0..1 the grey film ahead of the line
uniform float line = 0.0;               // 0..1 the foam line and the fresh band
uniform float reef = 0.0;               // 0..1 the reef's light
uniform float reef_r = 0.0;             // how far the light has spread from reef_from, metres
uniform vec2 reef_from = vec2(0.0);
uniform float fish_k = 0.0;             // 0..1 the schools
uniform vec4 schools[4];                // x, z, heading, fish in it (0 = none)
uniform float radius = 48.0;            // the sea patch's
uniform float swell_amp = 0.06;         // ocean.gdshader's, so the sheet rides its swell
uniform float lift = 0.035;
uniform float detail = 1.0;             // 0 on Low: plainer noise, no fine reef structure
uniform sampler2D bed_tex : filter_linear, hint_default_black;  // R bed height (m), G reef
uniform float bed_size = 116.0;
uniform float sea_y = 0.14;
uniform bool has_bed = false;
uniform vec3 film_col : source_color = vec3(0.4, 0.42, 0.4);
uniform vec3 slick_col : source_color = vec3(0.2, 0.21, 0.2);
uniform vec3 fresh_col : source_color = vec3(0.55, 0.9, 0.86);
uniform vec3 reef_a : source_color = vec3(0.32, 0.82, 0.62);   // sea green
uniform vec3 reef_b : source_color = vec3(0.92, 0.72, 0.42);  // amber
uniform vec3 reef_c : source_color = vec3(0.3, 0.7, 0.88);    // lagoon blue
uniform vec3 reef_d : source_color = vec3(0.56, 0.48, 0.84);  // violet
uniform float reef_gain = 1.0;

varying vec3 lpos;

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

float fbm3(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.07 + 13.1) * 0.3 + vnoise(p * 4.3 + 7.7) * 0.15;
}

// Scattered round heads, one per cell at most: x how much of a head is here (0..1), y its random id.
vec4 heads(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 0.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 c = i + g;
			float r1 = h21(c + 3.1);
			if (r1 < 0.3) { continue; }  // bare sand
			vec2 o = vec2(h21(c + 11.7), h21(c + 29.3)) * 0.7 + 0.15;
			vec2 v = g + o - f;
			float ang = atan(v.y, v.x);
			float rad = mix(0.18, 0.44, r1 * r1) * (1.0 + 0.16 * sin(ang * 5.0 + r1 * 20.0) + 0.08 * sin(ang * 11.0 + r1 * 50.0));
			float k = 1.0 - smoothstep(0.35, 1.0, length(v) / rad);
			if (k > best) { best = k; id = h21(c + 47.9); }
		}
	}
	return vec4(best, id, 0.0, 0.0);
}

// ocean.gdshader's swell, heights only (keep in step with it).
float swell(vec2 p, float amp) {
	vec2 d1 = normalize(vec2(0.8, 0.6));
	vec2 d2 = normalize(vec2(0.3, 0.95));
	vec2 d3 = normalize(vec2(-0.6, 0.8));
	float k1 = 0.09, k2 = 0.16, k3 = 0.27;
	float t = TIME;
	return amp * sin(dot(p, d1) * k1 + t * sqrt(9.8 * k1))
		+ amp * 0.45 * sin(dot(p, d2) * k2 + t * sqrt(9.8 * k2) + 1.3)
		+ amp * 0.2 * sin(dot(p, d3) * k3 + t * sqrt(9.8 * k3) + 4.1);
}

void vertex() {
	VERTEX.y += swell(VERTEX.xz, swell_amp) + lift;
	lpos = VERTEX;
}

void fragment() {
	vec2 p = lpos.xz;
	float rim = 1.0 - smoothstep(0.86, 0.99, length(p) / radius);
	vec2 side = vec2(-dir.y, dir.x);
	float along = dot(p - origin, dir);
	float across = dot(p - origin, side);

	// The tide line wanders: long lobes, and a slow breathing in and out.
	float wob = (fbm3(vec2(across * 0.06, TIME * 0.04) + 3.7) - 0.5) * 5.0 + sin(across * 0.23 + TIME * 0.6) * 0.4;
	float x = front + wob - along;  // > 0 the tide has still to come (grey, toward the base), < 0 it has been (out to sea)
	float ahead = smoothstep(-0.4, 3.5, x);

	// --- The grey film: a dull skin with darker, smoother slicks drifting in it.
	float n = fbm3(p * 0.085 + vec2(TIME * 0.006, -TIME * 0.004));
	float slick = smoothstep(0.4, 0.62, n);
	vec3 col = mix(film_col, slick_col, slick);
	col *= 0.92 + 0.16 * vnoise(p * 0.9 + 5.0);
	float a = ahead * film * mix(0.74, 0.9, slick);
	float rough = mix(0.62, 0.3, slick);
	float spec = mix(0.04, 0.3, ahead * film);  // only the film has a skin to shine; the rest is the sea's own

	// --- The line itself: broken foam lace, thin streaks left behind it, and fresh water.
	float lace = fbm3(p * 0.85 + vec2(TIME * 0.22, -TIME * 0.1));
	float edge = exp(-pow((x - 0.3) / 0.75, 2.0)) * smoothstep(0.32, 0.62, lace * 0.75 + 0.25 * vnoise(p * 2.6 - TIME * 0.5));
	float behind = (1.0 - step(0.0, x));
	float trail = behind * exp(x / 5.5) * smoothstep(0.62, 0.8, 0.5 + 0.5 * sin(x * 1.9 + lace * 5.0)) * smoothstep(0.45, 0.7, vnoise(p * 1.4 + 9.0));
	float foam = clamp(edge * 0.95 + trail * 0.42, 0.0, 1.0) * line;
	float fresh = behind * exp(x / 11.0) * line;
	col = mix(col, fresh_col, clamp(fresh * (1.0 - ahead), 0.0, 1.0));
	a = max(a, fresh * 0.17);
	col = mix(col, vec3(0.95, 0.97, 0.97), foam);
	a = max(a, foam * 0.9);
	rough = mix(rough, 0.7, foam);

	// --- The reef's light, where the tide has been.
	vec3 glow = vec3(0.0);
	float clean = 1.0 - ahead;
	if (reef > 0.001) {
		float depth = 2.5;
		float reefm = 0.35;
		if (has_bed) {
			vec2 bd = texture(bed_tex, p / bed_size + 0.5).rg;
			depth = max(sea_y - bd.x, 0.02);
			reefm = bd.y;
		}
		// Seen through moving water: the picture below shifts a little.
		vec2 q = p + vec2(sin(TIME * 0.7 + p.y * 0.35), cos(TIME * 0.6 + p.x * 0.31)) * 0.14;
		// Reef grounds some tens of metres across; in them coral heads a metre or three wide, each
		// its own colour, with a soft spill of light in the water round it.
		float zone = smoothstep(0.3, 0.52, fbm3(q * 0.055 + 11.0));
		// Coral heads: scattered round colonies, each its own size and its own one colour.
		vec4 c1 = heads(q * 0.42);
		vec4 c2 = heads(q * 0.95 + 17.3);
		float big = c1.x, small = c2.x * 0.8 * detail;
		float hs = max(big, small);
		float id = big >= small ? c1.y : c2.y;
		float fine = 1.0;
		if (detail > 0.5) {  // branching texture, brighter at the head's crown
			fine = 0.55 + 0.45 * smoothstep(0.3, 0.7, vnoise(q * 5.5) * 0.6 + vnoise(q * 11.0 + 2.0) * 0.4);
		}
		float spill = smoothstep(0.35, 0.75, fbm3(q * 0.16 + 3.0)) * 0.2;  // one lagoon colour between them
		float habitat = clamp(reefm * 0.8 + (1.0 - smoothstep(0.7, 5.0, depth)) * 0.4 + 0.5, 0.0, 1.0) * smoothstep(0.03, 0.3, depth);
		float zk = mix(0.12, 1.0, zone) * habitat;
		float colony = (hs * fine + spill * (1.0 - hs)) * zk;
		// Mostly sea green and lagoon blue; about one head in four is warm, one in eight violet.
		vec3 hc = mix(reef_a, reef_c, step(0.36, id));
		hc = mix(hc, reef_b, step(0.62, id));
		hc = mix(hc, reef_d, step(0.88, id));
		vec3 pal = mix(reef_c, hc, smoothstep(0.05, 0.35, hs));
		float rd = length(p - reef_from) + (fbm3(p * 0.07 + 30.0) - 0.5) * 10.0;
		float lit = 1.0 - smoothstep(reef_r - 12.0, reef_r, rd);
		float crest = exp(-pow((rd - reef_r + 3.0) / 5.5, 2.0));
		float breathe = 0.86 + 0.14 * sin(TIME * 1.1 + vnoise(q * 0.4) * 6.283);
		// From above the light comes up through the water; at a low angle the surface mirrors the sky instead.
		float through = mix(0.5, 1.0, smoothstep(0.06, 0.4, clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0)));
		float g = reef * (lit * breathe + crest * 0.8) * colony * clean * through;
		// The wave's own soft front: a faint lift of the whole water as the light passes.
		float wash = reef * crest * 0.2 * habitat * clean;
		glow = pal * g * 0.32 * reef_gain + mix(reef_c, fresh_col, 0.5) * wash;
		col = mix(col, pal * 0.62, clamp(g * 1.6, 0.0, 1.0));
		a = max(a, clamp(g * 1.1 + wash * 0.5, 0.0, 0.86));
	}

	// --- Fish: a few schools, each a handful of dark backs that flick as they swim.
	if (fish_k > 0.001) {
		float sh = 0.0;
		for (int i = 0; i < 4; i++) {
			vec4 s = schools[i];
			if (s.w < 0.5) { continue; }
			vec2 v = p - s.xy;
			if (dot(v, v) > 30.0) { continue; }
			float c = cos(s.z), sn = sin(s.z);
			v = vec2(c * v.x + sn * v.y, -sn * v.x + c * v.y);  // x along the heading
			for (int k = 0; k < 7; k++) {
				if (float(k) >= s.w) { break; }
				float fk = float(k) + float(i) * 7.0;
				vec2 off = vec2(h21(vec2(fk, 1.7)) - 0.5, h21(vec2(fk, 9.2)) - 0.5) * vec2(5.2, 3.4);
				off += vec2(sin(TIME * 0.5 + fk), cos(TIME * 0.4 + fk * 1.7)) * 0.25;
				vec2 f = v - off;
				float len = 0.24 + 0.12 * h21(vec2(fk, 4.4));
				f.y += sin(TIME * 5.0 + fk * 2.1 - f.x * 4.0) * 0.035 * (1.0 - smoothstep(-len, 0.2, f.x));  // the tail end swings
				float body = length(vec2(f.x / len, f.y / (len * 0.24)));
				sh = max(sh, 1.0 - smoothstep(0.45, 1.0, body));
			}
		}
		sh *= fish_k * clean;
		col = mix(col, vec3(0.04, 0.09, 0.12), sh);
		glow *= 1.0 - sh * 0.85;
		a = max(a, sh * 0.5);
	}

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * rim;
	EMISSION = glow * rim;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = spec;
}
