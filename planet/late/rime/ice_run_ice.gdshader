shader_type spatial;
// [late] The ice of The Ice Run's trough: blocks cut from Rime's own blue ice, planed smooth by the runners, with a
// lip of packed snow. UV = metres along the line, metres across; UV2.x: 0 the inside, 1 the snow lip, 2 the outside;
// UV2.y: place across (-1 .. 1). In stage 2 (lit) lamps are frozen into the walls and glow through at night.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform float lit = 0.0;
uniform float rider = -100.0;   // metres along the line where the sled is (under 0: nobody)
uniform float block_m = 3.2;
uniform vec3 ice_c : source_color = vec3(0.2, 0.52, 0.8);
uniform vec3 deep_c : source_color = vec3(0.025, 0.17, 0.42);
uniform vec3 frost_c : source_color = vec3(0.84, 0.92, 1.0);
uniform vec3 cold_c : source_color = vec3(0.2, 0.62, 1.0);
uniform vec3 warm_c : source_color = vec3(1.0, 0.62, 0.26);

float h11(float p) { return fract(sin(p * 127.1) * 43758.5453); }
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV;
	float face = UV2.x;
	float inside = 1.0 - step(0.5, face);
	float lip = step(0.5, face) * (1.0 - step(1.5, face));
	float px = max(fwidth(p.x), fwidth(p.y)) + 1e-4;
	float near = 1.0 - smoothstep(0.012, 0.09, px);
	float cell = floor(p.x / block_m);
	float r = h11(cell + 0.5);
	float across = abs(UV2.y);
	float cloud = vn(p * vec2(0.55, 1.1) + r * 9.0) * 0.6 + vn(p * vec2(2.1, 3.3) + 4.0) * 0.4;
	vec3 view_n = NORMAL;
	float nv = clamp(dot(view_n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - nv, 3.0);
	// Thick blue in the bed, paler up the walls where light comes through.
	vec3 col = mix(deep_c, ice_c, clamp(0.3 + 0.42 * cloud + 0.36 * across * inside + 0.12 * (r - 0.5), 0.0, 1.0));
	// Cracks that hang in the ice: thin, broken off, never a net.
	float crack = 0.0;
	for (int i = 0; i < 2; i++) {
		// Slanting faults, each with its own lean, a little jagged.
		float k = float(i);
		float x = p.x * (0.23 + 0.16 * k) + p.y * (0.34 - 0.75 * k) + (vn(p * vec2(1.3, 2.6) + k * 9.0) - 0.5) * 0.16;
		float id = floor(x);
		float w = abs(fract(x) - 0.5) / (0.4 + 0.3 * k);
		float part = smoothstep(0.5, 0.66, vn(vec2(p.y * 0.9 + id * 7.3, id * 3.1)));
		crack = max(crack, (1.0 - smoothstep(0.008, 0.022 + px, w)) * part + (1.0 - smoothstep(0.0, 0.3, w)) * part * 0.22);
	}
	col = mix(col, frost_c, crack * 0.4 * near);
	// The bed: fine scratches along it and the two grooves of the runners.
	float bed = inside * (1.0 - smoothstep(0.75, 1.25, abs(p.y)));
	float scratch = smoothstep(0.55, 0.9, vn(vec2(p.x * 0.35, p.y * 38.0))) * near;
	col = mix(col, frost_c, bed * (0.08 + 0.3 * scratch));
	float groove = inside * (1.0 - smoothstep(0.02, 0.035 + px, abs(abs(p.y) - 0.42)));
	col = mix(col, deep_c * 0.7, groove * 0.7);
	// Joints between the blocks, filled with snow.
	float jx = abs(fract(p.x / block_m + 0.5) - 0.5) * block_m;
	float seam = 1.0 - smoothstep(0.02, 0.045 + px, jx + 0.02 * (vn(p * vec2(1.0, 7.0)) - 0.5));
	col = mix(col, frost_c * 0.95, seam * 0.6 * (1.0 - bed * 0.55));
	// Hoar frost under the lip and in patches on the outside.
	float hoar = smoothstep(0.8, 1.0, across + (cloud - 0.5) * 0.24) * (1.0 - lip);
	float dust = smoothstep(0.56, 0.8, cloud) * step(1.5, face) * 0.5;
	float snow = clamp(max(max(hoar * 0.65, dust), lip), 0.0, 1.0);
	col = mix(col, frost_c * (0.88 + 0.12 * vn(p * 9.0)), snow);
	col = mix(col, frost_c, fres * 0.35 * (1.0 - snow));
	ALBEDO = col;
	ROUGHNESS = mix(0.13 + 0.12 * cloud + 0.25 * bed * scratch + seam * 0.3, 0.86, snow);
	SPECULAR = mix(0.6, 0.3, snow);
	// Light: by day the walls let the sky through a little; at night the lamps in the ice.
	float d = p.x - rider;
	float ahead = rider < 0.0 ? 0.0 : smoothstep(-7.0, 3.0, d) * (1.0 - smoothstep(12.0, 42.0, d));
	float wall = smoothstep(0.3, 0.75, across) * (1.0 - lip * 0.7);
	vec2 lp = vec2((fract(p.x / block_m) - 0.5) * block_m, (across - 0.74) * 1.7);
	float lamp = exp(-dot(lp, lp) * 7.0) * (1.0 - lip);
	float core = exp(-dot(lp, lp) * 60.0) * (1.0 - lip);
	float veins = 0.7 + 0.6 * cloud - 0.25 * seam;
	vec3 em = deep_c * 0.1 * (1.0 - snow) * (1.0 - night) + cold_c * 0.085 * night * (1.0 - 0.6 * snow);
	vec3 glow = cold_c * (0.1 + 0.34 * wall) * veins + warm_c * (lamp * 0.95 + core * 1.5) * veins + mix(cold_c, frost_c, 0.4) * lip * 0.1;
	glow *= 1.0 + 0.7 * ahead;
	EMISSION = em + lit * night * glow + lit * (1.0 - night) * warm_c * core * 0.45;
}
