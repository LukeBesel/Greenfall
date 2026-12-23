shader_type spatial;
// Thick cast glass from Ochre's mirrors (cast_ring_props.gd): deep blue-green where one looks through a
// lot of it, clear at a square look, small bubbles hanging in it at three depths, a rough cast skin
// with flow lines. Not a true refraction: a band 30 cm high from 14 m away does not need one.
render_mode diffuse_burley, specular_schlick_ggx, blend_mix, depth_draw_always, cull_back;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform float ring_r = 0.0;          // 0 = shards in a crate
uniform float heat = 0.0;
uniform float lit = 0.0;
uniform float white = 0.0;
uniform vec3 light_col : source_color = vec3(0.5, 0.95, 0.85);

varying vec3 lp;
varying vec3 ln;
varying vec3 lv;      // from the eye to the point, in the model's own frame

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	lv = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// Bubbles in cells of size s: how much of one this point sees, and its bright side.
vec2 bubbles(vec3 p, float s, float often) {
	vec3 c = floor(p / s);
	vec3 f = fract(p / s) - 0.5;
	float h = h31(c + 3.0);
	vec3 at = (vec3(h31(c + 11.0), h31(c + 23.0), h31(c + 37.0)) - 0.5) * 0.5;
	float r = mix(0.1, 0.22, fract(h * 17.0));
	vec3 d = f - at;
	float l = length(d);
	float on = step(1.0 - often, h);
	float px = fwidth(l) + 0.02;
	float rim = (1.0 - smoothstep(r - px, r + px, l)) * smoothstep(r * 0.35, r * 0.95, l);
	float spark = 1.0 - smoothstep(0.0, r * 0.45 + px, length(d - vec3(0.25, 0.6, 0.25) * r));
	return vec2(rim, spark) * on;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - facing, 3.0);
	vec3 dir = normalize(lv);
	float near = 1.0 - smoothstep(9.0, 22.0, length(lv));
	vec3 inside = normalize(mix(dir, -normalize(ln), 0.45));
	vec2 b = bubbles(lp + inside * 0.02, 0.05, 0.24) + bubbles(lp + inside * 0.06 + 3.7, 0.07, 0.22) * 0.75 + bubbles(lp + inside * 0.11 + 8.1, 0.09, 0.2) * 0.55;
	b *= near;
	float flow = fbm3(lp * vec3(2.2, 6.0, 2.2));
	float fine = n3(lp * 22.0);
	float groove = 1.0 - COLOR.a;
	vec3 deep = vec3(0.01, 0.065, 0.07);
	vec3 clear = vec3(0.17, 0.29, 0.275);
	vec3 c = mix(clear, deep, clamp(0.25 + 0.55 * fres + (flow - 0.5) * 0.9 + groove * 0.35, 0.0, 1.0));
	c = mix(c, vec3(0.5, 0.7, 0.66), clamp(COLOR.r * 0.34 + b.x * 0.6 + b.y, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = clamp(0.46 + 0.42 * fres + 0.2 * flow + b.x * 0.3 + b.y + COLOR.r * 0.2 + heat, 0.0, 1.0);
	METALLIC = 0.0;
	ROUGHNESS = 0.16 + 0.16 * fine;
	SPECULAR = 0.75;
	NORMAL = bumped(VERTEX, n, flow * 0.02 + fine * 0.0012);
	// Daylight comes through from behind (BACKLIGHT), so it never glows by itself at night.
	BACKLIGHT = vec3(0.12, 0.26, 0.24);
	vec3 e = vec3(0.0);
	e += hot_ramp(heat * (0.72 + 0.3 * flow)) * vec3(1.0, 1.05, 1.0) * 1.2;
	vec3 lc = mix(light_col, vec3(1.0, 0.93, 0.8), white);
	e += lc * lit * (0.32 + 0.55 * flow + 0.7 * COLOR.r + 0.8 * b.x + b.y + 0.4 * fres) * (0.85 + 0.35 * white);
	EMISSION = e;
}
