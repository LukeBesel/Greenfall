shader_type spatial;
// Ferry Cut's ice plates (channel_plate.gd): one mesh is the whole plate, a second one its floes. Each floe
// carries its number in UV2.x and is moved here, so a broken plate stays one draw call.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float milky = 0.0;  // 1 = thick, white ice
uniform float afloat = 0.0;  // 1 = the floes rock on the water
uniform vec4 move[12];  // x, z: how far from where it broke; y: up; w: turned (radians)
uniform vec4 lean[12];  // x, y: slope along x and z; z: size; w: its own beat
uniform vec2 pivot[12];

varying vec2 at;
varying float side;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	int i = int(UV2.x + 0.5);
	at = VERTEX.xz;
	side = 1.0 - NORMAL.y;
	vec4 m = move[i];
	vec4 l = lean[i];
	vec3 p = VERTEX;
	p.xz = (p.xz - pivot[i]) * l.z;
	p.y *= mix(0.55, 1.0, l.z);
	float s = sin(m.w);
	float c = cos(m.w);
	p.xz = vec2(c * p.x + s * p.z, -s * p.x + c * p.z);
	vec3 n = vec3(c * NORMAL.x + s * NORMAL.z, NORMAL.y, -s * NORMAL.x + c * NORMAL.z);
	vec2 tip = l.xy + afloat * 0.035 * vec2(sin(TIME * 0.83 + l.w), sin(TIME * 0.67 + l.w * 1.7));
	p.y += dot(p.xz, tip) + m.y + afloat * 0.018 * sin(TIME * 1.05 + l.w * 2.3);
	n.xz -= tip * n.y;
	p.xz += pivot[i] + m.xz;
	VERTEX = p;
	NORMAL = normalize(n);
}

void fragment() {
	float rim = COLOR.r;
	float cloud = vnoise(at * 0.55);
	float grain = vnoise(at * 5.3);
	float fine = vnoise(at * vec2(17.0, 23.0));
	// Clear young ice: grey blue, with trapped bubbles and a dusting of snow.
	vec3 thin = mix(vec3(0.17, 0.3, 0.39), vec3(0.3, 0.44, 0.52), cloud);
	vec2 cell = at * 3.1;
	vec2 off = vec2(h21(floor(cell)), h21(floor(cell) + 9.1)) * 0.6 + 0.2;
	float bubble = 1.0 - smoothstep(0.05, 0.13, length(fract(cell) - off) + (1.0 - h21(floor(cell) + 3.7)) * 0.1);
	thin = mix(thin, vec3(0.55, 0.68, 0.75), bubble * 0.4 * step(0.45, h21(floor(cell) + 5.3)));
	float snow = smoothstep(0.56, 0.8, vnoise(at * vec2(0.6, 1.5) + 11.0) + (fine - 0.5) * 0.22);
	thin = mix(thin, vec3(0.52, 0.61, 0.69), snow * 0.7);
	// Old thick ice: milk white, clouded, with a snow crust.
	vec3 old = mix(vec3(0.43, 0.53, 0.59), vec3(0.6, 0.65, 0.69), smoothstep(0.2, 0.8, cloud + (grain - 0.5) * 0.35));
	vec3 col = mix(thin, old, milky);
	col = mix(col, vec3(0.56, 0.66, 0.73), rim * (0.5 + 0.3 * grain));
	// The broken edge: light comes through it, green blue.
	vec3 cut = mix(vec3(0.16, 0.42, 0.5), vec3(0.4, 0.66, 0.72), milky * 0.7 + grain * 0.3);
	float s = smoothstep(0.25, 0.8, side);
	ALBEDO = mix(col, cut, s) * (0.88 + 0.16 * fine);
	ROUGHNESS = mix(mix(0.34, 0.8, max(milky, max(snow, rim))), 0.3, s);
	SPECULAR = 0.35;
	EMISSION = vec3(0.05, 0.16, 0.2) * s * 0.25;
}
