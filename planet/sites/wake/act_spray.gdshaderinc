// The spout's own past, for everything that flies from it (act_spray.gd bakes it): one column per
// moment. Row 0: where the water left and how much; row 1: how fast and how rusty; row 2: where it
// lands and after how long. So a turn or a surge runs down the arc instead of moving all of it.
uniform sampler2D past : filter_nearest, repeat_disable;
uniform float t = 0.0;
uniform float span = 9.0;
uniform vec3 sky_zen = vec3(0.24, 0.42, 0.7);
uniform vec3 sky_hor = vec3(0.6, 0.7, 0.8);
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.5);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform float sun_vis = 1.0;
const float G = 9.8;

vec4 was(float te, int row) {
	float n = float(textureSize(past, 0).x - 1);
	float x = clamp(te / span, 0.0, 1.0) * n;
	int i = int(x);
	return mix(texelFetch(past, ivec2(i, row), 0), texelFetch(past, ivec2(min(i + 1, int(n)), row), 0), fract(x));
}

vec3 flown(vec3 p, vec3 v, float s) { return p + v * s - vec3(0.0, 0.5 * G * s * s, 0.0); }

float h11(float p) { p = fract(p * 0.1031); p *= p + 33.33; return fract(p * (p + p)); }
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
