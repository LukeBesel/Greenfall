shader_type canvas_item;
render_mode unshaded;
// [opening-sky] The opening film's fall into Verdance's sky (story/intro.gd _film_cloud). The
// burning pod drops through a deck of warm, dusty cloud: soft banks at different depths stream
// past the lens (each grows as it comes near, smears as it rushes by and thins away as it
// passes), lit from the low sun's side, and the deck parts to show the ruined town below. The
// far banks are dense and melt into the haze; the near ones are torn, out of focus, with gaps
// that show the deeper banks (depth). The low sun is a soft glow in the dust: the banks between
// it and the lens get bright thin edges, their bellies stay dusty brown, and faint shafts fall
// through the gaps. Only the film's own overlay draws it: nothing in the world changes, and it
// is gone when the film ends or is skipped.

uniform float amount = 0.0;            // 1 = inside the cloud (nothing else shows) .. 0 = gone
uniform float travel = 0.0;            // how far the fall has gone through it (1 = four banks passed)
uniform vec2 focus = vec2(0.5, 0.9);   // where the fall heads on screen: the banks stream out of it
uniform vec2 sun_uv = vec2(0.85, 0.1); // the low sun's place on screen (it may be off the frame)
uniform float sun_k = 1.0;
uniform vec2 fire_uv = vec2(0.5, 0.5); // the burning pod on screen
uniform float fire_k = 0.0;            // how much it lights the cloud round it
uniform float aspect = 1.7778;
uniform float deck = 0.0;              // 1 = seen from above: the deck rises up the frame with amount
uniform vec3 lit : source_color = vec3(1.0, 0.85, 0.62);    // sunlit tops: pale gold
uniform vec3 shade : source_color = vec3(0.58, 0.43, 0.31);  // bellies: dusty umber
uniform vec3 glow : source_color = vec3(1.0, 0.9, 0.7);     // the sun through the dust
uniform vec3 fire : source_color = vec3(1.0, 0.55, 0.24);   // the burning pod
uniform vec3 deep : source_color = vec3(0.66, 0.47, 0.33);  // the haze away from the sun
uniform vec3 veil : source_color = vec3(0.9, 0.72, 0.52);   // the haze toward the sun

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Billows: up to five octaves, each turned, so no grid shows.
float fbm(vec2 p, int oct) {
	float s = 0.0;
	float a = 0.5;
	float n = 0.0;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		if (i >= oct) {
			break;
		}
		s += a * vn(p);
		n += a;
		p = r * p * 2.03 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return s / n;
}

