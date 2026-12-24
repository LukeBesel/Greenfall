shader_type spatial;
// A ribbon (balloons_props.gd): from its node to `to` (in the node's own space), waving in between. One
// flat strip of cloth, bent here, so nothing is built again while it flies. VERTEX.x is across, UV.y along.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

uniform vec3 to = vec3(0.0, -8.0, 0.0);
uniform float width = 0.24;
uniform float wave = 0.5;
uniform float bow = 0.0;     // how far the middle hangs back, along `back`
uniform vec3 back = vec3(1.0, 0.0, 0.0);
uniform float turns = 0.0;   // wound round a pole that many times instead (radius `round_m`)
uniform float round_m = 0.13;
uniform float stripe_m = 0.7;
uniform vec3 col_a : source_color = vec3(0.88, 0.34, 0.1);
uniform vec3 col_b : source_color = vec3(0.95, 0.9, 0.8);

varying float along;

vec3 mid(float t) {
	if (turns > 0.0) {
		float a = t * turns * TAU;
		return vec3(cos(a) * round_m, to.y * t, sin(a) * round_m);
	}
	float loose = sin(t * PI);
	vec3 p = to * t + back * bow * loose;
	p.x += sin(TIME * 1.7 - t * 9.0) * wave * loose;
	p.z += cos(TIME * 1.3 - t * 7.0) * wave * loose * 0.8;
	return p;
}

void vertex() {
	float t = UV.y;
	vec3 p = mid(t);
	vec3 dir = normalize(mid(min(t + 0.02, 1.0)) - mid(max(t - 0.02, 0.0)) + vec3(0.0, 1e-4, 0.0));
	vec3 across;
	vec3 n;
	if (turns > 0.0) {
		n = normalize(vec3(p.x, 0.0, p.z));
		across = normalize(cross(dir, n));
	} else {
		float tw = t * 5.0 + sin(TIME * 0.6) * 0.8;
		vec3 side = normalize(cross(dir, vec3(0.31, 0.13, 0.94)));
		across = normalize(side * cos(tw) + cross(dir, side) * sin(tw));
		n = normalize(cross(across, dir));
	}
	VERTEX = p + across * VERTEX.x * width;
	NORMAL = n;
	along = t * length(to);
}

void fragment() {
	float s = step(0.5, fract(along / stripe_m));
	vec3 c = mix(col_a, col_b, s);
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.8;
	BACKLIGHT = c * 0.45;
	EMISSION = c * 0.05;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
