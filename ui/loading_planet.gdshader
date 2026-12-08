shader_type canvas_item;
// The loading screen's picture (ui/loading_screen.gd): Verdance from orbit at golden hour.
// A huge planet limb across the lower part of the screen, a low sun just behind its left edge,
// a thin dusty atmosphere, faint stars. `progress` greens the lit land from the left (olive, a
// soft ragged front) and a small cyan light (Lumi) rides the front. Kept small: a handful of
// value-noise octaves, no loops over lights.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float t = 0.0;
uniform vec2 res = vec2(1280.0, 720.0);

const vec3 SKY_TOP = vec3(0.014, 0.022, 0.046);
const vec3 SKY_LOW = vec3(0.090, 0.066, 0.058);
const vec3 LAND_A = vec3(0.36, 0.25, 0.16);
const vec3 LAND_B = vec3(0.52, 0.38, 0.24);
const vec3 LAND_DARK = vec3(0.20, 0.15, 0.12);
const vec3 SEA = vec3(0.12, 0.17, 0.18);
const vec3 GREEN_A = vec3(0.22, 0.30, 0.12);
const vec3 GREEN_B = vec3(0.33, 0.41, 0.17);
const vec3 HAZE = vec3(1.00, 0.66, 0.34);
const vec3 SUN = vec3(1.00, 0.84, 0.60);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void fragment() {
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

	// Sky.
	vec3 col = mix(SKY_TOP, SKY_LOW, smoothstep(0.0, 1.0, UV.y));
	// Faint stars (a sparse grid; none near the sun's glow).
	vec2 cell = floor(px / 5.0);
	float h = hash(cell);
	vec2 sp_off = vec2(hash(cell + 1.7), hash(cell + 8.3)) * 3.0 + 1.0;
	float sdot = exp(-dot(px - cell * 5.0 - sp_off, px - cell * 5.0 - sp_off) * 1.6);
	float star = step(0.991, h) * (0.3 + 0.7 * hash(cell + 3.1)) * sdot;
	star *= 0.55 + 0.45 * sin(t * (0.6 + h * 1.5) + h * 40.0);
	float sun_d = length((px - sun_px) / s);
	col += vec3(0.85, 0.85, 0.9) * star * 0.32 * smoothstep(0.25, 0.9, sun_d);
	// The sun's glow behind the limb and the warm haze it lights along the horizon.
	col += SUN * 0.75 * exp(-sun_d * 9.0);
	col += HAZE * 0.22 * exp(-sun_d * 2.0);
	// A low band of warm haze over the whole horizon (golden hour), strongest toward the sun.
	float horizon = exp(-abs(UV.y - 0.78) * 5.5);
	col += HAZE * 0.07 * horizon * (0.4 + 0.6 * smoothstep(1.0, 0.0, UV.x));

	float edge = R * (r - 1.0);  // pixels outside (+) / inside (-) the limb
	if (r < 1.0) {
		// Surface normal of the sphere seen face on (y down on screen).
		vec3 n = vec3(d.x, d.y, sqrt(max(0.0, 1.0 - r * r)));
		// Surface coordinate: a slow drift so the land moves under the camera.
		vec2 sp = vec2(atan(n.x, n.z) * 3.2 + t * 0.006, asin(clamp(n.y, -1.0, 1.0)) * 3.2);
		float m = fbm(sp * 2.4);
		float m2 = fbm(sp * 7.0 + 4.0);
		float sea = smoothstep(0.40, 0.37, m);
		vec3 land = mix(LAND_A, LAND_B, smoothstep(0.35, 0.75, m2));
		land = mix(land, LAND_DARK, smoothstep(0.55, 0.8, fbm(sp * 4.0 + 11.0)) * 0.6);
		// Green: spreads from the left with a ragged front; `front` runs across the visible limb.
		float across = clamp((px.x / res.x - 0.02) / 0.96, 0.0, 1.0);
		float front = progress * 1.08 - 0.04;
		float rag = (fbm(sp * 5.0 + 30.0) - 0.5) * 0.10;
		float g = smoothstep(front + 0.015, front - 0.03, across + rag);
		g *= smoothstep(0.38, 0.62, m2 * 0.6 + m * 0.6);  // patches, not paint
		land = mix(land, mix(GREEN_A, GREEN_B, m2), g * 0.95);
		vec3 surf = mix(land, SEA, sea);
		// Thin streaky cloud, lit warm by the low sun.
		float cl = smoothstep(0.58, 0.80, fbm(sp * vec2(1.6, 11.0) + vec2(t * 0.01, 50.0)));
		surf = mix(surf, vec3(0.80, 0.70, 0.58), cl * 0.32);
		// Light: a low sun from behind-left, a soft terminator, a little planet-shine fill.
		float diff = dot(n, L);
		float lit = smoothstep(-0.18, 0.35, diff);
		// Light falls off away from the sun along the limb (the far side sits in early dusk).
		float far = smoothstep(0.1, 1.0, (px.x - sun_px.x) / res.x);
		vec3 c = surf * (0.10 + 1.15 * lit * (1.0 - 0.55 * far));
		// Sea glints toward the sun.
		c += SUN * sea * pow(max(0.0, diff), 6.0) * 0.25;
		// Atmosphere seen through the edge: a warm haze that thickens toward the limb.
		float rim = pow(1.0 - n.z, 3.0);
		float sun_side = smoothstep(0.85, -0.2, (px.x - sun_px.x) / res.x);
		c = mix(c, HAZE * (0.35 + 0.65 * sun_side), clamp(rim * (0.55 + 0.45 * lit), 0.0, 0.85));
		col = mix(col, c, smoothstep(0.0, -1.5, edge));
	}
	// The thin atmosphere above the limb: bright on the sun's side, fading round the curve.
	float sun_side2 = smoothstep(0.95, -0.15, (px.x - sun_px.x) / res.x);
	float atmo = exp(-max(edge, 0.0) / (0.018 * s)) * smoothstep(-8.0, 0.0, edge);
	col += HAZE * atmo * (0.10 + 0.75 * sun_side2);
	col += SUN * exp(-max(edge, 0.0) / (0.004 * s)) * smoothstep(-3.0, 0.0, edge) * 0.6 * sun_side2 * sun_side2;

	// Lumi: a small cyan light just above the limb at the green front.
	float fx = clamp(progress * 1.08 - 0.04, 0.0, 1.0) * 0.96 + 0.02;
	float lx = fx * res.x;
	float dx = (lx - ctr.x) / R;
	float ly = ctr.y - R * sqrt(max(0.0, 1.0 - dx * dx)) - 0.012 * s;
	float ld = length(px - vec2(lx, ly + sin(t * 1.4) * 0.002 * s)) / s;
	float on = smoothstep(0.005, 0.04, progress) * (1.0 - smoothstep(0.985, 1.0, progress));
	col += LUMI * (exp(-ld * 300.0) * 1.0 + exp(-ld * 70.0) * 0.16) * on;

	// Vignette, and a gentle lift so blacks are not crushed.
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.9;
	col = col / (1.0 + col * 0.15);
	COLOR = vec4(col, 1.0);
}
