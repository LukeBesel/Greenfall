shader_type spatial;
// Wet setts in front of the head office (story/visions/anvil_office.gd). The reflection is worked
// out, not looked up: a ray off each stone meets the office front, and the same small picture of
// which windows are lit answers it. So the lights go out in the street as they go out upstairs.
render_mode diffuse_burley, specular_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform sampler2D lit : source_color, filter_nearest, repeat_disable;
uniform vec4 front = vec4(-6.0, 3.6, 1.35, 3.2);   // left end, bay, foot of the ground floor, storey
uniform vec2 size = vec2(7.0, 4.0);                // bays, storeys
uniform vec3 gate_at = vec3(0.0);
uniform vec2 sett = vec2(0.26, 0.16);
uniform vec3 stone : source_color = vec3(0.2, 0.17, 0.16);
uniform vec3 sky_top : source_color = vec3(0.2, 0.25, 0.35);
uniform vec3 sky_low : source_color = vec3(0.8, 0.45, 0.3);
uniform vec3 sun_dir = vec3(-0.4, 0.08, -1.0);
uniform float puddles = 1.0;
uniform float dusk = 1.0;
uniform vec4 rails = vec4(0.0);   // where the tram lines cross x = 0, their slant, the gauge, 1 if there are any
varying vec3 p3;
varying vec3 ray;
varying float flat_on;

void vertex() {
	p3 = VERTEX;
	flat_on = NORMAL.y;
	ray = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

float slot(float x, float a, float b, float w) {
	return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x));
}

vec3 seen(vec3 p, vec3 r) {
	r.y = abs(r.y) + 0.001;
	float up = clamp(r.y * 1.6, 0.0, 1.0);
	float a = max(dot(r, normalize(sun_dir)), 0.0);
	vec3 c = mix(sky_low, sky_top, sqrt(up)) * 0.8 + sky_low * pow(a, 24.0) * 0.8;
	float t = -p.z / min(r.z, -0.001);
	vec3 q = p + r * t;
	float end = front.x + front.y * size.x;
	float roof = front.z + front.w * size.y + 1.0;
	float w = 0.03 + 0.012 * t;
	float wall = step(r.z, -0.001) * slot(q.x, front.x, end, 0.25 + w * 8.0) * (1.0 - smoothstep(roof - w * 3.0, roof + w * 3.0, q.y));
	vec2 g = vec2((q.x - front.x) / front.y, (q.y - front.z) / front.w);
	float row = g.y < 0.0 ? 0.0 : floor(g.y) + 1.0;
	float m = slot(fract(g.x), 0.27, 0.73, 0.02 + w * 0.6) * (row < 0.5 ? slot(q.y, 0.35, 1.1, w) : slot(fract(g.y), 0.2, 0.8, w * 0.4));
	vec3 l = texture(lit, vec2((floor(g.x) + 0.5) / 8.0, (row + 0.5) / 5.0)).rgb;
	c = mix(c, vec3(0.2, 0.125, 0.125) * dusk * (0.75 + 0.25 * slot(fract(g.x), 0.08, 0.92, w * 0.4)) + l * m * (row < 0.5 ? 1.7 : 1.25), wall);
	// The gate lamp hangs in front of it all.
	vec3 d = gate_at - p;
	float k = max(dot(d, r), 0.0);
	float off = length(d - r * k) / (0.22 + 0.02 * k);
	return c + texture(lit, vec2(7.5 / 8.0, 1.5 / 5.0)).rgb * exp(-off * off) * 2.4;
}

void fragment() {
	vec2 p = p3.xz;
	vec2 q = p / sett;
	q.y += 0.25 * (vn2(p * 0.7) - 0.5);
	q.x += 0.5 * mod(floor(q.y), 2.0) + 0.35 * vh21(vec2(floor(q.y), 3.0));
	vec2 id = floor(q);
	vec2 f = fract(q) - 0.5;
	float px = max(fwidth(p.x) / sett.x, fwidth(p.y) / sett.y);
	float fine = 1.0 - smoothstep(0.3, 1.1, px);
	float h = vh21(id);
	vec2 e = abs(f) * 2.0;
	float edge = max(e.x * e.x * e.x, e.y * e.y * e.y);
	float gap = smoothstep(0.55, 0.95, edge) * fine;
	float pool = smoothstep(0.55, 0.68, vfbm(p * vec2(0.42, 0.6) + 4.0)) * puddles;
	vec2 tilt = (f * edge * 0.34 + (vec2(h, vh21(id + 9.1)) - 0.5) * 0.085) * fine;
	tilt *= 1.0 - pool * 0.94;
	// Rain finds the puddles: small rings, each spreading once.
	vec2 rc = floor(p * 2.2);
	float rh = vh21(rc + 1.7);
	float age = fract(TIME * 0.45 + rh);
	vec2 rp = fract(p * 2.2) - 0.5 - (vec2(rh, vh21(rc + 5.0)) - 0.5) * 0.4;
	float rd = length(rp);
	float ring = rd - age * 0.42;
	tilt += rp / max(rd, 0.02) * sin(ring * 70.0) * exp(-ring * ring * 256.0) * (1.0 - age) * 0.05 * pool * fine;
	// Tram lines let into the stones, worn bright.
	float rz = p.y - rails.x - rails.y * p.x;
	float rail = rails.w * (1.0 - smoothstep(0.05, 0.05 + fwidth(rz) + 0.004, min(abs(rz), abs(rz - rails.z))));
	tilt = mix(tilt, vec2(0.0), rail);
	vec3 v = normalize(ray);
	vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
	// Uneven stones draw every light out towards the eye: three looks along that line.
	float s = mix(0.045, 0.012, pool);
	vec3 lean = vec3(v.x, 0.0, v.z) * s;
	vec3 r = (seen(p3, reflect(v, normalize(n - lean))) + seen(p3, reflect(v, n)) + seen(p3, reflect(v, normalize(n + lean)))) / 3.0;
	float c = clamp(dot(-v, n), 0.0, 1.0);
	float fr = 0.035 + 0.965 * pow(1.0 - c, 4.0);
	vec3 base = stone * (0.62 + 0.6 * h * fine + 0.3 * (1.0 - fine)) * (0.8 + 0.4 * vn2(p * 9.0));
	base = mix(base, stone * 0.12, gap);
	ALBEDO = mix(base, stone * 0.3, pool * 0.8);
	ALBEDO = mix(ALBEDO, vec3(0.09, 0.08, 0.075), rail);
	NORMAL = flat_on > 0.5 ? normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) : NORMAL;
	ROUGHNESS = 0.8;
	EMISSION = r * step(0.5, flat_on) * mix((fr + 0.07 * pool) * mix(0.85 * (1.0 - gap * 0.75), 1.5, pool), min(fr + 0.2, 1.0), rail);
}
