shader_type spatial;
// The still sea under the fog. The set stands on its own mirrored copy; this sheet lies between them and
// lets more of it through the flatter the eye looks. Slow rings go out from the rocking bell, and a
// small wake opens behind the boat.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/visions/tidewell_bell_air.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.1, 0.2, 0.21);
uniform float density = 0.08;          // the set's fog
uniform vec2 bell = vec2(0.0);
uniform vec3 boat = vec3(0.0);         // where it is (x, z), and which way it goes (0 is -z, right is more)
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	float h = vn2(p * vec2(0.4, 0.8) + now * vec2(0.08, 0.16)) + 0.4 * vn2(p * vec2(1.4, 2.6) - now * vec2(0.13, 0.3));
	float d = length(p - bell);
	h += 0.3 * sin(d * 2.4 - now * 1.963) * exp(-d * 0.13) * smoothstep(1.2, 2.4, d);  // two rings for each time it rocks
	// The wake: two low ridges that open behind the stern.
	vec2 q = p - boat.xy;
	float c = cos(boat.z);
	float s = sin(boat.z);
	float back = -(q.x * s - q.y * c);
	float side = abs(q.x * c + q.y * s);
	float ridge = side - 0.5 - max(back, 0.0) * 0.3;
	h += 0.5 * exp(-ridge * ridge * 7.0) * exp(-max(back, 0.0) * 0.3) * smoothstep(-1.5, 0.5, back);
	return h;
}

void fragment() {
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	float h = swell(p);
	vec2 g = vec2(swell(p + vec2(0.2, 0.0)) - h, swell(p + vec2(0.0, 0.2)) - h);
	float near = 1.0 / (1.0 + dist * 0.05);
	vec3 n = normalize(vec3(-g.x * 0.3 * near, 1.0, -g.y * 0.4 * near));
	vec3 r = reflect(v, n);
	r.y = abs(r.y) + 0.01;
	float f = 0.05 + 0.95 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 4.0);
	float s = clamp(0.1 + 1.3 * abs(g.y) * near + 0.5 * abs(g.x) * near, 0.0, 0.8);
	float fog = 1.0 - exp(-dist * density);
	float a = clamp(1.0 - f * (1.0 - s), 0.02, 1.0);
	vec3 c = mix(deep, haze, fog) * (1.0 - f) + air(normalize(r)) * f * s;
	ALBEDO = c / a;
	ALPHA = a;
}
