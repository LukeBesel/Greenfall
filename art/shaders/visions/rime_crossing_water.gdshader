shader_type spatial;
// The warm lake of "The slow crossing" on a still morning. The set stands on its head below this
// sheet (story/visions/rime_crossing.gd), so the water lets it through where it would mirror; it adds
// the sky on every ripple, the rings of small feet, and the quiet wave the big swimmer pushes along.
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, fog_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"
uniform vec3 water : source_color = vec3(0.15, 0.36, 0.38);
uniform float now = 0.0;
uniform vec4 rings[8];          // x, z, first second, strength
uniform vec4 swimmer;           // x, z of its middle, and the way it looks
uniform vec2 reach = vec2(7.0, 5.0);  // from there to its brow and to its tail
uniform float speed = 0.0;      // metres a second
uniform vec3 haze : source_color = vec3(0.9, 0.78, 0.7);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return vn2(p * vec2(0.4, 0.9) + vec2(now * 0.16, now * 0.08)) + 0.35 * vn2(p * vec2(1.4, 2.7) - vec2(now * 0.24, -now * 0.2));
}

// The slope of the wave it draws behind it, and of the small ones that lap at its sides.
vec2 wake(vec2 p) {
	vec2 q = p - swimmer.xy;
	vec2 dir = swimmer.zw;
	float along = dot(q, dir);
	float across = dir.x * q.y - dir.y * q.x;
	float s = abs(across);
	vec2 out_ = vec2(-dir.y, dir.x) * sign(across);
	float behind = reach.x * 0.8 - along;
	float arm = s - 0.9 - behind * 0.34;
	float v = cos(arm * 5.2 + 0.6 * vn2(p * 0.7)) * exp(-arm * arm * 1.3) * smoothstep(0.0, 1.5, behind) * exp(-behind * 0.14) * speed;
	vec2 g = (out_ * 0.94 + dir * 0.34) * v * 0.13;
	float d = length(vec2(max(max(along - reach.x, -reach.y - along), 0.0), max(s - 1.4, 0.0)));
	g += out_ * cos(d * 8.0 - now * 3.1) * exp(-d * 1.1) * (0.035 + 0.06 * speed);
	return g;
}

void fragment() {
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / dist;
	vec2 p = wp.xz;
	float h = swell(p);
	vec2 g = vec2(swell(p + vec2(0.3, 0.0)) - h, swell(p + vec2(0.0, 0.3)) - h) * 0.15;
	float breeze = smoothstep(0.45, 0.75, vfbm(p * vec2(0.02, 0.06) + vec2(now * 0.015, 0.0)));
	g *= mix(0.12, 0.8, breeze) * mix(1.0, 0.4, smoothstep(20.0, 140.0, dist));
	for (int i = 0; i < 8; i++) {
		vec2 q = p - rings[i].xy;
		float r = length(q);
		float age = now - rings[i].z;
		float a = rings[i].w * exp(-r * 0.7 - max(age, 0.0) * 0.6) * smoothstep(0.0, 0.6, age * 0.8 - r) * smoothstep(0.02, 0.2, r);
		g += q / max(r, 0.01) * cos(r * 10.0 - now * 6.0) * a;
	}
	g += wake(p);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	float f = 0.08 + 0.92 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 4.0);
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	float lean = clamp(length(g) * 3.6, 0.0, 0.85);
	float body = (1.0 - f) * 0.62;
	vec3 c = mix(water, vsky(r, now, 0.25), clamp(lean * 0.8 + f * 0.25, 0.0, 1.0));
	float a = 1.0 - (1.0 - body) * (1.0 - lean);
	float far = smoothstep(50.0, 230.0, dist) * 0.75;
	ALBEDO = mix(c, haze, far);
	ALPHA = clamp(mix(a, 1.0, far), 0.0, 1.0);
}
