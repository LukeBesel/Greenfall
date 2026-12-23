shader_type canvas_item;
// [look-back] One planet, two pictures of it (as it was found, as it is now), from the same place and
// turned the same way. The change runs over the planet itself from pole to pole behind a soft, ragged
// edge: every pixel asks which point of the ground it looks at. Stars behind.

uniform sampler2D was : filter_linear;
uniform sampler2D now : filter_linear;
uniform sampler2D stars : repeat_enable, filter_linear;
uniform vec4 box = vec4(0.0, 0.0, 1.0, 1.0);  // the pictures' square in this rect's UV: origin, size
uniform float aspect = 1.777;
uniform float dist = 6.0;
uniform float half_tan = 0.3;  // tan of half the camera's angle
uniform mat3 to_body = mat3(1.0);  // view directions -> the turning ground
uniform vec3 sun_dir = vec3(-0.7, 0.3, 0.6);
uniform float k = 0.0;  // 0 as found .. 1 as it is
uniform bool plain = false;  // reduced motion: the whole planet at once

uniform float was_sat = 1.0;
uniform vec3 was_tint = vec3(1.0);
uniform float was_gain = 1.0;
uniform vec4 was_haze = vec4(0.0);
uniform float now_sat = 1.0;
uniform vec3 now_tint = vec3(1.0);
uniform float now_gain = 1.0;
uniform vec4 now_haze = vec4(0.0);
// What grew and thawed, where a planet's own globe hardly shows it: colour and amount, share of the
// ground it takes, and its patches per radius.
uniform vec4 life = vec4(0.0);
uniform float life_share = 0.5;
uniform vec4 water = vec4(0.0);
uniform float water_share = 0.3;
uniform float patch_scale = 2.2;
uniform vec4 lights = vec4(0.0);  // a glow round the pole now (Rime)

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 3.1) * 0.26 + noise(p * 4.3 + 7.7) * 0.14 + noise(p * 9.1 + 1.9) * 0.07 + noise(p * 19.0) * 0.03;
}

// Life and open water laid into the ground's own light and shade; clouds and glints stay on top.
// Life is thick in its middle and breaks up into specks at its edge; water is deep in its middle, pale
// at the shore, and the sun lies on it.
vec3 grow(vec3 c, vec3 g, vec3 n, vec3 d, float day, float disc) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float bare = disc * (1.0 - smoothstep(0.55, 0.85, l / max(day, 0.2)));
	float relief = clamp(l / max(day * 0.4, 0.04), 0.35, 1.6);
	float fine = noise(g * 31.0) * 0.6 + noise(g * 67.0) * 0.4;
	float lush = noise(g * 23.0) * 0.4 + noise(g * 7.0) * 0.6;
	float f = life_share - fbm(g * patch_scale + 11.0);
	float thick = smoothstep(-0.07, 0.1, f);
	float m = thick * smoothstep(0.02, 0.4, thick + (fine - 0.5) * 0.7) * life.a;
	vec3 leaf = mix(life.rgb * vec3(1.25, 1.1, 0.9), life.rgb * vec3(0.55, 0.78, 0.6), lush * thick);
	c = mix(c, leaf * relief * day, m * bare);
	float w = water_share - fbm(g * patch_scale * 1.3 + 40.0) + (fine - 0.5) * 0.02;
	float wm = smoothstep(-0.008, 0.008, w) * water.a;
	vec3 sea = mix(water.rgb * 1.1 + 0.015, water.rgb * 0.62, smoothstep(0.0, 0.08, w)) * day;
	sea += vec3(1.0, 0.96, 0.88) * pow(max(dot(n, normalize(sun_dir - d)), 0.0), 120.0) * 0.5;
	return mix(c, sea, wm * bare);
}

vec3 grade(vec3 c, float sat, vec3 tint, float gain, vec4 haze, float day, float disc, float limb) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, sat) * tint * gain;
	c = mix(c, 1.0 - 0.3 * exp(-(c - 0.7) / 0.3), step(0.7, c));  // bright ice keeps its shape
	return mix(c, haze.rgb * day, haze.a * disc * (0.55 + 0.45 * limb));
}

void fragment() {
	// The game's own star picture, round a fixed far camera.
	vec2 sv = (UV - 0.5) * vec2(aspect, 1.0);
	vec3 sd = normalize(vec3(sv * 1.1, -1.0));
	vec3 sky = pow(textureLod(stars, vec2(atan(sd.x, -sd.z) / TAU + 0.31, 0.5 + asin(sd.y) / PI), 0.0).rgb, vec3(0.4545)) * 0.8;  // the picture is linear

	vec2 q = (UV - box.xy) / box.zw;
	vec3 col = sky;
	if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) {
		vec3 d = normalize(vec3((q.x * 2.0 - 1.0) * half_tan, (1.0 - q.y * 2.0) * half_tan, -1.0));
		vec3 x = vec3(0.0, 0.0, dist) - d * d.z * dist;  // the ray's nearest point to the centre
		float r = length(x);
		float px = fwidth(r);
		float disc = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
		if (r < 1.0) {
			x -= d * sqrt(1.0 - r * r);
		}
		vec3 n = normalize(x);
		vec3 g = to_body * n;
		float day = smoothstep(-0.12, 0.45, dot(n, sun_dir));
		float limb = 1.0 - clamp(-dot(n, d), 0.0, 1.0);
		float rag = noise(g * 3.1 + 4.0) * 0.5 + noise(g * 8.0) * 0.3 + noise(g * 21.0) * 0.2;
		float edge = mix(1.36, -1.36, k);  // from the north pole down
		float m = plain ? k : smoothstep(edge - 0.1, edge + 0.1, g.y + (rag - 0.5) * 0.55);
		vec3 a = m < 1.0 ? grade(textureLod(was, q, 0.0).rgb, was_sat, was_tint, was_gain, was_haze, day, disc, limb) : vec3(0.0);
		vec3 b = m > 0.0 ? grade(textureLod(now, q, 0.0).rgb, now_sat, now_tint, now_gain, now_haze, day, disc, limb) : vec3(0.0);
		b = (life.a + water.a) * m > 0.0 ? grow(b, g, n, d, day, disc) : b;
		// A ring reaches past the picture: it thins out before the edge.
		float out_ = smoothstep(0.0, 0.16, q.x) * smoothstep(1.0, 0.84, q.x);
		col = sky * (1.0 - disc) + mix(a, b, m) * mix(out_, 1.0, disc);
		if (lights.a > 0.0) {
			float lat = abs(g.y) + (noise(g * 5.0 + vec3(0.0, TIME * 0.05, 0.0)) - 0.5) * 0.09;
			float band = exp(-pow((lat - 0.86) / 0.035, 2.0)) * (0.35 + 0.65 * noise(g * 16.0 + TIME * 0.04));
			col += lights.rgb * lights.a * band * m * disc * (1.15 - day);
		}
	}
	COLOR = vec4(col, 1.0);
}