void fragment() {
	vec2 ar = vec2(aspect, 1.0);
	vec2 p = (UV - focus) * ar;
	vec2 to_sun = (sun_uv - UV) * ar;
	float sun_d = length(to_sun);
	vec2 sdir = to_sun / max(sun_d, 0.001);
	float g_core = exp(-sun_d * sun_d / 0.035) * sun_k;  // the sun itself, diffused
	float g_wide = exp(-sun_d * sun_d / 0.9) * sun_k;    // the bright side of the sky
	vec2 fp = (fire_uv - UV) * ar;
	float fd = dot(fp, fp);
	float fg = fire_k * (exp(-fd / 0.02) * 0.7 + exp(-fd / 0.25) * 0.3);  // the burning pod's glow
	// The haze between the banks: amber-brown away from the sun, pale gold toward it, with faint
	// shafts fanning out from the sun (they drift slowly; the gaps let them through).
	float ang = atan(to_sun.y, to_sun.x);
	float rays = vn(vec2(ang * 7.0, travel * 0.8)) * 0.6 + vn(vec2(ang * 17.0 + 5.0, travel * 1.3)) * 0.4;
	rays = (rays - 0.45) * smoothstep(0.15, 0.5, sun_d) * g_wide;  // none at the sun itself
	vec3 bg = mix(deep, veil, clamp(g_wide * 1.15 + 0.12, 0.0, 1.0));
	bg = mix(bg, glow, clamp(g_core * 0.95 + rays * 0.4, 0.0, 1.0));
	bg = mix(bg, fire, clamp(fg, 0.0, 0.8));
	float edge = 1.3 - 1.45 * amount;  // off-world: the deck rises up the frame as the pod sinks in
	vec3 col = bg;
	float clear = 1.0;  // how much of the picture still shows through
	// Back to front: the banks sit a quarter of the way apart and cycle as the fall goes on.
	float s0 = fract(-travel);
	int i0 = int(ceil(4.0 * (1.0 - s0) - 0.0001)) - 1;
	for (int j = 0; j < 4; j++) {
		int i = (i0 - j + 8) % 4;
		float fi = float(i);
		float x = fi * 0.25 - travel;
		float d = fract(x);   // 0 = at the lens, 1 = far off
		float cyc = floor(x); // a fresh bank each time one has gone by
		float z = mix(0.3, 3.2, d);  // how far off it is: near banks are big on screen, far ones fine
		float w = smoothstep(0.0, 0.22, d) * (1.0 - smoothstep(0.62, 1.0, d));
		vec2 off = vec2(fi * 3.7 + cyc * 5.31, fi * 1.9 - cyc * 2.77);
		vec2 q0 = p * z * 1.1;
		vec2 q = q0 + off;
		vec2 wq = q * 0.45;
		q += 0.8 * vec2(vn(wq + 11.0), vn(wq + 23.0)) - 0.4;  // a slow warp: billows, not blobs
		bool near = d < 0.42;
		int oct = near ? 4 : 5;  // a bank at the lens is out of focus
		float n = fbm(q, oct);
		if (near) {  // ... and smears out of the focus as it rushes by (zoom blur)
			float sm = (1.0 - smoothstep(0.1, 0.42, d)) * 0.5;
			n = mix(n, fbm(q + q0 * 0.1, oct), sm);
		}
		// Far banks are dense; near ones are torn, with gaps to the deeper banks.
		float th = mix(mix(0.62, 0.35, amount), mix(0.95, 0.24, amount), smoothstep(0.15, 0.7, d));
		float soft = mix(0.24, 0.07, smoothstep(0.1, 0.6, d)) + 0.12 * g_core;  // the sun's glare blurs the banks in front of it
		float c = smoothstep(th - soft * 0.35, th + soft, n);
		c *= mix(1.0, smoothstep(edge - 0.25, edge + 0.15, UV.y + 0.35 * (n - 0.5)), deck);
		// Lit on the side toward the sun: thinner there than a step further toward it = an edge.
		float n2 = fbm(q + sdir * 0.18, 4);
		float l = clamp(0.5 + (n - n2) * 6.0, 0.0, 1.0);
		float thick = smoothstep(th + 0.05, th + 0.4, n);
		vec3 lc = mix(shade, lit, l);
		lc *= 1.0 - 0.2 * thick * (1.0 - g_wide * 0.5) * (1.0 - g_core);  // thick bellies are darker
		// Toward the sun the thin edges light up; the sun's glow sits in the cloud round it.
		float rim = (1.0 - thick) * (0.35 + 0.65 * l);
		// (in front of the sun itself the bank glows through evenly: no dark core with a bright ring)
		lc = mix(lc, glow, clamp(g_core * (0.75 + 0.25 * rim) + g_wide * 0.3 * rim, 0.0, 1.0));
		lc = mix(lc, fire, clamp(fg * (0.35 + 0.65 * l), 0.0, 0.8));
		lc = mix(lc, bg, d * 0.6);  // far banks sit behind more dust
		float a = c * w * 0.96;
		col = mix(col, lc, a);
		clear *= 1.0 - a;
	}
	float full = smoothstep(0.84, 1.0, amount);  // nothing of the picture at all
	// A thin veil of dust over the gaps, thinning with the deck (bg: col holds it where banks are thin).
	// Toward the sun the dust stays lit a while after the banks have gone (a warm glow from its side).
	float va = max(0.3 * smoothstep(0.0, 0.7, amount) + 0.3 * g_wide * smoothstep(0.0, 0.2, amount), full);
	vec3 pre = col - bg * clear * (1.0 - va);
	float a = (1.0 - clear) + va * clear;
	vec3 rgb = pre / max(a, 0.0001);
	COLOR = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), a * smoothstep(0.0, 0.06, amount));
}
