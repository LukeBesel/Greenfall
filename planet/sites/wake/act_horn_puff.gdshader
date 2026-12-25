shader_type spatial;
// Soot and steam from a pipe (act_horn.gd), all of it in one draw: soft cards placed here from their
// own birth and age. INSTANCE_CUSTOM: r born (s), g angle 0..1, b chance, a what it is (0 a card of
// a steam ring, 1 the breath under it, 2 soot, 3 a flake of soot). COLOR.r: how strong its blow was.
render_mode depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, diffuse_lambert_wrap;

uniform float t = 0.0;
uniform float wide = 1.0;          // the mouth's radius
uniform float rise = 1.0;          // how high things go, times a tall stack's
uniform vec3 wind = vec3(0.35, 0.0, 0.1);
uniform float lean = 0.0;          // rings tip this far (radians) toward the front, so they read as rings
uniform vec3 steam : source_color = vec3(0.9, 0.915, 0.93);
uniform vec3 soot : source_color = vec3(0.085, 0.075, 0.07);
varying flat float kind;
varying flat float chance;
varying flat float age;
varying flat float thick;
varying flat float part_;
varying vec3 out_v;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	kind = floor(INSTANCE_CUSTOM.a + 0.5);
	chance = INSTANCE_CUSTOM.b;
	age = t - INSTANCE_CUSTOM.r;
	float a = INSTANCE_CUSTOM.g * TAU;
	float blow = COLOR.r;
	vec3 way = vec3(cos(a), 0.0, sin(a));
	vec3 p = vec3(0.0);
	vec3 bulge = vec3(0.0, 1.0, 0.0);
	float s = 0.0;
	float life = 1.0;
	if (kind < 0.5) {
		// A ring: it leaves the mouth tight, opens fast, then slows and hangs, rolling inward over itself.
		life = 4.4;
		float open_ = 1.0 - exp(-age * 0.85);
		float big = wide * (0.85 + (1.9 + 1.2 * blow) * open_) + 0.12 * age * wide;
		float fat = wide * (0.25 + 0.27 * open_ + 0.06 * age) * (0.75 + 0.4 * blow);
		float roll = chance * TAU - age * (2.2 - 0.3 * age);
		float wob = sin(a * 3.0 + age * 0.9 + INSTANCE_CUSTOM.r * 5.0) * 0.03 + sin(a * 2.0 - age * 0.6) * 0.03;
		p = way * (big * (1.0 + wob * open_) + cos(roll) * fat * 0.42);
		float high = rise * (6.4 * (1.0 - exp(-age * 0.7)) + 0.5 * age) * (0.8 + 0.3 * blow);
		p.y = sin(roll) * fat * 0.42 + sin(a * 2.0 + age) * 0.05 * big * open_;
		float tip = lean * (1.0 - exp(-age * 1.6));
		p = vec3(p.x, p.y * cos(tip) - p.z * sin(tip), p.z * cos(tip) + p.y * sin(tip));
		p.y += high;
		bulge = normalize(way * cos(roll) + vec3(0.0, sin(roll) + 0.35, 0.0));
		s = fat * (1.5 + 0.45 * fract(chance * 7.0));
	} else if (kind < 1.5) {
		life = 0.7 + 0.4 * chance;
		p = way * wide * (0.2 + 0.5 * chance + 0.5 * age) + vec3(0.0, rise * 2.6 * (1.0 - exp(-age * 1.9)) * (0.4 + 0.8 * chance), 0.0);
		s = wide * (0.45 + 0.6 * age);
	} else if (kind < 2.5) {
		// Soot: thrown up in a lump, then it stalls, spreads and leans away on the wind.
		life = 2.6 + 1.3 * chance;
		float up = rise * blow * (1.6 + 2.6 * chance) * (1.0 - exp(-age * 2.1));
		p = way * wide * (0.15 + (0.5 + 1.1 * fract(chance * 5.0)) * (1.0 - exp(-age * 1.5)) * blow) + vec3(0.0, up - 0.05 * age * age, 0.0);
		s = wide * (0.5 + 1.15 * blow * (1.0 - exp(-age * 1.1)) + 0.16 * age);
	} else {
		life = 3.2;
		float v = 3.0 + 3.0 * chance;
		float k = (1.0 - exp(-age * 1.1)) / 1.1;
		p = way * (0.7 + 1.5 * fract(chance * 9.0)) * k * wide + vec3(sin(age * 5.0 + a) * 0.1, (v + 3.4) * k - 3.4 * age, cos(age * 4.0 + a) * 0.1);
		s = (0.05 + 0.06 * fract(chance * 13.0)) * clamp(wide, 0.45, 1.0);
	}
	p += wind * age * age * 0.22 * (kind < 2.5 ? 1.0 : 0.5);
	part_ = clamp(age / life, 0.0, 1.0);
	thick = step(0.0, age) * step(age, life);
	s *= thick;
	vec4 mid = MODELVIEW_MATRIX * vec4(p, 1.0);
	float spin = (chance * 9.0 + age * (chance - 0.5) * 0.8);
	vec2 q = VERTEX.xy * 2.0;
	mid.xy += q * s;
	out_v = (MODELVIEW_MATRIX * vec4(bulge, 0.0)).xyz;
	VERTEX = (inverse(MODELVIEW_MATRIX) * mid).xyz;
	NORMAL = bulge;
	COLOR.g = spin;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float c = cos(COLOR.g);
	float s = sin(COLOR.g);
	vec2 e = mat2(vec2(c, s), vec2(-s, c)) * q;
	if (kind > 2.5) {
		ALBEDO = soot * 0.5;
		ALPHA = smoothstep(1.0, 0.6, r + 0.5 * (vn(e * 2.0 + chance * 40.0) - 0.5)) * smoothstep(1.0, 0.7, part_);
	} else {
		float n = vn(e * 1.6 + chance * 31.0 + age * 0.12) * 0.62 + vn(e * 3.9 + chance * 57.0 - age * 0.2) * 0.38;
		float body = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.85);
		// It thins from its hollows out: a puff breaks into wisps, it does not shrink.
		float eaten = smoothstep(0.35, 1.0, part_) * 0.85;
		float a = body * smoothstep(eaten - 0.15, eaten + 0.35, n * 0.8 + 0.25 * body);
		float dark = step(1.5, kind);
		a *= smoothstep(0.0, 0.05, part_) * smoothstep(1.0, 0.72, part_);
		ALPHA = a * mix(kind < 0.5 ? 0.5 : 0.36, 0.62, dark);
		vec3 ball = vec3(q.x, -q.y, sqrt(max(1.0 - r * r, 0.05)));
		NORMAL = normalize(ball * 0.75 + normalize(out_v));
		ALBEDO = mix(steam, mix(soot, soot * 2.4, part_), dark) * (0.86 + 0.2 * n);
		// Light comes through steam: its far side is never black.
		BACKLIGHT = mix(steam * 0.22, vec3(0.0), dark);
	}
	ROUGHNESS = 1.0;
}
