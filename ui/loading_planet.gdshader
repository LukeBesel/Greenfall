shader_type canvas_item;
// The loading screen's picture (ui/loading_screen.gd): the destination planet from orbit at golden
// hour (Verdance by default; the planet's colours are the uniforms below, set per planet).
// A huge planet limb across the lower part of the screen, a low sun just behind its left edge,
// a thin dusty atmosphere, faint stars. `progress` greens the lit land from the left (moss, a
// soft ragged front) and a small cyan light (Lumi) rides the front with a soft glow and a short
// fading trail. Seas have depth (teal shallows at the coast, deep blue offshore) and a warm sheen
// where they face the low sun. A faint green airglow band sits high over the dusk side.
// Rocket transfers use four octaves of dust in the sky, a sunrise on the limb and a fitted
// 3D shuttle on a separate canvas. Ordinary loads keep the green front and Lumi's light.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool in_flight = false;
uniform float t = 0.0;
uniform vec2 res = vec2(1280.0, 720.0);

const vec3 SKY_TOP = vec3(0.011, 0.019, 0.044);
const vec3 SKY_MID = vec3(0.034, 0.030, 0.040);
const vec3 GREEN_A = vec3(0.085, 0.2, 0.075);  // [first-hour] woods (it was two flat olive-limes)
const vec3 GREEN_B = vec3(0.25, 0.37, 0.13);  // meadow
const vec3 AIRGLOW = vec3(0.30, 0.62, 0.42);

