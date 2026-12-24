// Shared by tracks_snow and tracks_powder (tracks_props.gd): how the wind has carved the snow. p in metres.
#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

const vec2 WIND = vec2(0.94, 0.34);

vec2 downwind(vec2 p) {
	return vec2(dot(p, WIND), dot(p, vec2(-WIND.y, WIND.x)));
}

// Hard ridges lying along the wind, 0..1.
float carved(vec2 p) {
	vec2 w = downwind(p);
	w.y += (vnoise(w * vec2(0.22, 0.5)) - 0.5) * 1.5;
	float a = vnoise(w * vec2(0.3, 1.15));
	float b = vnoise(w * vec2(0.85, 3.9) + 11.0);
	a = 1.0 - abs(a * 2.0 - 1.0);
	return a * a * 0.72 + b * 0.28;
}

// Loose snow blown together: broad and soft, 0..1.
float duned(vec2 p) {
	vec2 w = downwind(p);
	w.x += (vnoise(w * 0.33 + 3.0) - 0.5) * 2.4;
	float a = vnoise(w * vec2(0.62, 0.24));
	float b = vnoise(w * vec2(1.7, 0.6) + 5.0);
	return smoothstep(0.1, 0.9, a) * 0.76 + b * 0.24;
}

// A few grains that catch the light, never the same from two sides. px: metres to a pixel.
float sparkle(vec2 p, vec3 v, float px) {
	vec2 c = p * 22.0;
	float id = h21(floor(c) + 0.5);
	float turn = fract(id * 57.0 + dot(v, vec3(3.1, 1.7, 2.3)) * 1.6);
	float dot_at = 1.0 - smoothstep(0.1, 0.4, length(fract(c) - 0.5));
	return step(0.972, id) * smoothstep(0.78, 1.0, turn) * dot_at * (1.0 - smoothstep(0.02, 0.05, px));
}
