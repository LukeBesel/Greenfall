shader_type spatial;
// The glasshouse in "The green winter": frost grows in from the bars of every pane, snow leans on the lower ones,
// and the lantern shines in the frost and shows itself, small, in what is still clear. Behind the glass it snows.
//   UV counts the panes (along the house, round the arch)   UV2.x = height above the floor (m)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform float now = 0.0;
uniform float frost = 0.3;                                  // 0 clear .. 1 white all over
uniform float drift = 0.6;                                  // how high the snow leans outside (m)
uniform float falling = 0.0;                                // how thick it snows
uniform vec2 pane = vec2(0.55, 0.45);                       // metres
uniform vec3 lamp = vec3(0.0);                              // where the lantern is, in the world
uniform vec3 warm : source_color = vec3(1.0, 0.7, 0.4);
uniform float glow = 1.0;
uniform vec3 night : source_color = vec3(0.4, 0.55, 0.72);  // what the sky gives the frost
uniform vec3 green : source_color = vec3(0.35, 0.75, 0.65);

varying vec3 at;
varying vec3 inward;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inward = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// One sheet of flakes, seen from here: they go down slowly and sway.
float flakes(vec2 p, float size, float speed, float seed) {
	p.y += now * speed;
	p.x += 0.15 * sin(now * 0.6 + p.y * 2.0 + seed);
	vec2 q = p / size + seed;
	vec2 cell = floor(q);
	vec2 o = vec2(vh21(cell + 0.7), vh21(cell + 5.3)) * 0.6 + 0.2;
	float there = step(0.45, vh21(cell + 9.1));
	return there * smoothstep(0.13, 0.04, length(fract(q) - o));
}

void fragment() {
	vec2 id = floor(UV);
	vec2 m = fract(UV) * pane;
	float seed = vh21(id + 3.7);
	float edge = min(min(m.x, pane.x - m.x), min(m.y, pane.y - m.y));
	vec2 q = UV * pane;
	float n = vfbm(q * 5.5 + seed * 17.0);
	// Ferns of ice, each pane its own way round.
	float a = seed * 6.2832;
	vec2 w = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
	float ridge = 1.0 - abs(vn2(vec2(w.x * 13.0, w.y * 30.0) + n * 5.0) * 2.0 - 1.0);
	ridge *= ridge * ridge;
	float cover = smoothstep(0.07, -0.05, edge - (frost * 0.29 - 0.03 + (n - 0.5) * 0.2 + (seed - 0.5) * 0.09 * frost));
	float thick = cover * clamp(0.5 + 0.35 * ridge + 0.3 * n, 0.0, 1.0);
	float snow = smoothstep(0.1, -0.12, UV2.x - drift - 0.5 * (vfbm(vec2(at.z * 0.55, inward.x * 3.0)) - 0.5));

	vec3 to = lamp - at;
	float d2 = dot(to, to);
	vec3 lit = warm * glow / (0.8 + d2 * 0.9);
	float up = clamp(-inward.y, 0.0, 1.0);
	vec3 sky = night * (0.35 + 0.65 * up) + green * 0.18 * up;
	vec3 ice = sky * (0.16 + 0.12 * ridge) + lit * (0.32 + 0.6 * ridge);
	vec3 bank = sky * 0.2 + lit * 0.4;

	// The lantern in the clear glass, a little out of line in every pane.
	vec3 v = normalize(at - CAMERA_POSITION_WORLD);
	vec3 tilt = vec3(vh21(id + 1.1), vh21(id + 2.2), vh21(id + 4.4)) - 0.5;
	vec3 r = reflect(v, normalize(inward + tilt * 0.05));
	float near_it = max(dot(r, normalize(to)), 0.0);
	float seen = (pow(near_it, 2600.0) * 5.0 + pow(near_it, 90.0) * 0.12) * glow;

	float fly = 0.0;
	if (falling > 0.0 && thick < 0.9) {
		vec2 dir = vec2(atan(v.x, -v.z), v.y / max(length(v.xz), 0.05));
		fly = (flakes(dir, 0.05, 0.045, 1.0) * 0.8 + flakes(dir, 0.032, 0.03, 4.0) * 0.5) * falling;
	}
	vec3 clear_ = night * 0.06 + warm * seen + night * 0.75 * fly;
	float bare = clamp(0.1 + seen + fly * 0.8, 0.0, 1.0);
	vec3 c = mix(clear_, ice, thick);
	ALBEDO = mix(c, bank, snow);
	ALPHA = mix(mix(bare, 0.93, thick), 0.98, snow);
}
