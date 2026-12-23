shader_type spatial;
// [late] A cabin window of the Winter Wheel with the room behind it: a ray through the pane finds the far
// windows, the ring bench, the floor, the ceiling and the lamp. Cabin space, the pivot at y = 0.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform float wall_r = 1.84;
uniform float floor_y = -2.25;
uniform float ceil_y = 0.12;
varying vec3 lpos;
varying vec3 lcam;

void vertex() {
	lpos = VERTEX;
	lcam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float cyl(vec3 o, vec3 d, float r) {
	float a = max(dot(d.xz, d.xz), 1e-5);
	float b = dot(o.xz, d.xz);
	float c = dot(o.xz, o.xz) - r * r;
	float q = b * b - a * c;
	return q < 0.0 ? -1.0 : (-b + sqrt(q)) / a;
}

float cyl_in(vec3 o, vec3 d, float r) {
	float a = max(dot(d.xz, d.xz), 1e-5);
	float b = dot(o.xz, d.xz);
	float c = dot(o.xz, o.xz) - r * r;
	float q = b * b - a * c;
	return q < 0.0 ? -1.0 : (-b - sqrt(q)) / a;
}

void fragment() {
	vec3 d = normalize(lpos - lcam);
	vec3 o = lpos;
	o.xz *= min(1.0, (wall_r - 0.01) / max(length(o.xz), 0.01));
	float best = max(cyl(o, d, wall_r), 0.0);
	vec3 hit = o + d * best;
	vec3 n = vec3(-normalize(hit.xz + vec2(0.0001)), 0.0).xzy;
	vec3 c;
	float self = 0.0;
	float ang = atan(hit.x, hit.z);
	// The far wall: oak below, windows above.
	float bar = step(0.11, abs(fract(ang / 6.2831853 * 12.0 + 0.5) - 0.5) * 2.0);
	float pane = step(-1.4, hit.y) * step(hit.y, -0.05) * bar;
	c = mix(vec3(0.5, 0.29, 0.14) * (0.85 + 0.15 * step(0.1, fract(ang * 9.0))), mix(vec3(0.36, 0.55, 0.78), vec3(0.3, 0.15, 0.06), night), pane);
	self = pane;
	if (d.y < -0.001) {
		float t = (floor_y - o.y) / d.y;
		if (t < best) { best = t; hit = o + d * t; c = vec3(0.2, 0.12, 0.08); n = vec3(0, 1, 0); self = 0.0; }
		t = (-1.72 - o.y) / d.y;                     // the bench's cushion
		vec3 h = o + d * t;
		if (t > 0.0 && t < best && length(h.xz) > 1.2) { best = t; hit = h; c = vec3(0.62, 0.13, 0.08); n = vec3(0, 1, 0); self = 0.0; }
	} else if (d.y > 0.001) {
		float t = (ceil_y - o.y) / d.y;
		if (t < best) { best = t; hit = o + d * t; c = vec3(0.85, 0.7, 0.5); n = vec3(0, -1, 0); self = 0.0; }
	}
	float tb = cyl(o, d, 1.2);                       // the bench's front, seen across the room
	vec3 hb = o + d * tb;
	if (tb > 0.0 && tb < best && hb.y < -1.72 && hb.y > floor_y) { best = tb; hit = hb; c = vec3(0.34, 0.18, 0.09); n = vec3(-normalize(hb.xz), 0.0).xzy; self = 0.0; }
	vec3 lamp = vec3(0.0, -0.2, 0.0);
	vec3 l = lamp - hit;
	float light = (0.35 + 0.65 * max(dot(n, normalize(l)), 0.0)) * 2.4 / (1.0 + dot(l, l) * 0.6);
	vec3 warm = vec3(1.0, 0.66, 0.34);
	vec3 col = mix(c * warm * light, c, self);
	vec3 to = lamp - o;                              // the lamp and its bloom
	float along = dot(to, d);
	float miss = length(to - d * along);
	float bulb = along > 0.0 && along < best + 0.3 ? 1.0 - smoothstep(0.17, 0.23, miss) : 0.0;
	col += warm * (bulb * 2.2 + 0.22 * exp(-miss * miss * 2.2));
	col += warm * 0.1;
	ALBEDO = vec3(0.02, 0.03, 0.04);
	ROUGHNESS = 0.08;
	SPECULAR = 0.55;
	EMISSION = col * mix(0.85, 2.6, night);
}
