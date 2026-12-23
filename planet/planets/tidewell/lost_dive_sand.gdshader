shader_type spatial;
// [tw-lost] The pale sand the Marigold lies on: long ripples, shell grit, darker weed litter.
render_mode cull_back, diffuse_burley;

#include "res://planet/planets/tidewell/lost_dive_water.gdshaderinc"
#include "res://planet/planets/tidewell/lost_dive_lit.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ripple(vec2 p) {
	vec2 w = p + (vec2(fbm(p * 0.45), fbm(p * 0.45 + 9.3)) - 0.5) * 2.6;
	float a = sin(w.x * 3.6 + w.y * 7.4);
	float b = sin(w.x * 6.1 - w.y * 9.2 + 1.7);
	return (a * 0.7 + b * 0.22) * (0.35 + 0.65 * smoothstep(0.3, 0.65, vnoise(p * 0.21)));
}

void fragment() {
	vec2 p = wpos.xz;
	float dist = length(VERTEX);
	float e = 0.05;
	float h = ripple(p);
	vec2 slope = vec2(ripple(p + vec2(e, 0.0)) - h, ripple(p + vec2(0.0, e)) - h) / e * 0.034 * exp(-dist * 0.03);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(-slope.x, 0.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float broad = fbm(p * 0.16 + 3.0);
	vec3 col = mix(vec3(0.46, 0.4, 0.285), vec3(0.66, 0.59, 0.44), smoothstep(0.25, 0.75, broad));
	col *= mix(0.86, 1.06, h * 0.5 + 0.5);
	col *= mix(0.93, 1.05, h21(floor(p * 34.0)));
	float litter = smoothstep(0.62, 0.8, fbm(p * 0.5 + 21.0) + fbm(p * 3.0) * 0.18);
	col = mix(col, vec3(0.24, 0.25, 0.15), litter * 0.5);
	vec2 cell = floor(p * 3.2);
	vec2 at = fract(p * 3.2) - 0.5 - (vec2(h21(cell), h21(cell + 5.0)) - 0.5) * 0.7;
	float grit = (1.0 - smoothstep(0.05, 0.1, length(at))) * step(0.84, h21(cell + 2.0));
	col = mix(col, vec3(0.93, 0.9, 0.82), grit * 0.8);
	col *= mix(0.45, 1.0, COLOR.g);  // the hull's own shade where it meets the sand
	gloss = 0.0;
	wrap = 0.0;
	web = light_web(wpos);
	ALBEDO = under_hook(through_water(col, dist));
	ROUGHNESS = 1.0;
	FOG = water_fog(dist, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
}