// The planet's own colours (ui/loading_screen.gd sets them per destination: Verdance, Ochre,
// Tidewell, Rime, Anvil; defaults are Verdance). The green that spreads with `progress` and
// Lumi's light are the same on every planet.
uniform vec3 land_a = vec3(0.36, 0.25, 0.16);       // land, darker tone
uniform vec3 land_b = vec3(0.52, 0.38, 0.24);       // land, lighter tone
uniform vec3 land_dark = vec3(0.20, 0.15, 0.12);    // ridges / old cities
uniform vec3 sea_shallow = vec3(0.17, 0.30, 0.29);  // the coast
uniform vec3 sea_deep = vec3(0.035, 0.085, 0.13);   // offshore
uniform float sea_level = 0.40;                     // 0 no sea .. 0.62 nearly all ocean
uniform vec3 cloud = vec3(0.80, 0.70, 0.58);
uniform float cloud_amt = 0.26;
uniform vec3 haze = vec3(1.00, 0.66, 0.34);         // the atmosphere, lit by the low sun
uniform vec3 sun_col = vec3(1.00, 0.84, 0.60);
uniform vec3 sky_low = vec3(0.096, 0.068, 0.056);   // the sky's glow near the horizon
uniform float green_sea = 0.0;                      // the green over the shallows too (seagrass)
const vec3 LUMI = vec3(0.45, 0.92, 1.00);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm4(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

float fbm3(vec2 p) {
	float v = 0.5 * vnoise(p);
	p = p * 2.03 + vec2(17.1, 9.3);
	v += 0.25 * vnoise(p);
	p = p * 2.03 + vec2(17.1, 9.3);
	v += 0.125 * vnoise(p);
	return v / 0.875;
}

void fragment() {
	// The rect's colour times the node's modulate: its alpha is the loading screen's fade. Writing
	// COLOR below replaces it, so the fade must be carried over by hand (it was lost: the picture
	// cut in and out at full strength while only the words faded).
	float fade = COLOR.a;
	vec2 px = UV * res;
	float s = res.y;  // scale everything by the screen height
	// The planet: centre far below, a little right of middle, so the limb rises gently to the left.
	float R = 2.6 * s;
	vec2 ctr = vec2(res.x * 0.60, res.y * 0.74 + R);
	vec2 d = (px - ctr) / R;
	float r = length(d);
	// Sun just behind the left limb, a touch above the horizon line.
	vec2 sun_px = vec2(res.x * 0.12, res.y * 0.855);
	vec3 L = normalize(vec3(-0.80, -0.30, -0.35));  // light from the left, from behind the planet
	float sx = (px.x - sun_px.x) / res.x;  // 0 at the sun, ~0.9 at the right edge

	// Sky: deep navy overhead, warming toward the horizon and the sun.
	vec3 col = mix(SKY_TOP, SKY_MID, smoothstep(0.0, 0.55, UV.y));
	col = mix(col, sky_low, smoothstep(0.40, 1.0, UV.y) * (0.55 + 0.45 * smoothstep(0.9, 0.0, sx)));
	// Faint stars (a sparse grid; none near the sun's glow).
	vec2 cell = floor(px / 5.0);
	float h = hash(cell);
	vec2 sp_off = vec2(hash(cell + 1.7), hash(cell + 8.3)) * 3.0 + 1.0;
	float sdot = exp(-dot(px - cell * 5.0 - sp_off, px - cell * 5.0 - sp_off) * 1.6);
	float star = step(0.991, h) * (0.3 + 0.7 * hash(cell + 3.1)) * sdot;
	star *= 0.55 + 0.45 * sin(t * (0.6 + h * 1.5) + h * 40.0);
	float sun_d = length((px - sun_px) / s);
	col += vec3(0.85, 0.85, 0.9) * star * 0.32 * smoothstep(0.25, 0.9, sun_d);
	if (in_flight) {
		// Cool starlight behind the ship, angled through the warm limb.
		vec2 sky = (px - 0.5 * res) / s;
		float dust = fbm4(sky * vec2(4.0, 6.0) + 13.0);
		float band = abs(sky.y + sky.x * 0.37 + 0.11 + (dust - 0.5) * 0.38);
		float veil = exp(-band * 6.0);
		col += vec3(0.045, 0.075, 0.15) * (1.0 - UV.y);
		col += vec3(0.17, 0.27, 0.43) * dust * dust * veil;
		col += vec3(0.7, 0.84, 1.0) * star * (0.58 + veil) * (1.0 - UV.y);
	}
	// The sun's glow behind the limb and the warm haze it lights along the horizon.
	col += sun_col * 0.75 * exp(-sun_d * 9.0);
	col += haze * 0.20 * exp(-sun_d * 2.2);
	// A low band of warm haze over the whole horizon (golden hour), strongest toward the sun.
	float horizon = exp(-abs(UV.y - 0.78) * 5.5);
	col += haze * 0.06 * horizon * (0.4 + 0.6 * smoothstep(1.0, 0.0, UV.x));

	float edge = R * (r - 1.0);  // pixels outside (+) / inside (-) the limb
	// Airglow: a thin, faint green band high above the limb, only where the sky is dark (dusk side).
	float ag_h = edge / s;
	float ag = exp(-pow((ag_h - 0.032) / 0.012, 2.0)) * smoothstep(0.15, 0.75, sx);
	ag *= 0.75 + 0.25 * vnoise(vec2(px.x / s * 9.0 + t * 0.02, 3.0));
	col += AIRGLOW * ag * 0.09;

	if (r < 1.0) {
		// Surface normal of the sphere seen face on (y down on screen).
		vec3 n = vec3(d.x, d.y, sqrt(max(0.0, 1.0 - r * r)));
		// Surface coordinate: longitude / latitude about the axis toward the camera, so the limb we
		// see lies on the chart's equator (no pole in view: no fan of streaks), and features
		// foreshorten toward the limb as they should. A slow drift moves the land under the camera.
		vec2 sp = vec2(atan(n.x, -n.y) + t * 0.0022, asin(n.z)) * 9.0;
		// [first-hour] The coasts and patches were smooth blobs this close up (four octaves, hugely
		// magnified at the bottom of the screen). The chart is bent by a slow noise and a fine layer
		// frays every edge: bays, spits, ragged woods.
		vec2 wp = sp + (vec2(vnoise(sp * 1.1 + 3.0), vnoise(sp * 1.1 + 41.0)) - 0.5) * 0.55;
		float fine = fbm3(wp * 21.0 + 9.0);
		float m = fbm4(wp * 2.4) + (fine - 0.5) * 0.045;
		float m2 = fbm3(wp * 7.0 + 4.0) * 0.82 + fine * 0.18;
		float sea = smoothstep(sea_level, sea_level - 0.025, m) * step(0.01, sea_level);
		vec3 land = mix(land_a, land_b, smoothstep(0.35, 0.75, m2));
		land = mix(land, land_dark, smoothstep(0.55, 0.8, vnoise(sp * 4.0 + 11.0) * 0.55 + m2 * 0.45) * 0.6);
		// Green: spreads from the left with a ragged front; `front` runs across the visible limb.
		// As the load ends the patches join up (most of the lit land is green at 100%).
		float across = clamp((px.x / res.x - 0.02) / 0.96, 0.0, 1.0);
		float front = progress * 1.08 - 0.04;
		float rag = (fbm3(sp * 5.0 + 30.0) - 0.5) * 0.10;
		float g = in_flight ? 0.0 : smoothstep(front + 0.015, front - 0.03, across + rag);
		float g_front = g;
		float lo = 0.38 - 0.07 * progress;
		g *= smoothstep(lo, lo + 0.24, m2 * 0.6 + m * 0.6);  // patches, not paint
		land *= 0.8 + 0.4 * fine;  // relief
		vec3 grn = mix(GREEN_A, GREEN_B, smoothstep(0.3, 0.7, m2 + (fine - 0.5) * 0.5)) * (0.85 + 0.3 * fine);
		land = mix(land, grn, g * 0.95);
		// Seas: a narrow band of light shallows along the coast, then deep water offshore.
		float depth = smoothstep(sea_level - 0.012, sea_level - 0.09, m);
		vec3 water = mix(sea_shallow, sea_deep, depth);
		water = mix(water, sea_deep * 0.7, smoothstep(sea_level - 0.12, sea_level - 0.30, m));
		water = mix(water, mix(GREEN_A, sea_shallow, 0.45), g_front * green_sea * (1.0 - depth) * 0.8);
		vec3 surf = mix(land, water, sea);
		// Thin streaky cloud, lit warm by the low sun.
		float cl = smoothstep(0.60, 0.84, fbm3(sp * vec2(1.3, 4.5) + vec2(t * 0.01, 50.0)));
		surf = mix(surf, cloud, cl * cloud_amt);
		// Light: a low sun from behind-left, a soft terminator, a little planet-shine fill.
		float diff = dot(n, L);
		float lit = smoothstep(-0.30, 0.35, diff);
		// Light falls off away from the sun along the limb (the far side sits in early dusk); green
		// land holds a little more of it so the dusk side still reads as alive.
		float far = smoothstep(0.1, 1.0, sx);
		float keep = 1.0 - (0.48 - 0.12 * g * (1.0 - sea)) * far;
		vec3 c = surf * (0.10 + 1.12 * lit * keep);
		// Sea sheen: water mirrors the warm sky more and more toward the limb (Fresnel), and the
		// sun, just behind the limb, lays a broad golden glitter path on the near seas, with a
		// slow shimmer; strongest toward the sun, fading round the curve.
		vec3 refl = vec3(2.0 * n.z * n.x, 2.0 * n.z * n.y, 2.0 * n.z * n.z - 1.0);  // the view ray, mirrored
		float spec = max(0.0, dot(refl, vec3(-0.30, -0.45, -0.84)));  // toward the sun behind the limb
		float sun_side = smoothstep(0.85, -0.2, sx);
		float shimmer = 0.55 + 0.45 * vnoise(sp * vec2(6.0, 22.0) + vec2(0.0, t * 0.15));
		float cloud_free = 1.0 - cl * 0.8;
		float fres = pow(1.0 - n.z, 5.0);
		vec3 sky_seen = mix(sky_low * 2.0 + vec3(0.02, 0.05, 0.09), mix(vec3(0.2, 0.31, 0.42), haze * 0.75, 0.5), sun_side);  // [first-hour] bluer: the seas read as grey slabs
		c = mix(c, sky_seen, sea * cloud_free * clamp(fres * 1.6, 0.0, 0.6) * (0.35 + 0.65 * lit));
		float path = clamp((pow(spec, 30.0) * 0.55 + pow(spec, 90.0) * 0.6 * shimmer) * shimmer * sun_side, 0.0, 0.75);
		c = mix(c, mix(haze, sun_col, 0.6) * 0.95, sea * cloud_free * path);
		// Atmosphere seen through the edge: a warm haze that thickens toward the limb (a little
		// thinner over water, so the seas keep their colour).
		float rim = pow(1.0 - n.z, 3.0);
		c = mix(c, haze * (0.35 + 0.65 * sun_side), clamp(rim * (0.55 + 0.45 * lit) * (1.0 - 0.45 * sea), 0.0, 0.80));
		col = mix(col, c, smoothstep(0.0, -1.5, edge));
	}
	// The thin atmosphere above the limb: bright on the sun's side, fading round the curve.
	float sun_side2 = smoothstep(0.95, -0.15, sx);
	float atmo = exp(-max(edge, 0.0) / (0.018 * s)) * smoothstep(-8.0, 0.0, edge);
	col += haze * atmo * (0.10 + 0.75 * sun_side2);
	col += sun_col * exp(-max(edge, 0.0) / (0.004 * s)) * smoothstep(-3.0, 0.0, edge) * 0.6 * sun_side2 * sun_side2;

	if (in_flight) {
		// Ground sunrise in the actual limb, even on very wide displays.
		float shoulder = (px.x - sun_px.x) / s;
		float rim_distance = length(vec2(shoulder, edge / s));
		col += haze * exp(-rim_distance * 7.0) * 0.55;
		col += sun_col * exp(-rim_distance * 31.0) * 1.3;
		col += vec3(1.0, 0.95, 0.85) * exp(-rim_distance * 90.0) * 2.2;
		col += haze * exp(-abs(edge) / (s * 0.045)) * sun_side2 * 0.19;
	}
	// Lumi: a small cyan light just above the limb at the green front, a soft breathing glow and a
	// faint short trail along the curve behind it. It stops short of the right edge at the end.
	float fx = clamp(progress * 1.08 - 0.04, 0.0, 0.93) * 0.96 + 0.02;
	float lx = fx * res.x;
	float dx = (lx - ctr.x) / R;
	float sq = sqrt(max(0.0, 1.0 - dx * dx));
	float ly = ctr.y - R * sq - 0.012 * s + sin(t * 1.4) * 0.002 * s;
	vec2 lp = vec2(lx, ly);
	float on = smoothstep(0.005, 0.04, progress);
	float breath = 0.88 + 0.12 * sin(t * 2.1);
	float ld = length(px - lp) / s;
	vec3 lumi = LUMI * (exp(-ld * 300.0) * 1.1 + exp(-ld * 95.0) * 0.22 * breath + exp(-ld * 24.0) * 0.045 * breath);
	// Trail: back along the limb's tangent (down and to the left), fading out over ~5% of the height.
	vec2 tg = normalize(vec2(sq, dx));  // the limb's direction of travel at Lumi
	vec2 q = px - lp;
	float along = -dot(q, tg) / (0.07 * s);
	float across_t = abs(q.x * tg.y - q.y * tg.x) / s;
	float tail = clamp(1.0 - along, 0.0, 1.0);
	float trail = step(0.0, along) * tail * tail * exp(-across_t * across_t / (0.0022 * 0.0022));
	lumi += LUMI * trail * 0.22;
	if (!in_flight) { col += lumi * on; }

	// Vignette, and a gentle lift so blacks are not crushed.
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.9;
	col = col / (1.0 + col * 0.15);
	COLOR = vec4(col, fade);
}
