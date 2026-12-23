shader_type spatial;
// Knee-deep, silty water on a day of rain. It lies over a second, upside-down copy of the set
// (story/visions/tidewell_mangroves.gd) and lets it through where water would mirror: that gives the
// seedlings, the people and the boat their reflections. Drops draw rings; people wading do too.
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
uniform float now = 0.0;
uniform float rain = 1.0;
uniform vec3 silt : source_color = vec3(0.3, 0.36, 0.32);
uniform vec3 silt_far : source_color = vec3(0.4, 0.46, 0.45);
uniform vec3 under : source_color = vec3(0.5);   // the plain colour behind the upside-down copy
uniform vec3 lamp_at = vec3(0.0);
uniform vec3 lamp_col : source_color = vec3(1.0, 0.66, 0.32);
uniform vec4 waders[6];                          // x, z, how much they stir it, phase
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// One drop per cell and moment: the slope of its spreading ring.
vec2 ring(vec2 p, float cell, float rate, float seed) {
	vec2 q = p / cell + seed;
	vec2 id = floor(q);
	float tt = now * rate + vh21(id + seed) * 7.0;
	float n = mod(floor(tt), 61.0);
	float age = fract(tt);
	vec2 c = vec2(vh21(id + n * 1.37), vh21(id.yx + n * 2.11 + 4.0)) * 0.36 + 0.32;
	vec2 d = fract(q) - c;
	float l = length(d) + 0.0001;
	float r = 0.02 + age * 0.29;
	float x = (l - r) / 0.045;
	float on = step(vh21(id + n * 0.73 + 2.0), rain * 0.85);
	return d / l * sin(x * 2.2) * exp(-x * x) * (1.0 - age) * (1.0 - age) * on;
}

vec2 swell(vec2 p) {
	float e = 0.12;
	vec2 q = p * vec2(1.1, 1.9) + vec2(now * 0.12, now * 0.2);
	vec2 q2 = p * vec2(3.1, 4.7) - vec2(now * 0.3, -now * 0.24);
	float h = vn2(q) + 0.3 * vn2(q2);
	return vec2(vn2(q + vec2(e, 0.0)) + 0.3 * vn2(q2 + vec2(e, 0.0)) - h, vn2(q + vec2(0.0, e)) + 0.3 * vn2(q2 + vec2(0.0, e)) - h) / e;
}

void fragment() {
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	vec2 g = swell(p) * 0.035 * (1.0 - smoothstep(30.0, 160.0, dist) * 0.7);
	float near = 1.0 - smoothstep(9.0, 24.0, dist);
	vec2 drops = vec2(0.0);
	if (near > 0.0) {
		drops = ring(p, 0.42, 0.9, 1.7) + ring(p * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)), 0.66, 0.7, 5.3) + ring(p.yx, 0.3, 1.2, 9.1) * 0.8;
		g += drops * 0.5 * near;
	}
	for (int i = 0; i < 6; i++) {
		vec2 d = p - waders[i].xy;
		float l = length(d) + 0.001;
		g += d / l * sin(l * 13.0 - waders[i].w) * exp(-l * 1.1) * smoothstep(0.12, 0.3, l) * waders[i].z * 0.12;
	}
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	float f = 0.26 + 0.74 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 3.0);  // more than real water: it is a mirror first
	vec3 sky = vsky(normalize(r), TIME, 0.0);
	float mud = vfbm(p * vec2(0.35, 0.6));
	vec3 body = mix(silt, silt_far, smoothstep(6.0, 45.0, dist)) * (0.8 + 0.4 * mud);
	vec3 c = mix(body, sky, clamp(f, 0.0, 1.0));
	// Far off the rain only greys the mirror.
	c = mix(c, sky_mid, rain * 0.3 * smoothstep(10.0, 40.0, dist) * (1.0 - smoothstep(120.0, 400.0, dist)));
	// The boat's lamp, drawn out towards us by the ripples.
	vec3 tl = normalize(lamp_at - wp);
	vec2 off = vec2(dot(normalize(vec2(tl.z, -tl.x)), r.xz), r.y - tl.y);
	c += lamp_col * exp(-off.x * off.x * 2600.0 - off.y * off.y * 60.0) * 0.9 * (0.4 + 0.6 * smoothstep(0.35, 0.6, vn2(p * vec2(1.2, 5.0) + now * 0.5)));
	// How clear the mirror is: broken by ripples and by rain.
	float k = f * mix(0.95, 0.75, rain) * clamp(1.0 - length(g) * 3.0, 0.25, 1.0) * (1.0 - 0.35 * smoothstep(12.0, 45.0, dist)) * (1.0 - smoothstep(60.0, 300.0, dist));
	ALBEDO = max((c - under * k) / (1.0 - k), vec3(0.0));
	ALPHA = 1.0 - k;
}
